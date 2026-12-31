import XCTest
@testable import AstralAI

@MainActor
final class AgentEvalTests: XCTestCase {

    // MARK: - 1. On-Demand Skills (Progressive Disclosure)

    func testOnDemandSkillCatalogIsCompactAndLoadsFullInstructions() async throws {
        let temp = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("eval-skills-\(UUID().uuidString)")
        let store = SkillStore(directory: temp)
        defer { try? FileManager.default.removeItem(at: temp) }

        let target = SkillCatalog.builtins[0]
        store.install(target, enabled: true)

        let catalog = store.onDemandCatalogPromptBlock()
        XCTAssertTrue(catalog.contains("skill_load"), "Catalog must instruct agent to use skill_load")
        XCTAssertTrue(catalog.contains(target.slug))
        XCTAssertLessThan(catalog.count, store.activePromptBlock().count,
                          "On-demand catalog must be significantly smaller than full skill injection")

        let resolved = store.skill(matching: target.slug)
        XCTAssertEqual(resolved?.slug, target.slug)
        XCTAssertFalse(resolved?.instructions.isEmpty ?? true)
    }

    // MARK: - 2. Persistent Long-Term Memory (MEMORY.md)

    func testMemoryStoreSaveReadUpdateDeleteAndMarkdownMirror() throws {
        let temp = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("eval-memory-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: temp) }

        let store = MemoryStore(directory: temp, mirrorMarkdown: true)
        store.save(key: "language", value: "Egyptian Arabic", scope: "global")
        store.save(key: "repo", value: "AstralAI", scope: "ios-app")

        XCTAssertEqual(store.entries.count, 2)
        XCTAssertEqual(store.list(scope: "ios-app").count, 1)

        // Update existing key in place
        store.save(key: "language", value: "Arabic & English", scope: "global")
        XCTAssertEqual(store.entries.count, 2)
        XCTAssertTrue(store.promptBlock().contains("Arabic & English"))

        // Verify MEMORY.md mirror exists and contains formatted entries
        let mdURL = temp.appendingPathComponent("MEMORY.md")
        let md = try String(contentsOf: mdURL, encoding: .utf8)
        XCTAssertTrue(md.contains("# Astral AI Memory"))
        XCTAssertTrue(md.contains("**language**"))
        XCTAssertTrue(md.contains("## ios-app"))

        // Reload from disk verifies durability
        let reloaded = MemoryStore(directory: temp, mirrorMarkdown: true)
        XCTAssertEqual(reloaded.entries.count, 2)

        XCTAssertTrue(reloaded.delete(key: "repo", scope: "ios-app"))
        XCTAssertEqual(reloaded.entries.count, 1)
    }

    // MARK: - 3. Human-in-the-Loop Risk Evaluation & Async Approval Flow

    func testApprovalManagerClassifiesRiskAndResolvesAsync() async {
        // Safe read-only commands must not trigger approval
        XCTAssertNil(ApprovalManager.evaluateRisk(
            toolName: "exec",
            arguments: ["command": .string("ls -la /home/astral")]))

        // Destructive rm -rf must trigger destructive risk
        let rmRisk = ApprovalManager.evaluateRisk(
            toolName: "exec",
            arguments: ["command": .string("rm -rf /home/astral/old")])
        XCTAssertEqual(rmRisk?.risk, .destructive)

        // External Telegram send must trigger external risk
        let tgRisk = ApprovalManager.evaluateRisk(
            toolName: "telegram_bot",
            arguments: ["action": .string("send"), "text": .string("Hello")])
        XCTAssertEqual(tgRisk?.risk, .external)

        // Async approve/deny lifecycle
        let manager = ApprovalManager()
        let approvalTask = Task {
            await manager.requestApproval(
                toolName: "exec",
                summary: "Test destructive",
                detail: "rm -rf tmp",
                risk: .destructive)
        }
        try? await Task.sleep(nanoseconds: 25_000_000)
        let pending = manager.pending
        XCTAssertNotNil(pending)
        if let id = pending?.id {
            manager.resolve(id: id, approved: true)
        }
        let approved = await approvalTask.value
        XCTAssertTrue(approved)
        XCTAssertNil(manager.pending)
    }

    // MARK: - 4. Scheduled Tasks & Cadence Advancement

    func testScheduleStoreDueTasksAndCadenceRollover() {
        let temp = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("eval-schedules-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: temp) }

        let store = ScheduleStore(storageURL: temp)
        let past = Date().addingTimeInterval(-120)
        let daily = store.add(title: "Daily Brief", prompt: "Summarize news", cadence: .daily, firstRunAt: past)
        let once = store.add(title: "One-off", prompt: "Check price", cadence: .once, firstRunAt: past)

        XCTAssertEqual(store.dueTasks().count, 2)

        let now = Date()
        store.markCompleted(daily.id, summary: "Done", at: now)
        store.markCompleted(once.id, summary: "Checked", at: now)

        // Daily task rolls forward 24h and stays enabled; one-off disables itself.
        let updatedDaily = store.tasks.first { $0.id == daily.id }
        let updatedOnce = store.tasks.first { $0.id == once.id }
        XCTAssertEqual(updatedDaily?.isEnabled, true)
        XCTAssertTrue((updatedDaily?.nextRunAt ?? past) > now)
        XCTAssertEqual(updatedOnce?.isEnabled, false)
        XCTAssertTrue(store.dueTasks(at: now).isEmpty)
    }

    // MARK: - 5. Session Telemetry Estimation & Provider Presets

    func testSessionTelemetryAndAntigravityPreset() {
        var telemetry = SessionTelemetry()
        telemetry.estimatedInputTokens = SessionTelemetry.estimateTokens(for: String(repeating: "a", count: 400))
        telemetry.estimatedOutputTokens = SessionTelemetry.estimateTokens(for: String(repeating: "b", count: 800))
        XCTAssertEqual(telemetry.totalTokens, 300)

        let antigravity = ProviderPresets.all.first { $0.id == "antigravity" }
        XCTAssertNotNil(antigravity)
        XCTAssertTrue(antigravity?.models.contains("gemini-2.5-pro") ?? false)
    }
}
