import Foundation

// MARK: - SkillLoadTool (On-Demand Progressive Disclosure)

@MainActor
final class SkillLoadTool: AgentTool {
    let name = "skill_load"

    var spec: ToolSpec {
        ToolSpec(
            name: name,
            description: "Load the full instructions of an enabled skill on demand by its slug or name. Call this whenever one of the AVAILABLE SKILLS matches the user's task.",
            parameters: .object([
                "type": .string("object"),
                "properties": .object([
                    "name": .object([
                        "type": .string("string"),
                        "description": .string("Skill slug or display name, e.g. 'deep-research' or 'code-architect'"),
                    ]),
                ]),
                "required": .array([.string("name")]),
            ]))
    }

    func execute(arguments: [String: JSONValue], context: ToolContext) async throws -> ToolResult {
        guard let query = arguments["name"]?.stringValue,
              !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ToolResult(content: "Error: missing required parameter 'name'.", isError: true)
        }
        guard let skill = SkillStore.shared.skill(matching: query) else {
            let available = SkillStore.shared.enabledSkills.map(\.slug).joined(separator: ", ")
            return ToolResult(
                content: "Skill '\(query)' not found. Enabled skills: \(available.isEmpty ? "none" : available)",
                isError: true)
        }
        let instructions = skill.instructions.trimmingCharacters(in: .whitespacesAndNewlines)
        return ToolResult(
            content: "<skill name=\"\(skill.name)\" slug=\"\(skill.slug)\" version=\"\(skill.version)\">\n\(instructions)\n</skill>",
            isError: false)
    }
}

// MARK: - Memory Tools (MEMORY.md)

@MainActor
final class MemorySaveTool: AgentTool {
    let name = "memory_save"

    var spec: ToolSpec {
        ToolSpec(
            name: name,
            description: "Save or update a durable fact, user preference, or project detail into persistent cross-session memory (MEMORY.md). Use for information useful across future chats.",
            parameters: .object([
                "type": .string("object"),
                "properties": .object([
                    "key": .object([
                        "type": .string("string"),
                        "description": .string("Short identifier for the memory, e.g. 'preferred_language', 'github_repo', 'writing_style'"),
                    ]),
                    "value": .object([
                        "type": .string("string"),
                        "description": .string("The concise fact or preference to remember"),
                    ]),
                    "scope": .object([
                        "type": .string("string"),
                        "description": .string("Optional scope: 'global' (default) or a project name"),
                    ]),
                ]),
                "required": .array([.string("key"), .string("value")]),
            ]))
    }

    func execute(arguments: [String: JSONValue], context: ToolContext) async throws -> ToolResult {
        guard let key = arguments["key"]?.stringValue,
              !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let value = arguments["value"]?.stringValue,
              !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ToolResult(content: "Error: 'key' and 'value' are required.", isError: true)
        }
        let scope = arguments["scope"]?.stringValue ?? "global"
        let saved = MemoryStore.shared.save(key: key, value: value, scope: scope)
        return ToolResult(content: "Saved memory [\(saved.scope)] \(saved.key) = \(saved.value)", isError: false)
    }
}

@MainActor
final class MemoryReadTool: AgentTool {
    let name = "memory_read"

    var spec: ToolSpec {
        ToolSpec(
            name: name,
            description: "Read persistent cross-session memories stored in MEMORY.md, optionally filtered by scope.",
            parameters: .object([
                "type": .string("object"),
                "properties": .object([
                    "scope": .object([
                        "type": .string("string"),
                        "description": .string("Optional scope filter (e.g. 'global' or project name). Omit for all."),
                    ]),
                ]),
            ]))
    }

    func execute(arguments: [String: JSONValue], context: ToolContext) async throws -> ToolResult {
        let scope = arguments["scope"]?.stringValue
        let items = MemoryStore.shared.list(scope: scope)
        guard !items.isEmpty else {
            return ToolResult(content: "No saved memories found.", isError: false)
        }
        let formatted = items.map { "[\($0.scope)] \($0.key): \($0.value)" }.joined(separator: "\n")
        return ToolResult(content: formatted, isError: false)
    }
}

@MainActor
final class MemoryDeleteTool: AgentTool {
    let name = "memory_delete"

    var spec: ToolSpec {
        ToolSpec(
            name: name,
            description: "Delete a saved memory entry by key.",
            parameters: .object([
                "type": .string("object"),
                "properties": .object([
                    "key": .object([
                        "type": .string("string"),
                        "description": .string("The key of the memory entry to remove"),
                    ]),
                    "scope": .object([
                        "type": .string("string"),
                        "description": .string("Optional scope to narrow deletion"),
                    ]),
                ]),
                "required": .array([.string("key")]),
            ]))
    }

    func execute(arguments: [String: JSONValue], context: ToolContext) async throws -> ToolResult {
        guard let key = arguments["key"]?.stringValue,
              !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ToolResult(content: "Error: 'key' is required.", isError: true)
        }
        let scope = arguments["scope"]?.stringValue
        let removed = MemoryStore.shared.delete(key: key, scope: scope)
        return ToolResult(
            content: removed ? "Deleted memory '\(key)'." : "Memory '\(key)' not found.",
            isError: !removed)
    }
}
