import Foundation
import Combine

// MARK: - Human-in-the-Loop Tool Approvals

public enum ApprovalRisk: String, Equatable {
    case destructive
    case external
    case cloud
}

public struct PendingApproval: Identifiable, Equatable {
    public let id: UUID
    public let toolName: String
    public let summary: String
    public let detail: String
    public let risk: ApprovalRisk

    public init(
        id: UUID = UUID(),
        toolName: String,
        summary: String,
        detail: String,
        risk: ApprovalRisk
    ) {
        self.id = id
        self.toolName = toolName
        self.summary = summary
        self.detail = detail
        self.risk = risk
    }
}

/// Coordinates Human-in-the-Loop confirmations before high-impact agent actions
/// (destructive shell commands or external messaging/API writes).
@MainActor
public final class ApprovalManager: ObservableObject {

    public static let shared = ApprovalManager()

    @Published public private(set) var pending: PendingApproval?

    private struct QueuedRequest {
        let approval: PendingApproval
        let continuation: CheckedContinuation<Bool, Never>
    }

    private var queue: [QueuedRequest] = []
    private var activeContinuation: CheckedContinuation<Bool, Never>?

    public var isEnabled: Bool {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return false
        }
        if let stored = UserDefaults.standard.object(forKey: "astral.requireApprovals") as? Bool {
            return stored
        }
        return true
    }

    public init() {}

    /// Classifies whether a tool call requires explicit user approval.
    public static func evaluateRisk(
        toolName: String,
        arguments: [String: JSONValue]
    ) -> (risk: ApprovalRisk, summary: String, detail: String)? {
        switch toolName {
        case "exec", "cloud_exec":
            let cmd = (arguments["command"]?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let lowered = cmd.lowercased()
            let destructivePatterns = [
                "rm -rf", "rm -fr", "rm -r ", "mkfs", "dd if=", "chmod 777",
                "> /etc/", "> /boot/", "shutdown", "reboot",
            ]
            if destructivePatterns.contains(where: { lowered.contains($0) }) {
                return (
                    risk: .destructive,
                    summary: toolName == "cloud_exec" ? "Destructive cloud command" : "Destructive shell command",
                    detail: String(cmd.prefix(240))
                )
            }
            return nil

        case "file_delete":
            let path = arguments["path"]?.stringValue ?? ""
            if path.contains("*") || path == "/" || path.hasPrefix("Projects/") {
                return (
                    risk: .destructive,
                    summary: "Delete workspace file",
                    detail: path
                )
            }
            return nil

        case "telegram_bot":
            let action = (arguments["action"]?.stringValue ?? "send").lowercased()
            if action.contains("send") || action.contains("post") || action.contains("delete") {
                let text = arguments["text"]?.stringValue ?? arguments["message"]?.stringValue ?? ""
                return (
                    risk: .external,
                    summary: "Send Telegram message",
                    detail: String(text.prefix(200))
                )
            }
            return nil

        case "github_api":
            let method = (arguments["method"]?.stringValue ?? "GET").uppercased()
            if method != "GET" {
                let path = arguments["path"]?.stringValue ?? arguments["endpoint"]?.stringValue ?? ""
                return (
                    risk: .external,
                    summary: "GitHub \(method) request",
                    detail: path
                )
            }
            return nil

        case "plugin_call":
            let plugin = (arguments["plugin"]?.stringValue ?? "").lowercased()
            if ["slack", "discord", "webhook"].contains(plugin) {
                let payload = arguments["text"]?.stringValue ?? arguments["query"]?.stringValue ?? ""
                return (
                    risk: .external,
                    summary: "Send via \(plugin.capitalized)",
                    detail: String(payload.prefix(200))
                )
            }
            return nil

        default:
            return nil
        }
    }

    /// Suspends the tool execution until the user taps Approve or Deny.
    public func requestApproval(
        toolName: String,
        summary: String,
        detail: String,
        risk: ApprovalRisk
    ) async -> Bool {
        let approval = PendingApproval(
            toolName: toolName,
            summary: summary,
            detail: detail,
            risk: risk)

        return await withCheckedContinuation { continuation in
            if pending == nil {
                pending = approval
                activeContinuation = continuation
            } else {
                queue.append(QueuedRequest(approval: approval, continuation: continuation))
            }
        }
    }

    public func resolve(id: UUID, approved: Bool) {
        guard pending?.id == id else { return }
        let cont = activeContinuation
        pending = nil
        activeContinuation = nil
        cont?.resume(returning: approved)
        advanceQueue()
    }

    public func cancelAll() {
        if let cont = activeContinuation {
            pending = nil
            activeContinuation = nil
            cont.resume(returning: false)
        }
        let queued = queue
        queue.removeAll()
        for item in queued {
            item.continuation.resume(returning: false)
        }
    }

    private func advanceQueue() {
        guard pending == nil, !queue.isEmpty else { return }
        let next = queue.removeFirst()
        pending = next.approval
        activeContinuation = next.continuation
    }
}
