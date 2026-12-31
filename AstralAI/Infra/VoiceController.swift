import Foundation
import AVFoundation
import Speech
import Combine

// MARK: - Native Voice Controller (Arabic & English STT + TTS)

/// Provides native on-device / Apple Speech dictation (Arabic & English) and
/// natural Text-to-Speech playback for assistant responses.
@MainActor
final class VoiceController: NSObject, ObservableObject {

    static let shared = VoiceController()

    @Published private(set) var isListening = false
    @Published private(set) var transcript: String = ""
    @Published private(set) var voiceError: String?
    @Published private(set) var speakingMessageID: UUID?

    private var audioEngine: AVAudioEngine?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let synthesizer = AVSpeechSynthesizer()

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: Speech-to-Text (Dictation)

    func toggleListening(languageCode: String, onUpdate: @escaping (String) -> Void) {
        if isListening {
            stopListening()
        } else {
            startListening(languageCode: languageCode, onUpdate: onUpdate)
        }
    }

    func startListening(languageCode: String, onUpdate: @escaping (String) -> Void) {
        stopSpeaking()
        voiceError = nil

        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard status == .authorized else {
                    self.voiceError = L("voice.permissionDenied", "Chat")
                    return
                }
                AVAudioApplication.requestRecordPermission { granted in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        guard granted else {
                            self.voiceError = L("voice.micDenied", "Chat")
                            return
                        }
                        self.beginRecognitionSession(languageCode: languageCode, onUpdate: onUpdate)
                    }
                }
            }
        }
    }

    private func beginRecognitionSession(languageCode: String, onUpdate: @escaping (String) -> Void) {
        stopListening()

        let localeID = languageCode == "ar" ? "ar-EG" : "en-US"
        let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeID))
            ?? SFSpeechRecognizer(locale: Locale(identifier: languageCode == "ar" ? "ar-SA" : "en-US"))
            ?? SFSpeechRecognizer()

        guard let recognizer, recognizer.isAvailable else {
            voiceError = L("voice.unavailable", "Chat")
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let engine = AVAudioEngine()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true

            let inputNode = engine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }

            engine.prepare()
            try engine.start()

            self.audioEngine = engine
            self.recognitionRequest = request
            self.transcript = ""
            self.isListening = true

            self.recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if let result {
                        let text = result.bestTranscription.formattedString
                        self.transcript = text
                        onUpdate(text)
                        if result.isFinal {
                            self.stopListening()
                        }
                    } else if error != nil {
                        self.stopListening()
                    }
                }
            }
        } catch {
            voiceError = error.localizedDescription
            stopListening()
        }
    }

    func stopListening() {
        audioEngine?.stop()
        audioEngine?.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        audioEngine = nil
        recognitionRequest = nil
        recognitionTask = nil
        isListening = false
    }

    // MARK: Text-to-Speech (Read Aloud)

    func toggleSpeak(messageID: UUID, text: String) {
        if speakingMessageID == messageID {
            stopSpeaking()
            return
        }
        speak(messageID: messageID, text: text)
    }

    func speak(messageID: UUID, text: String) {
        stopListening()
        stopSpeaking()

        let plain = Self.stripMarkdown(text)
        guard !plain.isEmpty else { return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            // Continue with default audio session
        }

        let utterance = AVSpeechUtterance(string: plain)
        let isArabic = plain.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }
        let voiceLang = isArabic ? "ar-SA" : "en-US"
        utterance.voice = AVSpeechSynthesisVoice(language: voiceLang)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.02

        speakingMessageID = messageID
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        speakingMessageID = nil
    }

    private static func stripMarkdown(_ raw: String) -> String {
        var text = raw
        // Remove fenced code blocks for cleaner speech
        if let regex = try? NSRegularExpression(pattern: "```[\\s\\S]*?```", options: []) {
            let range = NSRange(text.startIndex..., in: text)
            text = regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: "")
        }
        for token in ["**", "__", "##", "#", "`", "> ", "- "] {
            text = text.replacingOccurrences(of: token, with: "")
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension VoiceController: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.speakingMessageID = nil
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.speakingMessageID = nil
        }
    }
}
