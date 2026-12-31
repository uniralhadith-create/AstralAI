import Foundation
import Combine

// MARK: - Persistent Long-Term Memory (MEMORY.md + Structured Store)

public struct MemoryEntry: Codable, Equatable, Identifiable {
    public var id: UUID
    public var scope: String
    public var key: String
    public var value: String
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        scope: String = "global",
        key: String,
        value: String,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.scope = scope
        self.key = key
        self.value = value
        self.updatedAt = updatedAt
    }
}

/// Manages persistent cross-session user & project memory.
///
/// Memories are persisted in JSON for reliable structured reads/deletes AND
/// mirrored to `/home/astral/MEMORY.md` (inside `WorkspaceStore`) so both the
/// user and shell tools can inspect them transparently.
@MainActor
public final class MemoryStore: ObservableObject {

    public static let shared = MemoryStore()

    @Published public private(set) var entries: [MemoryEntry] = []

    private let storageURL: URL
    private let markdownURL: URL?
    private let fileManager = FileManager.default

    public init(directory: URL? = nil, mirrorMarkdown: Bool = true) {
        let baseDir: URL
        if let directory {
            baseDir = directory
        } else {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            baseDir = support.appendingPathComponent("AstralMemory", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        self.storageURL = baseDir.appendingPathComponent("memories.json")
        if mirrorMarkdown {
            if let directory {
                self.markdownURL = directory.appendingPathComponent("MEMORY.md")
            } else {
                self.markdownURL = WorkspaceStore.shared.rootURL.appendingPathComponent("MEMORY.md")
            }
        } else {
            self.markdownURL = nil
        }
        load()
    }

    // MARK: CRUD

    @discardableResult
    public func save(key: String, value: String, scope: String = "global") -> MemoryEntry {
        let cleanKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanScope = Self.normalizedScope(scope)

        if let index = entries.firstIndex(where: {
            $0.scope.lowercased() == cleanScope.lowercased()
                && $0.key.lowercased() == cleanKey.lowercased()
        }) {
            entries[index].value = cleanValue
            entries[index].updatedAt = Date()
            let updated = entries[index]
            persist()
            return updated
        }

        let entry = MemoryEntry(scope: cleanScope, key: cleanKey, value: cleanValue)
        entries.insert(entry, at: 0)
        persist()
        return entry
    }

    @discardableResult
    public func delete(key: String, scope: String? = nil) -> Bool {
        let cleanKey = key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let before = entries.count
        entries.removeAll { entry in
            let keyMatch = entry.key.lowercased() == cleanKey
            if let scope, !scope.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return keyMatch && entry.scope.lowercased() == Self.normalizedScope(scope).lowercased()
            }
            return keyMatch
        }
        let removed = entries.count != before
        if removed { persist() }
        return removed
    }

    public func delete(id: UUID) {
        entries.removeAll { $0.id == id }
        persist()
    }

    public func clearAll() {
        entries.removeAll()
        persist()
    }

    public func list(scope: String? = nil) -> [MemoryEntry] {
        guard let scope, !scope.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return entries
        }
        let target = Self.normalizedScope(scope).lowercased()
        return entries.filter { $0.scope.lowercased() == target }
    }

    // MARK: System Prompt Block

    /// Concise memory block injected into agent system prompts so the agent
    /// remembers user preferences and project facts across sessions.
    public func promptBlock(maxEntries: Int = 30) -> String {
        guard !entries.isEmpty else { return "" }
        let selected = entries.prefix(maxEntries)
        var lines = [
            "USER MEMORY (persistent facts saved across sessions — update with `memory_save` or remove with `memory_delete` when the user shares durable preferences or project context):"
        ]
        for item in selected {
            let prefix = item.scope == "global" ? "" : "[\(item.scope)] "
            lines.append("- \(prefix)\(item.key): \(item.value)")
        }
        return lines.joined(separator: "\n")
    }

    // MARK: Persistence

    private static func normalizedScope(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "global" : trimmed
    }

    private func load() {
        guard let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode([MemoryEntry].self, from: data) else {
            entries = []
            return
        }
        entries = decoded
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(entries) {
            try? data.write(to: storageURL, options: [.atomic])
        }
        if let markdownURL {
            let md = renderMarkdown()
            try? md.data(using: .utf8)?.write(to: markdownURL, options: [.atomic])
            if markdownURL.deletingLastPathComponent() == WorkspaceStore.shared.rootURL {
                WorkspaceStore.shared.refresh()
            }
        }
    }

    private func renderMarkdown() -> String {
        var out = "# Astral AI Memory\n\n"
        if entries.isEmpty {
            out += "_No saved memories yet._\n"
            return out
        }
        let grouped = Dictionary(grouping: entries, by: \.scope)
        for scope in grouped.keys.sorted() {
            out += "## \(scope == "global" ? "General" : scope)\n\n"
            for item in grouped[scope] ?? [] {
                out += "- **\(item.key)**: \(item.value)\n"
            }
            out += "\n"
        }
        return out
    }
}
