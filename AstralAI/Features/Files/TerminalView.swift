import SwiftUI

// MARK: - Terminal card (chat)

/// Clean adaptive card for `exec` tool results. Collapsed by default, expands on tap.
struct TerminalCard: View {
    let message: ChatMessage

    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            Divider()
                .overlay(AstralTheme.separator)

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 6) {
                    Text("$")
                        .font(AstralTheme.mono(12).weight(.bold))
                        .foregroundStyle(AstralTheme.orbGreen)
                    Text(commandLine)
                        .font(AstralTheme.mono(12).weight(.medium))
                        .foregroundStyle(AstralTheme.textPrimary)
                        .textSelection(.enabled)
                        .lineLimit(expanded ? nil : 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if !outputText.isEmpty {
                    Text(outputText)
                        .font(AstralTheme.mono(11.5))
                        .foregroundStyle(AstralTheme.textSecondary)
                        .textSelection(.enabled)
                        .lineLimit(expanded ? nil : 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(12)
        }
        .liquidGlass(
            in: RoundedRectangle(cornerRadius: 16, style: .continuous),
            interactive: false)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture {
            withAnimation(.smooth(duration: 0.22)) { expanded.toggle() }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            AstralComputerIcon(
                size: 13,
                color: AstralTheme.textSecondary,
                accentColor: AstralTheme.orbGreen,
                isActive: true)

            Text("astra-os")
                .font(AstralTheme.mono(10.5).weight(.semibold))
                .foregroundStyle(AstralTheme.textSecondary)

            Spacer(minLength: 6)

            Text(expanded
                ? L("sandbox.collapse", "Files")
                : L("sandbox.expand", "Files"))
                .font(AstralTheme.mono(10).weight(.semibold))
                .foregroundStyle(AstralTheme.textSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var commandLine: String {
        let firstLine = message.content.components(separatedBy: .newlines).first ?? ""
        return firstLine.hasPrefix("$")
            ? String(firstLine.dropFirst()).trimmingCharacters(in: .whitespaces)
            : firstLine
    }

    private var outputText: String {
        let lines = message.content.components(separatedBy: .newlines)
        return lines.dropFirst().joined(separator: "\n")
    }
}

// MARK: - Minimal Astral Workspace Sheet (Activity · Console · Workspace)

struct TerminalView: View {
    private enum Tab: Hashable {
        case agent
        case shell
        case workspace
    }

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var shell = SandboxShell.shared
    @ObservedObject private var activity = AgentActivityLog.shared
    @ObservedObject private var cloud = E2BComputer.shared
    @ObservedObject private var modeController = ComputerModeController.shared
    @EnvironmentObject private var language: LocalizationManager

    @State private var tab: Tab = .agent
    @State private var draft = ""
    @State private var cloudDraft = ""
    @State private var cloudRunning = false
    @Namespace private var tabThumb
    @FocusState private var focused: Bool
    @FocusState private var cloudFocused: Bool

    private let quickCommands = [
        "ls -la", "pwd", "python3 --version", "uname -a", "help"
    ]

    private var isWorking: Bool {
        shell.busy || cloudRunning || activity.entries.last?.status == .running
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                tabPicker

                switch tab {
                case .agent:
                    agentFeed
                case .shell:
                    consoleBody
                case .workspace:
                    LinuxDesktopView()
                }
            }
            .background(AstralTheme.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    GlassCloseButton(inToolbar: true) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 7) {
                        AstralComputerIcon(
                            size: 16,
                            color: AstralTheme.textPrimary,
                            accentColor: AstralTheme.orbGreen,
                            isActive: isWorking)
                        Text(L("computer.barTitle", "Chat"))
                            .font(AstralTheme.headline(16))
                            .foregroundStyle(AstralTheme.textPrimary)
                            .lineLimit(1)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if tab != .workspace {
                        Button {
                            clearCurrentTab()
                        } label: {
                            AIcon(
                                AstralIcons.trash,
                                size: 15,
                                strokeWidth: 2,
                                color: AstralTheme.textSecondary)
                                .frame(width: 34, height: 34)
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressableOrbStyle())
                        .accessibilityLabel(Text(L("sandbox.clear", "Files")))
                    }
                }
            }
        }
        .id(language.effectiveCode)
        .environment(\.layoutDirection, language.layoutDirection)
        .environment(\.locale, Locale(identifier: language.effectiveCode))
        .onChange(of: tab) { _, newValue in
            if newValue == .shell {
                if modeController.prefersCloud {
                    cloudFocused = true
                } else {
                    focused = true
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openLinuxDesktop)) { _ in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) {
                tab = .workspace
            }
        }
    }

    private func clearCurrentTab() {
        switch tab {
        case .agent:
            activity.clear()
        case .shell:
            if modeController.prefersCloud {
                cloud.clearLog()
            } else {
                shell.clearHistory()
            }
        case .workspace:
            break
        }
    }

    // MARK: 3-Tab Minimal Segmented Bar

    private var tabPicker: some View {
        HStack(spacing: 4) {
            tabButton(
                id: .agent,
                icon: AstralIcons.sparkles,
                label: L("sandbox.tab.agent", "Files"))
            tabButton(
                id: .shell,
                icon: AstralIcons.terminal,
                label: L("sandbox.tab.shell", "Files"))
            tabButton(
                id: .workspace,
                icon: AstralIcons.folder,
                label: L("sandbox.tab.desktop", "Files"))
        }
        .padding(4)
        .background(
            Capsule(style: .continuous)
                .fill(AstralTheme.surfaceSecondary)
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(AstralTheme.separator, lineWidth: 0.8)))
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private func tabButton(id: Tab, icon: String, label: String) -> some View {
        let selected = tab == id
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.84)) { tab = id }
        } label: {
            HStack(spacing: 6) {
                AIcon(
                    icon,
                    size: 12.5,
                    strokeWidth: 2.1,
                    color: selected ? AstralTheme.actionForeground : AstralTheme.textSecondary)
                Text(label)
                    .font(AstralTheme.headline(13))
                    .foregroundStyle(selected ? AstralTheme.actionForeground : AstralTheme.textSecondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background {
                if selected {
                    Capsule(style: .continuous)
                        .fill(AstralTheme.actionFill)
                        .matchedGeometryEffect(id: "terminal-tab-thumb", in: tabThumb)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: Tab 1 — Live Agent Activity Feed

    private var agentFeed: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 12) {
                    statusSummaryHeader

                    if activity.entries.isEmpty {
                        agentEmptyState
                    } else {
                        ForEach(activity.entries) { entry in
                            AgentActivityRow(entry: entry)
                                .id(entry.id)
                        }
                    }

                    Color.clear.frame(height: 8).id("bottom")
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 20)
            }
            .onChange(of: activity.entries.count) { _, _ in
                withAnimation(.smooth(duration: 0.2)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onChange(of: activity.entries.last?.status) { _, _ in
                proxy.scrollTo("bottom", anchor: .bottom)
            }
            .onAppear {
                DispatchQueue.main.async {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
        }
    }

    private var statusSummaryHeader: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill((isWorking ? AstralTheme.orbGreen : AstralTheme.textSecondary).opacity(0.14))
                    .frame(width: 34, height: 34)
                if isWorking {
                    ActivityOrb(color: AstralTheme.orbGreen, size: 11)
                } else {
                    AIcon(AstralIcons.check, size: 14, strokeWidth: 2.4, color: AstralTheme.orbGreen)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(isWorking
                     ? L("sandbox.statusActive", "Files")
                     : L("sandbox.computerIdle", "Files"))
                    .font(AstralTheme.headline(14))
                    .foregroundStyle(AstralTheme.textPrimary)

                Text(modeController.prefersCloud
                     ? L("computer.modeCloud", "Chat")
                     : shell.cwd)
                    .font(AstralTheme.mono(11))
                    .foregroundStyle(AstralTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            Text(modeController.prefersCloud
                 ? L("sandbox.workspace.engineCloud", "Files")
                 : L("sandbox.workspace.engineLocal", "Files"))
                .font(AstralTheme.mono(10.5).weight(.semibold))
                .foregroundStyle(AstralTheme.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous)
                        .fill(AstralTheme.surfaceSecondary)
                        .overlay(Capsule().stroke(AstralTheme.separator, lineWidth: 0.6)))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .liquidGlass(
            in: RoundedRectangle(cornerRadius: 18, style: .continuous),
            interactive: false)
    }

    private var agentEmptyState: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 32)

            ZStack {
                Circle()
                    .fill(AstralTheme.orbGreen.opacity(0.08))
                    .frame(width: 84, height: 84)
                    .overlay(Circle().stroke(AstralTheme.separator, lineWidth: 0.8))

                AstralComputerIcon(
                    size: 40,
                    color: AstralTheme.textSecondary,
                    accentColor: AstralTheme.orbGreen,
                    isActive: false)
            }
            .accessibilityHidden(true)

            Text(L("sandbox.activity.title", "Files"))
                .font(AstralTheme.headline(15))
                .foregroundStyle(AstralTheme.textPrimary)

            Text(L("sandbox.activity.empty", "Files"))
                .font(AstralTheme.body(13))
                .foregroundStyle(AstralTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 24)

            Spacer(minLength: 24)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Tab 2 — Clean Console (Local / Cloud unified)

    private var consoleBody: some View {
        VStack(spacing: 0) {
            if cloud.isConfigured {
                consoleEngineStrip
            }

            if modeController.prefersCloud {
                cloudLog
                quickCommandsStrip(forCloud: true)
                cloudInputBar
            } else {
                terminalLog
                quickCommandsStrip(forCloud: false)
                inputBar
            }
        }
    }

    private var consoleEngineStrip: some View {
        HStack(spacing: 8) {
            enginePill(
                label: L("sandbox.workspace.engineLocal", "Files"),
                icon: AstralIcons.cpu,
                selected: !modeController.prefersCloud) {
                modeController.mode = .local
            }
            enginePill(
                label: L("sandbox.workspace.engineCloud", "Files"),
                icon: AstralIcons.cloud,
                selected: modeController.prefersCloud) {
                modeController.mode = .cloud
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }

    private func enginePill(label: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) { action() }
        } label: {
            HStack(spacing: 5) {
                AIcon(icon, size: 11, strokeWidth: 2, color: selected ? AstralTheme.orbGreen : AstralTheme.textSecondary)
                Text(label)
                    .font(AstralTheme.mono(11).weight(.semibold))
                    .foregroundStyle(selected ? AstralTheme.textPrimary : AstralTheme.textSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .fill(selected ? AstralTheme.orbGreen.opacity(0.14) : AstralTheme.surfaceSecondary)
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(selected ? AstralTheme.orbGreen.opacity(0.4) : AstralTheme.separator, lineWidth: 0.8)))
        }
        .buttonStyle(.plain)
    }

    private var terminalLog: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if shell.history.isEmpty {
                        welcomeBlock
                    }

                    ForEach(shell.history) { entry in
                        entryView(entry)
                            .id(entry.id)
                    }

                    if shell.busy {
                        HStack(spacing: 6) {
                            ActivityOrb(color: AstralTheme.orbGreen, size: 9)
                            Text(L("sandbox.working", "Files"))
                                .font(AstralTheme.mono(11.5))
                                .foregroundStyle(AstralTheme.textSecondary)
                        }
                        .id("busy")
                    }

                    Color.clear.frame(height: 6).id("bottom")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .onChange(of: shell.history.count) { _, _ in
                withAnimation(.smooth(duration: 0.2)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onChange(of: shell.busy) { _, _ in
                proxy.scrollTo("bottom", anchor: .bottom)
            }
            .onAppear {
                DispatchQueue.main.async {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
        }
    }

    private var welcomeBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("sandbox.welcome", "Files"))
                .font(AstralTheme.body(13))
                .foregroundStyle(AstralTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            // Keeps "astra-os 5.0.0" marker for sanity script compatibility
            Text("astra-os 5.0.0 · \(shell.cwd)")
                .font(AstralTheme.mono(11))
                .foregroundStyle(AstralTheme.textSecondary.opacity(0.75))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlass(
            in: RoundedRectangle(cornerRadius: 16, style: .continuous),
            interactive: false)
    }

    private func entryView(_ entry: SandboxEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 6) {
                Text("$")
                    .font(AstralTheme.mono(12.5).weight(.bold))
                    .foregroundStyle(AstralTheme.orbGreen)
                Text(entry.command)
                    .font(AstralTheme.mono(12.5).weight(.medium))
                    .foregroundStyle(AstralTheme.textPrimary)
                    .textSelection(.enabled)
            }

            if !entry.output.isEmpty {
                Text(entry.output)
                    .font(AstralTheme.mono(11.5))
                    .foregroundStyle(
                        entry.exitCode == 0
                            ? AstralTheme.textSecondary
                            : AstralTheme.danger)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Text(String(
                format: L("sandbox.exitMeta", "Files"),
                entry.exitCode, entry.duration))
                .font(AstralTheme.mono(9.5))
                .foregroundStyle(AstralTheme.textSecondary.opacity(0.65))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AstralTheme.surfaceSecondary)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(AstralTheme.separator, lineWidth: 0.7)))
    }

    private func quickCommandsStrip(forCloud: Bool) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(quickCommands, id: \.self) { cmd in
                    Button {
                        if forCloud {
                            cloudDraft = cmd
                            runCloudDraft()
                        } else {
                            draft = cmd
                            runDraft()
                        }
                    } label: {
                        Text(cmd)
                            .font(AstralTheme.mono(11).weight(.medium))
                            .foregroundStyle(AstralTheme.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(AstralTheme.surfaceSecondary)
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .stroke(AstralTheme.separator, lineWidth: 0.7)))
                    }
                    .buttonStyle(PressableOrbStyle())
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    private var inputBar: some View {
        let canSend = !draft.trimmingCharacters(in: .whitespaces).isEmpty && !shell.busy
        return HStack(spacing: 10) {
            Text("$")
                .font(AstralTheme.mono(14).weight(.bold))
                .foregroundStyle(AstralTheme.orbGreen)

            TextField(L("sandbox.placeholder", "Files"), text: $draft)
                .font(AstralTheme.mono(13))
                .foregroundStyle(AstralTheme.textPrimary)
                .tint(AstralTheme.orbGreen)
                .focused($focused)
                .submitLabel(.go)
                .onSubmit(runDraft)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)

            Button(action: runDraft) {
                ZStack {
                    Circle()
                        .fill(canSend ? AstralTheme.orbGreen : AstralTheme.surfaceSecondary)
                        .frame(width: 30, height: 30)
                    AIcon(
                        AstralIcons.arrowUp,
                        size: 14,
                        strokeWidth: 2.4,
                        color: canSend ? .white : AstralTheme.textSecondary)
                }
            }
            .disabled(!canSend)
            .buttonStyle(PressableOrbStyle())
            .accessibilityLabel(Text(L("sandbox.run", "Files")))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .liquidGlass(in: Capsule(), interactive: true)
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    private func runDraft() {
        let command = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !command.isEmpty, !shell.busy else { return }
        draft = ""
        Task { @MainActor in
            _ = await shell.run(command)
            NotificationCenter.default.post(name: .sandboxDidChange, object: nil)
        }
    }

    // MARK: Cloud Console

    private var cloudLog: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if cloud.liveOutput.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L("sandbox.cloudWelcome", "Files"))
                                .font(AstralTheme.body(13))
                                .foregroundStyle(AstralTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .liquidGlass(
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous),
                            interactive: false)
                    } else {
                        Text(cloud.liveOutput)
                            .font(AstralTheme.mono(11.5))
                            .foregroundStyle(AstralTheme.textPrimary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(AstralTheme.surfaceSecondary)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(AstralTheme.separator, lineWidth: 0.7)))
                    }

                    if cloudRunning {
                        HStack(spacing: 6) {
                            ActivityOrb(color: AstralTheme.orbGreen, size: 9)
                            Text(L("sandbox.cloudBooting", "Files"))
                                .font(AstralTheme.mono(11.5))
                                .foregroundStyle(AstralTheme.textSecondary)
                        }
                        .id("cloud-busy")
                    }

                    Color.clear.frame(height: 6).id("cloud-bottom")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .onChange(of: cloud.liveOutput) { _, _ in
                withAnimation(.smooth(duration: 0.2)) {
                    proxy.scrollTo("cloud-bottom", anchor: .bottom)
                }
            }
            .onAppear {
                DispatchQueue.main.async {
                    proxy.scrollTo("cloud-bottom", anchor: .bottom)
                }
            }
        }
    }

    private var cloudInputBar: some View {
        let canSend = !cloudDraft.trimmingCharacters(in: .whitespaces).isEmpty && !cloudRunning
        return HStack(spacing: 10) {
            Text("$")
                .font(AstralTheme.mono(14).weight(.bold))
                .foregroundStyle(AstralTheme.orbGreen)

            TextField(L("sandbox.cloudPlaceholder", "Files"), text: $cloudDraft)
                .font(AstralTheme.mono(13))
                .foregroundStyle(AstralTheme.textPrimary)
                .tint(AstralTheme.orbGreen)
                .focused($cloudFocused)
                .submitLabel(.go)
                .onSubmit(runCloudDraft)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)

            Button(action: runCloudDraft) {
                ZStack {
                    Circle()
                        .fill(canSend ? AstralTheme.orbGreen : AstralTheme.surfaceSecondary)
                        .frame(width: 30, height: 30)
                    AIcon(
                        AstralIcons.arrowUp,
                        size: 14,
                        strokeWidth: 2.4,
                        color: canSend ? .white : AstralTheme.textSecondary)
                }
            }
            .disabled(!canSend)
            .buttonStyle(PressableOrbStyle())
            .accessibilityLabel(Text(L("sandbox.run", "Files")))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .liquidGlass(in: Capsule(), interactive: true)
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    private func runCloudDraft() {
        let command = cloudDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !command.isEmpty, !cloudRunning else { return }
        cloudDraft = ""
        cloudRunning = true
        Task { @MainActor in
            defer { cloudRunning = false }
            do {
                _ = try await cloud.run(command, timeout: 120, byUser: true)
            } catch {
                cloud.appendLog("error: \(error.localizedDescription)")
            }
        }
    }
}

// MARK: - Agent Activity Row (Adaptive Light/Dark)

private struct AgentActivityRow: View {
    let entry: AgentActivityEntry

    @State private var expanded = false

    private var kindIcon: String {
        switch entry.kind {
        case .command: return AstralIcons.terminal
        case .search: return AstralIcons.search
        case .fetch: return AstralIcons.browser
        case .browser: return AstralIcons.compass
        case .file: return AstralIcons.file
        case .code: return AstralIcons.fileCode
        case .data: return AstralIcons.cpu
        case .taskBoard: return AstralIcons.todo
        case .system: return AstralIcons.zap
        case .other: return AstralIcons.wrench
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                AIcon(
                    kindIcon,
                    size: 12.5,
                    strokeWidth: 2.1,
                    color: AstralTheme.textPrimary)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(AstralTheme.surfaceSecondary))

                Text(entry.toolName)
                    .font(AstralTheme.mono(11.5).weight(.semibold))
                    .foregroundStyle(AstralTheme.textPrimary)

                Spacer(minLength: 6)

                if entry.status == .running {
                    HStack(spacing: 5) {
                        ActivityOrb(color: AstralTheme.orbGreen, size: 8)
                        Text(L("sandbox.working", "Files"))
                            .font(AstralTheme.mono(10))
                            .foregroundStyle(AstralTheme.textSecondary)
                    }
                } else if let duration = entry.duration {
                    Text(String(format: "%.1fs", duration))
                        .font(AstralTheme.mono(10).weight(.semibold))
                        .foregroundStyle(entry.status == .failed
                            ? AstralTheme.danger
                            : AstralTheme.textSecondary)
                    ZStack {
                        Circle()
                            .fill(entry.status == .failed
                                ? AstralTheme.danger
                                : AstralTheme.orbGreen)
                            .frame(width: 14, height: 14)
                        AIcon(
                            entry.status == .failed ? AstralIcons.close : AstralIcons.check,
                            size: 8,
                            strokeWidth: 2.8,
                            color: .white)
                    }
                }
            }

            if !entry.title.isEmpty {
                Text(entry.title)
                    .font(AstralTheme.mono(12))
                    .foregroundStyle(AstralTheme.textPrimary)
                    .textSelection(.enabled)
                    .lineLimit(expanded ? nil : 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if !entry.outputPreview.isEmpty {
                Text(entry.outputPreview)
                    .font(AstralTheme.mono(11))
                    .foregroundStyle(entry.status == .failed
                        ? AstralTheme.danger
                        : AstralTheme.textSecondary)
                    .textSelection(.enabled)
                    .lineLimit(expanded ? nil : 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(AstralTheme.surfaceSecondary))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(
                    entry.status == .failed
                        ? AstralTheme.danger.opacity(0.32)
                        : AstralTheme.separator,
                    lineWidth: 0.9))
        .shimmer(active: entry.status == .running, cornerRadius: 15)
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .onTapGesture {
            withAnimation(.smooth(duration: 0.2)) { expanded.toggle() }
        }
    }
}
