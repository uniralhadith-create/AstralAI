import SwiftUI
import UIKit

// MARK: - Workspace Controller (minimal API-compatible state)

enum LinuxDesktopApp: String, CaseIterable, Identifiable {
    case terminal = "Terminal"
    case fileManager = "Files"
    case codeStudio = "Code IDE"
    case browser = "Browser"
    case systemMonitor = "System & ISO"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .terminal: return L("sandbox.tab.shell", "Files")
        case .fileManager: return L("sandbox.workspace.filesTitle", "Files")
        case .codeStudio: return L("sandbox.workspace.quickRunTitle", "Files")
        case .browser: return "Web"
        case .systemMonitor: return L("sandbox.workspace.runtimeTitle", "Files")
        }
    }

    var shortLabel: String { title }

    var iconName: String {
        switch self {
        case .terminal: return AstralIcons.terminal
        case .fileManager: return AstralIcons.folder
        case .codeStudio: return AstralIcons.fileCode
        case .browser: return AstralIcons.compass
        case .systemMonitor: return AstralIcons.cpu
        }
    }
}

@MainActor
final class LinuxDesktopController: ObservableObject {

    static let shared = LinuxDesktopController()

    @Published var activeApp: LinuxDesktopApp? = .systemMonitor
    @Published var openApps: Set<LinuxDesktopApp> = [.terminal, .fileManager, .systemMonitor]
    @Published var showAppLauncher: Bool = false

    // Workspace file state
    @Published var currentDirectoryPath: String = "/home/astral"
    @Published var previewFileTitle: String?
    @Published var previewFileContent: String?

    // Quick Runner state
    @Published var editorFileName: String = "script.py"
    @Published var editorCode: String = """
    import os, platform

    print("Astral Workspace ready")
    print("CWD:", os.getcwd())
    """
    @Published var editorOutput: String = ""
    @Published var editorRunning: Bool = false

    // Browser link state (kept for xdg-open / open compatibility)
    @Published var browserURLString: String = ""

    private init() {}

    func launch(_ app: LinuxDesktopApp) {
        openApps.insert(app)
        activeApp = app
        showAppLauncher = false
    }

    func close(_ app: LinuxDesktopApp) {
        openApps.remove(app)
        if activeApp == app {
            activeApp = openApps.first
        }
    }

    func openFileInEditor(name: String, content: String) {
        editorFileName = name
        editorCode = content
        launch(.codeStudio)
    }

    func openURLInBrowser(_ url: String) {
        browserURLString = url
        launch(.browser)
    }
}

// MARK: - Minimal Workspace Hub (Replaces Legacy Fake Desktop UI)

struct LinuxDesktopView: View {
    @ObservedObject private var desktop = LinuxDesktopController.shared
    @ObservedObject private var shell = SandboxShell.shared
    @ObservedObject private var workspace = WorkspaceStore.shared
    @ObservedObject private var modeController = ComputerModeController.shared
    @ObservedObject private var cloud = E2BComputer.shared
    @ObservedObject private var isoManager = AlphaFullISOManager.shared
    @ObservedObject private var language = LocalizationManager.shared

    @State private var runnerExpanded = false
    @State private var copiedToast = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                environmentCard
                quickRunnerCard
                recentFilesCard
                systemPackRow
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(AstralTheme.background)
        .onAppear {
            workspace.refresh()
            isoManager.refreshISOState()
            if desktop.activeApp == .codeStudio {
                runnerExpanded = true
            }
        }
        .onChange(of: desktop.activeApp) { _, newValue in
            if newValue == .codeStudio {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    runnerExpanded = true
                }
            }
        }
    }

    // MARK: 1. Environment Summary Card

    private var environmentCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(AstralTheme.orbGreen.opacity(0.14))
                        .frame(width: 36, height: 36)
                    AIcon(
                        modeController.prefersCloud ? AstralIcons.cloud : AstralIcons.cpu,
                        size: 17,
                        strokeWidth: 2,
                        color: AstralTheme.orbGreen)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(L("sandbox.workspace.runtimeTitle", "Files"))
                        .font(AstralTheme.headline(15))
                        .foregroundStyle(AstralTheme.textPrimary)
                    Text(shell.cwd)
                        .font(AstralTheme.mono(11.5))
                        .foregroundStyle(AstralTheme.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                HStack(spacing: 5) {
                    Circle()
                        .fill(AstralTheme.orbGreen)
                        .frame(width: 7, height: 7)
                    Text(shell.busy
                         ? L("sandbox.statusActive", "Files")
                         : L("sandbox.statusReady", "Files"))
                        .font(AstralTheme.mono(10.5).weight(.semibold))
                        .foregroundStyle(AstralTheme.orbGreen)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous)
                        .fill(AstralTheme.orbGreen.opacity(0.12)))
            }

            if cloud.isConfigured {
                engineModePicker
            }

            // Clean capability chips — no fake OS chrome
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    capabilityChip(icon: AstralIcons.fileCode, label: "Python 3.12")
                    capabilityChip(icon: AstralIcons.terminal, label: "Shell")
                    capabilityChip(icon: AstralIcons.cpu, label: "Node.js")
                    capabilityChip(icon: AstralIcons.folder, label: String(format: L("files.count", "Files"), workspace.files.count))
                }
            }
        }
        .padding(16)
        .liquidGlass(
            in: RoundedRectangle(cornerRadius: 20, style: .continuous),
            interactive: false)
    }

    private var engineModePicker: some View {
        HStack(spacing: 6) {
            modeOptionButton(
                title: L("sandbox.workspace.engineLocal", "Files"),
                icon: AstralIcons.cpu,
                selected: !modeController.prefersCloud) {
                modeController.mode = .local
            }
            modeOptionButton(
                title: L("sandbox.workspace.engineCloud", "Files"),
                icon: AstralIcons.cloud,
                selected: modeController.prefersCloud) {
                modeController.mode = .cloud
            }
        }
        .padding(3)
        .background(
            Capsule(style: .continuous)
                .fill(AstralTheme.surfaceSecondary)
                .overlay(Capsule().stroke(AstralTheme.separator, lineWidth: 0.7)))
    }

    private func modeOptionButton(
        title: String,
        icon: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                action()
            }
        } label: {
            HStack(spacing: 6) {
                AIcon(
                    icon,
                    size: 12,
                    strokeWidth: 2,
                    color: selected ? AstralTheme.actionForeground : AstralTheme.textSecondary)
                Text(title)
                    .font(AstralTheme.headline(12.5))
                    .foregroundStyle(selected ? AstralTheme.actionForeground : AstralTheme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background {
                if selected {
                    Capsule(style: .continuous)
                        .fill(AstralTheme.actionFill)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func capabilityChip(icon: String, label: String) -> some View {
        HStack(spacing: 5) {
            AIcon(icon, size: 11.5, strokeWidth: 2, color: AstralTheme.textSecondary)
            Text(label)
                .font(AstralTheme.mono(11))
                .foregroundStyle(AstralTheme.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(AstralTheme.surfaceSecondary)
                .overlay(Capsule().stroke(AstralTheme.separator, lineWidth: 0.6)))
    }

    // MARK: 2. Quick Script Runner Card

    private var quickRunnerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    runnerExpanded.toggle()
                }
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(AstralTheme.accent.opacity(0.14))
                            .frame(width: 32, height: 32)
                        AIcon(AstralIcons.fileCode, size: 15, strokeWidth: 2, color: AstralTheme.accent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("sandbox.workspace.quickRunTitle", "Files"))
                            .font(AstralTheme.headline(14.5))
                            .foregroundStyle(AstralTheme.textPrimary)
                        Text(runnerExpanded ? desktop.editorFileName : L("sandbox.workspace.quickRunHint", "Files"))
                            .font(AstralTheme.caption(12))
                            .foregroundStyle(AstralTheme.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 6)

                    AIcon(
                        AstralIcons.chevronForward,
                        size: 14,
                        strokeWidth: 2.2,
                        color: AstralTheme.textSecondary)
                        .scaleEffect(x: language.layoutDirection == .rightToLeft ? -1 : 1, y: 1)
                        .rotationEffect(.degrees(runnerExpanded ? 90 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if runnerExpanded {
                Divider().overlay(AstralTheme.separator)

                HStack(spacing: 8) {
                    TextField("script.py", text: $desktop.editorFileName)
                        .font(AstralTheme.mono(12.5))
                        .foregroundStyle(AstralTheme.textPrimary)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(AstralTheme.surfaceSecondary)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(AstralTheme.separator, lineWidth: 0.7)))

                    Button {
                        saveScript()
                    } label: {
                        Text(L("sandbox.workspace.save", "Files"))
                            .font(AstralTheme.headline(12))
                            .foregroundStyle(AstralTheme.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(AstralTheme.surfaceSecondary)
                                    .overlay(Capsule().stroke(AstralTheme.separator, lineWidth: 0.7)))
                    }
                    .buttonStyle(PressableOrbStyle())

                    Button {
                        runScript()
                    } label: {
                        HStack(spacing: 5) {
                            if desktop.editorRunning {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(.white)
                            } else {
                                AIcon(AstralIcons.play, size: 11, strokeWidth: 2.3, color: .white)
                            }
                            Text(L("sandbox.run", "Files"))
                                .font(AstralTheme.headline(12))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .background(
                            Capsule(style: .continuous)
                                .fill(AstralTheme.orbGreen))
                    }
                    .disabled(desktop.editorRunning || desktop.editorCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .buttonStyle(PressableOrbStyle())
                }

                TextEditor(text: $desktop.editorCode)
                    .font(AstralTheme.mono(12.5))
                    .foregroundStyle(AstralTheme.textPrimary)
                    .scrollContentBackground(.hidden)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .frame(minHeight: 120, maxHeight: 180)
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(AstralTheme.surfaceSecondary)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(AstralTheme.separator, lineWidth: 0.7)))

                if !desktop.editorOutput.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Output")
                                .font(AstralTheme.mono(10.5).weight(.semibold))
                                .foregroundStyle(AstralTheme.textSecondary)
                            Spacer()
                            Button {
                                desktop.editorOutput = ""
                            } label: {
                                Text(L("sandbox.workspace.clearOutput", "Files"))
                                    .font(AstralTheme.caption(11))
                                    .foregroundStyle(AstralTheme.textSecondary)
                            }
                            .buttonStyle(.plain)
                        }

                        Text(desktop.editorOutput)
                            .font(AstralTheme.mono(11.5))
                            .foregroundStyle(AstralTheme.textPrimary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(AstralTheme.surfaceSecondary))
                }
            }
        }
        .padding(16)
        .liquidGlass(
            in: RoundedRectangle(cornerRadius: 20, style: .continuous),
            interactive: false)
    }

    // MARK: 3. Recent Workspace Files Card

    private var recentFilesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L("sandbox.workspace.filesTitle", "Files"))
                    .font(AstralTheme.headline(14.5))
                    .foregroundStyle(AstralTheme.textPrimary)

                Spacer()

                if copiedToast {
                    Text(L("sandbox.workspace.copied", "Files"))
                        .font(AstralTheme.caption(11.5).weight(.medium))
                        .foregroundStyle(AstralTheme.orbGreen)
                        .transition(.opacity)
                }

                Button {
                    workspace.refresh()
                } label: {
                    AIcon(AstralIcons.refresh, size: 14, strokeWidth: 2, color: AstralTheme.textSecondary)
                        .frame(width: 30, height: 30)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableOrbStyle())
            }

            if workspace.files.isEmpty {
                HStack(spacing: 10) {
                    AIcon(AstralIcons.folder, size: 18, strokeWidth: 1.8, color: AstralTheme.textSecondary)
                    Text(L("sandbox.workspace.filesEmpty", "Files"))
                        .font(AstralTheme.body(13))
                        .foregroundStyle(AstralTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 6)
            } else {
                VStack(spacing: 0) {
                    let recent = Array(workspace.files.prefix(12))
                    ForEach(Array(recent.enumerated()), id: \.element.id) { idx, file in
                        fileRow(file)
                        if idx < recent.count - 1 {
                            Divider()
                                .overlay(AstralTheme.separator)
                                .padding(.leading, 38)
                        }
                    }
                }
            }
        }
        .padding(16)
        .liquidGlass(
            in: RoundedRectangle(cornerRadius: 20, style: .continuous),
            interactive: false)
    }

    private func fileRow(_ file: WorkspaceFile) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(AstralTheme.surfaceSecondary)
                    .frame(width: 28, height: 28)
                AIcon(iconForFile(file), size: 13.5, strokeWidth: 1.9, color: AstralTheme.textPrimary)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(file.name)
                    .font(AstralTheme.headline(13.5))
                    .foregroundStyle(AstralTheme.textPrimary)
                    .lineLimit(1)
                Text(ByteCountFormatter.string(fromByteCount: file.size, countStyle: .file))
                    .font(AstralTheme.mono(10.5))
                    .foregroundStyle(AstralTheme.textSecondary)
            }

            Spacer(minLength: 6)

            Button {
                UIPasteboard.general.string = file.relativePath
                withAnimation(.easeInOut(duration: 0.2)) { copiedToast = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                    withAnimation(.easeInOut(duration: 0.2)) { copiedToast = false }
                }
            } label: {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AstralTheme.textSecondary)
                    .frame(width: 30, height: 30)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableOrbStyle())

            if isEditableFile(file) {
                Button {
                    if let content = try? workspace.read(path: file.relativePath) {
                        desktop.openFileInEditor(name: file.relativePath, content: content)
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            runnerExpanded = true
                        }
                    }
                } label: {
                    Text(L("sandbox.workspace.openRunner", "Files"))
                        .font(AstralTheme.caption(11.5).weight(.semibold))
                        .foregroundStyle(AstralTheme.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(AstralTheme.accent.opacity(0.12)))
                }
                .buttonStyle(PressableOrbStyle())
            }
        }
        .padding(.vertical, 8)
    }

    // MARK: 4. Minimal System Pack Row

    private var systemPackRow: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill((isoManager.fullISOReady ? AstralTheme.orbGreen : AstralTheme.textSecondary).opacity(0.14))
                    .frame(width: 32, height: 32)
                AIcon(
                    isoManager.fullISOReady ? AstralIcons.check : AstralIcons.download,
                    size: 14,
                    strokeWidth: 2.2,
                    color: isoManager.fullISOReady ? AstralTheme.orbGreen : AstralTheme.textSecondary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(isoManager.fullISOReady
                     ? L("sandbox.workspace.rootfsReady", "Files")
                     : L("sandbox.workspace.rootfsSync", "Files"))
                    .font(AstralTheme.headline(13.5))
                    .foregroundStyle(AstralTheme.textPrimary)

                if isoManager.isDownloading {
                    ProgressView(value: isoManager.downloadProgress)
                        .tint(AstralTheme.orbGreen)
                } else {
                    Text(isoManager.statusText)
                        .font(AstralTheme.caption(11.5))
                        .foregroundStyle(AstralTheme.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            if isoManager.isDownloading {
                Button {
                    isoManager.cancelDownload()
                } label: {
                    AIcon(AstralIcons.close, size: 14, strokeWidth: 2.2, color: AstralTheme.textSecondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableOrbStyle())
            } else if !isoManager.fullISOReady {
                Button {
                    isoManager.downloadAndMountFullISO()
                } label: {
                    AIcon(AstralIcons.download, size: 14, strokeWidth: 2.2, color: AstralTheme.textPrimary)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(AstralTheme.surfaceSecondary))
                        .contentShape(Circle())
                }
                .buttonStyle(PressableOrbStyle())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .liquidGlass(
            in: RoundedRectangle(cornerRadius: 18, style: .continuous),
            interactive: false)
    }

    // MARK: Actions & Helpers

    private func saveScript() {
        let name = desktop.editorFileName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        _ = try? workspace.write(path: name, content: desktop.editorCode)
        workspace.refresh()
    }

    private func runScript() {
        let name = desktop.editorFileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "script.py"
            : desktop.editorFileName.trimmingCharacters(in: .whitespacesAndNewlines)
        desktop.editorRunning = true
        desktop.editorOutput = ""

        Task { @MainActor in
            defer { desktop.editorRunning = false }
            _ = try? workspace.write(path: name, content: desktop.editorCode)
            let ext = (name as NSString).pathExtension.lowercased()
            let cmd: String
            switch ext {
            case "js", "mjs":
                cmd = "node \(name)"
            case "sh":
                cmd = "sh \(name)"
            default:
                cmd = "python3 \(name)"
            }
            let result = await shell.run(cmd)
            let combined = [result.stdout, result.stderr]
                .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                .joined(separator: "\n")
            desktop.editorOutput = combined.isEmpty ? "(exit \(result.exitCode))" : combined
            workspace.refresh()
            NotificationCenter.default.post(name: .sandboxDidChange, object: nil)
        }
    }

    private func isEditableFile(_ file: WorkspaceFile) -> Bool {
        let ext = (file.name as NSString).pathExtension.lowercased()
        return ["py", "js", "ts", "sh", "txt", "md", "json", "yaml", "yml", "html", "css", "csv", "swift", "sql"].contains(ext)
    }

    private func iconForFile(_ file: WorkspaceFile) -> String {
        switch file.kind {
        case .code: return AstralIcons.fileCode
        case .image: return AstralIcons.image
        case .video: return AstralIcons.play
        case .archive: return AstralIcons.folder
        case .spreadsheet: return AstralIcons.table
        case .web: return AstralIcons.browser
        case .markdown, .text, .pdf, .other: return AstralIcons.file
        }
    }
}
