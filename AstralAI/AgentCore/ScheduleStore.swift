import Foundation
import Combine

// MARK: - Scheduled & Recurring Agent Tasks

public enum ScheduleCadence: String, Codable, CaseIterable, Identifiable {
    case once
    case hourly
    case daily
    case weekly

    public var id: String { rawValue }

    public var intervalSeconds: TimeInterval {
        switch self {
        case .once: return 0
        case .hourly: return 3600
        case .daily: return 86_400
        case .weekly: return 604_800
        }
    }

    public var localizedLabel: String {
        switch self {
        case .once: return L("schedule.cadence.once", "Settings")
        case .hourly: return L("schedule.cadence.hourly", "Settings")
        case .daily: return L("schedule.cadence.daily", "Settings")
        case .weekly: return L("schedule.cadence.weekly", "Settings")
        }
    }
}

public struct ScheduledAgentTask: Codable, Equatable, Identifiable {
    public var id: UUID
    public var title: String
    public var prompt: String
    public var cadence: ScheduleCadence
    public var isEnabled: Bool
    public var nextRunAt: Date
    public var lastRunAt: Date?
    public var lastSummary: String?

    public init(
        id: UUID = UUID(),
        title: String,
        prompt: String,
        cadence: ScheduleCadence = .daily,
        isEnabled: Bool = true,
        nextRunAt: Date = Date().addingTimeInterval(3600),
        lastRunAt: Date? = nil,
        lastSummary: String? = nil
    ) {
        self.id = id
        self.title = title
        self.prompt = prompt
        self.cadence = cadence
        self.isEnabled = isEnabled
        self.nextRunAt = nextRunAt
        self.lastRunAt = lastRunAt
        self.lastSummary = lastSummary
    }
}

/// Manages recurring and one-off scheduled agent tasks, persisted to disk and
/// checked by both `BackgroundManager` and foreground catch-up.
@MainActor
public final class ScheduleStore: ObservableObject {

    public static let shared = ScheduleStore()

    @Published public private(set) var tasks: [ScheduledAgentTask] = []

    private let storageURL: URL

    public init(storageURL: URL? = nil) {
        if let storageURL {
            self.storageURL = storageURL
        } else {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            self.storageURL = docs.appendingPathComponent("AstralSchedules.json")
        }
        load()
    }

    @discardableResult
    public func add(
        title: String,
        prompt: String,
        cadence: ScheduleCadence,
        firstRunAt: Date? = nil
    ) -> ScheduledAgentTask {
        let next = firstRunAt ?? Self.defaultNextDate(for: cadence, from: Date())
        let task = ScheduledAgentTask(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            prompt: prompt.trimmingCharacters(in: .whitespacesAndNewlines),
            cadence: cadence,
            isEnabled: true,
            nextRunAt: next)
        tasks.insert(task, at: 0)
        persist()
        return task
    }

    public func toggle(_ id: UUID) {
        guard let idx = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[idx].isEnabled.toggle()
        if tasks[idx].isEnabled, tasks[idx].nextRunAt <= Date() {
            tasks[idx].nextRunAt = Self.defaultNextDate(for: tasks[idx].cadence, from: Date())
        }
        persist()
    }

    public func delete(_ id: UUID) {
        tasks.removeAll { $0.id == id }
        persist()
    }

    public func dueTasks(at now: Date = Date()) -> [ScheduledAgentTask] {
        tasks.filter { $0.isEnabled && $0.nextRunAt <= now }
    }

    public func markCompleted(_ id: UUID, summary: String, at now: Date = Date()) {
        guard let idx = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[idx].lastRunAt = now
        tasks[idx].lastSummary = String(summary.prefix(240))
        if tasks[idx].cadence == .once {
            tasks[idx].isEnabled = false
        } else {
            tasks[idx].nextRunAt = Self.nextDate(after: now, cadence: tasks[idx].cadence)
        }
        persist()
    }

    public static func defaultNextDate(for cadence: ScheduleCadence, from now: Date) -> Date {
        switch cadence {
        case .once: return now.addingTimeInterval(3600)
        case .hourly: return now.addingTimeInterval(3600)
        case .daily: return now.addingTimeInterval(86_400)
        case .weekly: return now.addingTimeInterval(604_800)
        }
    }

    public static func nextDate(after date: Date, cadence: ScheduleCadence) -> Date {
        date.addingTimeInterval(max(3600, cadence.intervalSeconds))
    }

    private func load() {
        guard let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode([ScheduledAgentTask].self, from: data) else {
            tasks = []
            return
        }
        tasks = decoded
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(tasks) {
            try? data.write(to: storageURL, options: [.atomic])
        }
    }
}

// MARK: - ScheduleTaskTool

@MainActor
final class ScheduleTaskTool: AgentTool {
    let name = "schedule_task"

    var spec: ToolSpec {
        ToolSpec(
            name: name,
            description: "Schedule a recurring or one-off autonomous agent task (once, hourly, daily, or weekly). The task runs automatically when due and notifies the user.",
            parameters: .object([
                "type": .string("object"),
                "properties": .object([
                    "title": .object([
                        "type": .string("string"),
                        "description": .string("Short human-readable title, e.g. 'Daily AI News Digest'"),
                    ]),
                    "prompt": .object([
                        "type": .string("string"),
                        "description": .string("The full instruction for Astral AI to execute when the schedule fires"),
                    ]),
                    "cadence": .object([
                        "type": .string("string"),
                        "description": .string("One of: once, hourly, daily, weekly"),
                    ]),
                ]),
                "required": .array([.string("title"), .string("prompt")]),
            ]))
    }

    func execute(arguments: [String: JSONValue], context: ToolContext) async throws -> ToolResult {
        guard let title = arguments["title"]?.stringValue,
              !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let prompt = arguments["prompt"]?.stringValue,
              !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ToolResult(content: "Error: 'title' and 'prompt' are required.", isError: true)
        }
        let cadenceRaw = (arguments["cadence"]?.stringValue ?? "daily").lowercased()
        let cadence = ScheduleCadence(rawValue: cadenceRaw) ?? .daily
        let created = ScheduleStore.shared.add(title: title, prompt: prompt, cadence: cadence)
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return ToolResult(
            content: "Scheduled '\(created.title)' (\(created.cadence.rawValue)). Next run: \(formatter.string(from: created.nextRunAt)).",
            isError: false)
    }
}

// MARK: - Durable Cloud Agent Runtime Client (eve / Vercel Companion)

/// Optional bridge to a companion 24/7 Durable Cloud Agent runtime (such as a
/// self-hosted Vercel `eve` agent). Stores the endpoint URL in UserDefaults and
/// bearer token in Keychain.
@MainActor
public final class DurableCloudRuntime: ObservableObject {

    public static let shared = DurableCloudRuntime()

    private static let urlKey = "astral.durableRuntime.url"
    private static let tokenAccount = "durable-runtime-token"

    @Published public var endpointURL: String {
        didSet {
            UserDefaults.standard.set(endpointURL.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Self.urlKey)
        }
    }

    @Published public private(set) var hasToken: Bool = false

    public var isConfigured: Bool {
        !endpointURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private init() {
        self.endpointURL = UserDefaults.standard.string(forKey: Self.urlKey) ?? ""
        self.hasToken = !((try? KeychainStore.get(account: Self.tokenAccount))?.isEmpty ?? true)
    }

    public func saveToken(_ token: String) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            try? KeychainStore.delete(account: Self.tokenAccount)
            hasToken = false
        } else {
            try? KeychainStore.save(trimmed, account: Self.tokenAccount)
            hasToken = true
        }
    }

    public func currentToken() -> String? {
        try? KeychainStore.get(account: Self.tokenAccount)
    }

    /// Triggers a durable cloud run on the configured `eve` / companion endpoint.
    public func dispatchTask(prompt: String, sessionID: UUID) async throws -> String {
        let raw = endpointURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: raw) else {
            throw LLMError.invalidURL(raw)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = currentToken(), !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let body: [String: Any] = [
            "sessionId": sessionID.uuidString,
            "prompt": prompt,
            "source": "astral-ios",
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 500
        let text = String(data: data, encoding: .utf8) ?? ""
        guard (200...299).contains(code) else {
            throw LLMError.badResponse("HTTP \(code): \(String(text.prefix(180)))")
        }
        return text.isEmpty ? "Dispatched to durable cloud runtime." : String(text.prefix(1500))
    }
}
