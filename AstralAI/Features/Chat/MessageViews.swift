import SwiftUI
import UIKit
import AVKit

// MARK: - Message row (Liquid Glass Chat)

/// Dispatches a single conversation message to the right presentation
/// (user bubble, assistant text, video card, screenshot card) by its role.
struct MessageRow: View {
    let message: ChatMessage

    init(_ message: ChatMessage) {
        self.message = message
    }

    var body: some View {
        switch message.role {
        case .user:
            UserBubble(
                text: message.content,
                images: message.images ?? [],
                videos: message.videos ?? [],
                attachments: message.attachments ?? [])
        case .assistant:
            AssistantCard(message: message)
        case .tool:
            if let videos = message.videos, !videos.isEmpty {
                VStack(spacing: 12) {
                    ForEach(videos) { video in
                        VideoCard(video: video)
                    }
                }
            } else if message.name == BrowserScreenshotTool.toolName,
               let capture = message.images?.first {
                ScreenshotCard(image: capture)
            } else {
                EmptyView()
            }
        case .system:
            EmptyView()
        }
    }
}

// MARK: - Video card (In-Chat Video Player + Workspace Save)

/// Renders a video delivered by the agent (`send_video`, `ffmpeg`, `yt-dlp`)
/// right inside the chat timeline with an inline `VideoPlayer`, Workspace path
/// badge, and Share/Save controls.
struct VideoCard: View {
    let video: MessageVideo

    @State private var player: AVPlayer?
    @State private var fullScreen = false

    private var resolvedURL: URL? {
        MediaStore.videoURL(for: video)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                AIcon(
                    AstralIcons.play,
                    size: 14,
                    strokeWidth: 2.2,
                    color: AstralTheme.orbGreen)
                    .frame(width: 26, height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(AstralTheme.surfaceSecondary))

                VStack(alignment: .leading, spacing: 1) {
                    Text(video.fileName)
                        .font(AstralTheme.headline(13))
                        .foregroundStyle(AstralTheme.textPrimary)
                        .lineLimit(1)
                    Text(video.workspacePath)
                        .font(AstralTheme.mono(10.5))
                        .foregroundStyle(AstralTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                if let url = resolvedURL {
                    ShareLink(item: url) {
                        AIcon(
                            AstralIcons.share,
                            size: 13.5,
                            strokeWidth: 2.2,
                            color: AstralTheme.textSecondary)
                            .frame(width: 28, height: 28)
                            .liquidGlass(in: Circle(), interactive: true)
                    }
                }

                Button {
                    fullScreen = true
                } label: {
                    AIcon(
                        AstralIcons.externalLink,
                        size: 13,
                        strokeWidth: 2.2,
                        color: AstralTheme.textSecondary)
                        .frame(width: 28, height: 28)
                        .liquidGlass(in: Circle(), interactive: true)
                }
                .buttonStyle(.plain)
            }

            Group {
                if let player {
                    VideoPlayer(player: player)
                } else {
                    ZStack {
                        Rectangle()
                            .fill(AstralTheme.surfaceSecondary)
                        AIcon(
                            AstralIcons.play,
                            size: 28,
                            strokeWidth: 2.2,
                            color: AstralTheme.textSecondary)
                    }
                }
            }
            .frame(height: 220)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(AstralTheme.separator, lineWidth: 1))
        }
        .padding(12)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 20, style: .continuous), interactive: false)
        .onAppear {
            if player == nil, let url = resolvedURL {
                player = AVPlayer(url: url)
            }
        }
        .fullScreenCover(isPresented: $fullScreen) {
            if let url = resolvedURL {
                FullScreenVideoViewer(url: url, title: video.fileName)
            }
        }
    }
}

/// Full-screen video player sheet with close and share buttons.
struct FullScreenVideoViewer: View {
    let url: URL
    let title: String

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var language: LocalizationManager
    @State private var player: AVPlayer?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
            }

            VStack {
                HStack {
                    GlassCloseButton {
                        player?.pause()
                        dismiss()
                    }
                    Spacer()
                    ShareLink(item: url) {
                        AIcon(
                            AstralIcons.share,
                            size: 16,
                            strokeWidth: 2.2,
                            color: .white)
                            .frame(width: 40, height: 40)
                            .liquidGlass(in: Circle(), interactive: true)
                            .contentShape(Circle())
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)
                Spacer()
            }
        }
        .environment(\.layoutDirection, language.layoutDirection)
        .environment(\.locale, Locale(identifier: language.effectiveCode))
        .onAppear {
            let av = AVPlayer(url: url)
            player = av
            av.play()
        }
        .onDisappear {
            player?.pause()
        }
    }
}

// MARK: - Screenshot card (Liquid Glass)

struct ScreenshotCard: View {
    let image: MessageImage

    @State private var ui: UIImage?
    @State private var zoomed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                AIcon(
                    AstralIcons.image,
                    size: 14,
                    strokeWidth: 2.1,
                    color: AstralTheme.orbGreen)
                    .frame(width: 26, height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(AstralTheme.surfaceSecondary))

                VStack(alignment: .leading, spacing: 1) {
                    Text(L("chat.screenshot.title", "Chat"))
                        .font(AstralTheme.headline(13))
                        .foregroundStyle(AstralTheme.textPrimary)
                    Text(L("chat.screenshot.subtitle", "Chat"))
                        .font(AstralTheme.body(11))
                        .foregroundStyle(AstralTheme.textSecondary)
                }

                Spacer(minLength: 6)

                AIcon(
                    AstralIcons.externalLink,
                    size: 13,
                    strokeWidth: 2.2,
                    color: AstralTheme.textSecondary)
            }

            Button {
                zoomed = true
            } label: {
                Group {
                    if let ui {
                        Image(uiImage: ui)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Rectangle()
                            .fill(AstralTheme.separator)
                            .shimmer(cornerRadius: 16)
                    }
                }
                .frame(height: 232)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(AstralTheme.separator, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 20, style: .continuous), interactive: false)
        .accessibilityLabel(Text(L("chat.screenshot.a11y", "Chat")))
        .task {
            ui = MediaStore.uiImage(image, thumbnailMax: 1000)
        }
        .fullScreenCover(isPresented: $zoomed) {
            ScreenshotViewer(image: ui)
        }
    }
}

struct ScreenshotViewer: View {
    let image: UIImage?

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var language: LocalizationManager

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let image {
                MagnificationImage(image: image)
            } else {
                ProgressView()
                    .tint(.white)
            }

            VStack {
                HStack {
                    GlassCloseButton { dismiss() }
                    Spacer()
                    if let image {
                        ShareLink(
                            item: Image(uiImage: image),
                            preview: SharePreview(
                                L("chat.screenshot.title", "Chat"),
                                image: Image(uiImage: image))) {
                            AIcon(
                                AstralIcons.share,
                                size: 16,
                                strokeWidth: 2.2,
                                color: .white)
                                .frame(width: 40, height: 40)
                                .liquidGlass(in: Circle(), interactive: true)
                                .contentShape(Circle())
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)
                Spacer()
            }
        }
        .environment(\.layoutDirection, language.layoutDirection)
        .environment(\.locale, Locale(identifier: language.effectiveCode))
    }
}

private struct MagnificationImage: View {
    let image: UIImage
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        GeometryReader { geo in
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: geo.size.width, height: geo.size.height)
                .scaleEffect(scale)
                .offset(offset)
                .gesture(
                    MagnificationGesture()
                        .onChanged { value in
                            scale = min(6, max(1, lastScale * value))
                        }
                        .onEnded { _ in
                            lastScale = scale
                            if scale <= 1.01 {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                    scale = 1
                                    lastScale = 1
                                    offset = .zero
                                    lastOffset = .zero
                                }
                            }
                        })
                .simultaneousGesture(
                    DragGesture()
                        .onChanged { value in
                            guard scale > 1.01 else { return }
                            offset = CGSize(
                                width: lastOffset.width + value.translation.width,
                                height: lastOffset.height + value.translation.height)
                        }
                        .onEnded { _ in
                            lastOffset = offset
                        })
        }
    }
}

// MARK: - User bubble (Liquid Glass Bubble)

struct UserBubble: View {
    let text: String
    let images: [MessageImage]
    var videos: [MessageVideo] = []
    var attachments: [MessageAttachment] = []

    init(
        text: String,
        images: [MessageImage],
        videos: [MessageVideo] = [],
        attachments: [MessageAttachment] = []
    ) {
        self.text = text
        self.images = images
        self.videos = videos
        self.attachments = attachments
    }

    var body: some View {
        HStack {
            Spacer(minLength: 44)

            VStack(alignment: .trailing, spacing: 8) {
                if !attachments.isEmpty {
                    attachmentChips
                }
                if !videos.isEmpty {
                    videoStack
                }
                if !images.isEmpty {
                    imageGrid
                }
                if !text.isEmpty {
                    Text(text)
                        .font(AstralTheme.body(16))
                        .foregroundStyle(AstralTheme.textPrimary)
                        .lineSpacing(3)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .frame(maxWidth: 324, alignment: .trailing)
            .liquidGlass(
                in: RoundedRectangle(cornerRadius: 22, style: .continuous),
                tint: AstralTheme.userBubbleFill.opacity(0.65),
                interactive: false)
        }
        .textSelection(.enabled)
    }

    private var attachmentChips: some View {
        VStack(alignment: .trailing, spacing: 6) {
            ForEach(attachments) { file in
                HStack(spacing: 6) {
                    AIcon(
                        AstralIcons.file,
                        size: 11,
                        strokeWidth: 2.3,
                        color: AstralTheme.textPrimary.opacity(0.8))
                    Text(file.name)
                        .font(AstralTheme.headline(12))
                        .lineLimit(1)
                }
                .foregroundStyle(AstralTheme.textPrimary.opacity(0.85))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .liquidCapsule(tint: AstralTheme.actionFill.opacity(0.08))
            }
        }
    }

    private var videoStack: some View {
        VStack(alignment: .trailing, spacing: 6) {
            ForEach(videos) { video in
                BubbleVideo(video: video)
            }
        }
    }

    @ViewBuilder
    private var imageGrid: some View {
        let chunked = stride(from: 0, to: images.count, by: 2).map {
            Array(images[$0..<min($0 + 2, images.count)])
        }
        VStack(alignment: .trailing, spacing: 6) {
            ForEach(Array(chunked.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 6) {
                    ForEach(row) { image in
                        BubbleImage(image: image)
                    }
                }
            }
        }
    }
}

/// One video inside a user bubble: poster frame + play button + workspace badge.
private struct BubbleVideo: View {
    let video: MessageVideo
    @State private var thumbnail: UIImage?
    @State private var playing = false

    var body: some View {
        Button {
            playing = true
        } label: {
            ZStack(alignment: .bottomLeading) {
                ZStack {
                    if let thumbnail {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Rectangle()
                            .fill(AstralTheme.surfaceSecondary)
                    }
                    Circle()
                        .fill(Color.black.opacity(0.60))
                        .frame(width: 38, height: 38)
                    Image(systemName: "play.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 210, height: 132)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 0.8))

                Text(video.fileName)
                    .font(AstralTheme.mono(10).weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.black.opacity(0.55)))
                    .padding(8)
            }
        }
        .buttonStyle(.plain)
        .task {
            if let url = MediaStore.videoURL(for: video) {
                thumbnail = MediaStore.videoThumbnail(for: url, maxDimension: 360)
            }
        }
        .fullScreenCover(isPresented: $playing) {
            if let url = MediaStore.videoURL(for: video) {
                FullScreenVideoViewer(url: url, title: video.fileName)
            }
        }
    }
}

/// One image inside a user bubble.
private struct BubbleImage: View {
    let image: MessageImage
    @State private var ui: UIImage?

    var body: some View {
        Group {
            if let ui {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle()
                    .fill(AstralTheme.separator)
                    .shimmer(cornerRadius: 16)
            }
        }
        .frame(width: 132, height: 132)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 0.8))
        .task {
            ui = MediaStore.uiImage(image, thumbnailMax: 320)
        }
    }
}

// MARK: - Assistant message (Astral AI Header + Copy Action)

struct AssistantCard: View {
    let message: ChatMessage
    @State private var copied = false

    private var cleanedContent: String {
        TextToolProtocol.cleanVisibleText(message.content)
    }

    var body: some View {
        let displayContent = cleanedContent
        if !displayContent.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(AstralTheme.actionFill.opacity(0.08))
                            .frame(width: 24, height: 24)
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.20), lineWidth: 0.7))
                        Image("AstralMark")
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 15, height: 15)
                    }
                    .accessibilityHidden(true)

                    Text(AppIdentity.appName)
                        .font(AstralTheme.headline(12.5))
                        .foregroundStyle(AstralTheme.textSecondary)

                    Spacer(minLength: 4)

                    SpeakMessageButton(messageID: message.id, text: displayContent)

                    Button {
                        UIPasteboard.general.string = displayContent
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                            copied = true
                        }
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 1_500_000_000)
                            withAnimation(.smooth(duration: 0.25)) {
                                copied = false
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            if copied {
                                AIcon(AstralIcons.check, size: 11, strokeWidth: 2.5, color: AstralTheme.success)
                                Text(L("common.copied", "Shared"))
                                    .font(AstralTheme.mono(10).weight(.semibold))
                                    .foregroundStyle(AstralTheme.success)
                            } else {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(AstralTheme.textSecondary.opacity(0.75))
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .liquidCapsule(tint: AstralTheme.actionFill.opacity(0.05))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(L("common.copy", "Shared")))
                }

                MarkdownView(displayContent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .padding(.vertical, 2)
        } else {
            EmptyView()
        }
    }
}

private struct SpeakMessageButton: View {
    let messageID: UUID
    let text: String

    @ObservedObject private var voice = VoiceController.shared

    private var isSpeaking: Bool {
        voice.speakingMessageID == messageID
    }

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            voice.toggleSpeak(messageID: messageID, text: text)
        } label: {
            Image(systemName: isSpeaking ? "speaker.wave.2.fill" : "speaker.wave.2")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(isSpeaking ? AstralTheme.orbGreen : AstralTheme.textSecondary.opacity(0.75))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .liquidCapsule(tint: isSpeaking ? AstralTheme.orbGreen.opacity(0.14) : AstralTheme.actionFill.opacity(0.05))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(L(isSpeaking ? "voice.stopSpeak" : "voice.speak", "Chat")))
    }
}

// MARK: - Tool chip

struct ToolChip: View {
    let message: ChatMessage

    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.smooth(duration: 0.25)) {
                    expanded.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    AIcon(
                        AstralIcons.terminal,
                        size: 12,
                        strokeWidth: 2.2,
                        color: AstralTheme.textSecondary)
                        .frame(width: 24, height: 24)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(AstralTheme.surfaceSecondary))

                    Text(message.name ?? L("chat.tool", "Chat"))
                        .font(AstralTheme.mono(12))
                        .foregroundStyle(AstralTheme.textSecondary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    AIcon(
                        AstralIcons.chevronDown,
                        size: 11,
                        strokeWidth: 2.2,
                        color: AstralTheme.textSecondary)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                }
            }
            .buttonStyle(.plain)

            Group {
                if expanded {
                    Text(message.content)
                        .textSelection(.enabled)
                } else {
                    Text(message.content)
                        .textSelection(.disabled)
                }
            }
            .font(AstralTheme.mono(12))
            .foregroundStyle(AstralTheme.textSecondary)
            .lineLimit(expanded ? nil : 2)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .animation(.smooth(duration: 0.25), value: expanded)
    }
}

// MARK: - Streaming view

struct StreamingCard: View {
    let text: String

    private var cleanedText: String {
        TextToolProtocol.cleanVisibleText(text)
    }

    var body: some View {
        let visible = cleanedText
        HStack(alignment: .bottom, spacing: 6) {
            if visible.isEmpty {
                HStack(spacing: 7) {
                    ActivityOrb(color: AstralTheme.orbGreen, size: 14)
                    HStack(spacing: 5) {
                        ForEach(0..<3, id: \.self) { index in
                            ThinkingDot(delay: Double(index) * 0.18)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .liquidCapsule(tint: AstralTheme.actionFill.opacity(0.06))
                .padding(.vertical, 4)
            } else {
                MarkdownView(visible)
                    .frame(maxWidth: .infinity, alignment: .leading)
                TypingCaret()
                    .padding(.bottom, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ThinkingDot: View {
    let delay: Double
    @State private var pulsing = false

    var body: some View {
        Circle()
            .fill(AstralTheme.textSecondary.opacity(0.65))
            .frame(width: 6.5, height: 6.5)
            .offset(y: pulsing ? -2.5 : 2)
            .animation(
                .easeInOut(duration: 0.55).repeatForever(autoreverses: true).delay(delay),
                value: pulsing)
            .onAppear { pulsing = true }
    }
}


// MARK: - V9.0 Collapsible Steps & Thinking Drawer ("عرض الخطوات والتفكير")

struct TurnStepItem: Identifiable, Equatable {
    let id: String
    let toolName: String
    let detail: String
    var isError: Bool = false
}

struct TurnThinkingGroup: Identifiable, Equatable {
    let id: String
    var thoughts: [String]
    var steps: [TurnStepItem]
}

/// A refined, collapsible Liquid Glass card that neatly groups the agent's
/// internal reasoning and executed tool steps so the main chat bubble stays
/// 100% clean and readable.
struct ThinkingStepsDrawer: View {
    let group: TurnThinkingGroup
    @EnvironmentObject private var language: LocalizationManager
    @State private var expanded = false

    private var isArabic: Bool {
        language.effectiveCode == "ar"
    }

    private var totalItemsCount: Int {
        max(1, group.steps.count + group.thoughts.count)
    }

    private func iconForTool(_ name: String) -> String {
        switch name {
        case "exec", "run_python", "run_javascript", "cloud_exec": return AstralIcons.terminal
        case "web_search": return AstralIcons.search
        case "web_fetch", "browser_open", "browser_read_text": return AstralIcons.browser
        case "browser_click", "browser_type", "browser_scroll", "browser_screenshot": return AstralIcons.compass
        case "file_write", "file_read", "file_list", "project_create": return AstralIcons.fileCode
        case "send_video": return AstralIcons.play
        case "github_api", "telegram_bot", "mcp_call", "plugin_call": return AstralIcons.plug
        default: return AstralIcons.sparkles
        }
    }

    private func labelForTool(_ name: String) -> String {
        switch name {
        case "exec": return isArabic ? "طرفية لينكس (exec)" : "Linux Shell (exec)"
        case "web_search": return isArabic ? "بحث الويب" : "Web Search"
        case "web_fetch": return isArabic ? "قراءة صفحة ويب" : "Read Web Page"
        case "browser_open": return isArabic ? "فتح المتصفح" : "Open Browser"
        case "browser_screenshot": return isArabic ? "لقطة شاشة للمتصفح" : "Browser Screenshot"
        case "run_python": return "Python 3.12"
        case "run_javascript": return "Node.js"
        case "file_write": return isArabic ? "كتابة ملف" : "Write File"
        case "file_read": return isArabic ? "قراءة ملف" : "Read File"
        case "send_video": return isArabic ? "محرك الفيديو" : "Video Engine"
        case "update_tasks": return isArabic ? "تحديث خطة المهام" : "Update Task Plan"
        case "github_api": return "GitHub"
        case "telegram_bot": return "Telegram Bot"
        case "mcp_call": return "MCP Server"
        case "plugin_call": return isArabic ? "إضافة / موصّل" : "Plugin Connector"
        default: return name
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                    expanded.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(AstralTheme.orbGreen.opacity(0.16))
                            .frame(width: 26, height: 26)
                        AIcon(
                            AstralIcons.sparkles,
                            size: 13,
                            strokeWidth: 2.2,
                            color: AstralTheme.orbGreen)
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        Text(expanded
                             ? L("chat.stepsThinking.hide", "Chat")
                             : L("chat.stepsThinking.title", "Chat"))
                            .font(AstralTheme.headline(12.5))
                            .foregroundStyle(AstralTheme.textPrimary)
                        if !expanded, let lastStep = group.steps.last {
                            Text(labelForTool(lastStep.toolName))
                                .font(AstralTheme.mono(10))
                                .foregroundStyle(AstralTheme.textSecondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 6)

                    Text(String(format: L("chat.stepsThinking.stepsCount", "Chat"), totalItemsCount))
                        .font(AstralTheme.mono(10).weight(.semibold))
                        .foregroundStyle(AstralTheme.orbGreen)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule(style: .continuous)
                                .fill(AstralTheme.orbGreen.opacity(0.14)))

                    AIcon(
                        AstralIcons.chevronDown,
                        size: 11.5,
                        strokeWidth: 2.3,
                        color: AstralTheme.textSecondary)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                Divider()
                    .overlay(AstralTheme.separator)

                VStack(alignment: .leading, spacing: 12) {
                    if !group.thoughts.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(AstralTheme.accent)
                                    .frame(width: 6, height: 6)
                                Text(L("chat.stepsThinking.thinkingHeader", "Chat"))
                                    .font(AstralTheme.mono(10.5).weight(.bold))
                                    .foregroundStyle(AstralTheme.accent)
                            }

                            ForEach(Array(group.thoughts.enumerated()), id: \.offset) { _, thought in
                                Text(thought)
                                    .font(AstralTheme.body(12.5))
                                    .foregroundStyle(AstralTheme.textSecondary)
                                    .lineSpacing(3)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(AstralTheme.actionFill.opacity(0.045)))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .stroke(AstralTheme.separator.opacity(0.6), lineWidth: 0.7))
                            }
                        }
                    }

                    if !group.steps.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(AstralTheme.orbGreen)
                                    .frame(width: 6, height: 6)
                                Text(L("chat.stepsThinking.commandsHeader", "Chat"))
                                    .font(AstralTheme.mono(10.5).weight(.bold))
                                    .foregroundStyle(AstralTheme.orbGreen)
                            }

                            ForEach(group.steps) { step in
                                HStack(alignment: .top, spacing: 9) {
                                    AIcon(
                                        iconForTool(step.toolName),
                                        size: 12,
                                        strokeWidth: 2.1,
                                        color: step.isError ? AstralTheme.danger : AstralTheme.orbGreen)
                                        .frame(width: 22, height: 22)
                                        .background(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .fill((step.isError ? AstralTheme.danger : AstralTheme.orbGreen).opacity(0.14)))

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(labelForTool(step.toolName))
                                            .font(AstralTheme.headline(12))
                                            .foregroundStyle(AstralTheme.textPrimary)
                                        if !step.detail.isEmpty {
                                            Text(step.detail)
                                                .font(AstralTheme.mono(10.5))
                                                .foregroundStyle(AstralTheme.textSecondary)
                                                .lineLimit(3)
                                                .fixedSize(horizontal: false, vertical: true)
                                        }
                                    }

                                    Spacer(minLength: 4)

                                    AIcon(
                                        step.isError ? AstralIcons.close : AstralIcons.check,
                                        size: 11,
                                        strokeWidth: 2.5,
                                        color: step.isError ? AstralTheme.danger : AstralTheme.orbGreen)
                                        .padding(.top, 4)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(AstralTheme.actionFill.opacity(0.04)))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .stroke(AstralTheme.separator.opacity(0.55), lineWidth: 0.7))
                            }
                        }
                    }
                }
                .padding(12)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
