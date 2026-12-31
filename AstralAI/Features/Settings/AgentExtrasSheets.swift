import SwiftUI

// MARK: - Memory Manager Sheet (MEMORY.md)

struct MemoryManagerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var language: LocalizationManager
    @ObservedObject private var store = MemoryStore.shared

    @State private var newKey = ""
    @State private var newValue = ""
    @State private var newScope = "global"
    @State private var confirmClear = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    addMemoryCard
                    entriesCard
                }
                .padding(16)
            }
            .background(AstralTheme.background.ignoresSafeArea())
            .navigationTitle(L("memory.title", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    GlassCloseButton(inToolbar: true) { dismiss() }
                }
                if !store.entries.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(role: .destructive) {
                            confirmClear = true
                        } label: {
                            AIcon(AstralIcons.trash, size: 15, strokeWidth: 2, color: AstralTheme.danger)
                                .frame(width: 34, height: 34)
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressableOrbStyle())
                    }
                }
            }
            .confirmationDialog(
                L("memory.clearTitle", "Settings"),
                isPresented: $confirmClear,
                titleVisibility: .visible
            ) {
                Button(L("common.delete", "Shared"), role: .destructive) {
                    store.clearAll()
                }
                Button(L("common.cancel", "Shared"), role: .cancel) {}
            }
        }
        .id(language.effectiveCode)
        .environment(\.layoutDirection, language.layoutDirection)
        .environment(\.locale, Locale(identifier: language.effectiveCode))
    }

    private var addMemoryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("memory.addTitle", "Settings"))
                .font(AstralTheme.headline(14.5))
                .foregroundStyle(AstralTheme.textPrimary)

            TextField(L("memory.keyPlaceholder", "Settings"), text: $newKey)
                .font(AstralTheme.body(14))
                .padding(11)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AstralTheme.surfaceSecondary))

            TextField(L("memory.valuePlaceholder", "Settings"), text: $newValue)
                .font(AstralTheme.body(14))
                .padding(11)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AstralTheme.surfaceSecondary))

            Button {
                let k = newKey.trimmingCharacters(in: .whitespacesAndNewlines)
                let v = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !k.isEmpty, !v.isEmpty else { return }
                store.save(key: k, value: v, scope: newScope)
                newKey = ""
                newValue = ""
            } label: {
                Text(L("common.save", "Shared"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(GlassProminentButtonStyle())
            .disabled(newKey.trimmingCharacters(in: .whitespaces).isEmpty || newValue.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(16)
        .glassCard(cornerRadius: 20, depth: .panel)
    }

    private var entriesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("memory.savedTitle", "Settings"))
                .font(AstralTheme.headline(14.5))
                .foregroundStyle(AstralTheme.textPrimary)

            if store.entries.isEmpty {
                Text(L("memory.empty", "Settings"))
                    .font(AstralTheme.body(13))
                    .foregroundStyle(AstralTheme.textSecondary)
                    .padding(.vertical, 6)
            } else {
                ForEach(store.entries) { entry in
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(entry.key)
                                    .font(AstralTheme.headline(13.5))
                                    .foregroundStyle(AstralTheme.textPrimary)
                                if entry.scope != "global" {
                                    Text(entry.scope)
                                        .font(AstralTheme.mono(10))
                                        .foregroundStyle(AstralTheme.orbGreen)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(AstralTheme.orbGreen.opacity(0.12)))
                                }
                            }
                            Text(entry.value)
                                .font(AstralTheme.body(13))
                                .foregroundStyle(AstralTheme.textSecondary)
                        }
                        Spacer(minLength: 6)
                        Button {
                            store.delete(id: entry.id)
                        } label: {
                            AIcon(AstralIcons.trash, size: 13.5, strokeWidth: 2, color: AstralTheme.danger)
                                .frame(width: 30, height: 30)
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressableOrbStyle())
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 20, depth: .panel)
    }
}

// MARK: - Scheduled Tasks Sheet

struct ScheduleManagerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var language: LocalizationManager
    @ObservedObject private var store = ScheduleStore.shared

    @State private var title = ""
    @State private var prompt = ""
    @State private var cadence: ScheduleCadence = .daily

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    newScheduleCard
                    schedulesListCard
                }
                .padding(16)
            }
            .background(AstralTheme.background.ignoresSafeArea())
            .navigationTitle(L("schedule.title", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    GlassCloseButton(inToolbar: true) { dismiss() }
                }
            }
        }
        .id(language.effectiveCode)
        .environment(\.layoutDirection, language.layoutDirection)
        .environment(\.locale, Locale(identifier: language.effectiveCode))
    }

    private var newScheduleCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("schedule.addTitle", "Settings"))
                .font(AstralTheme.headline(14.5))
                .foregroundStyle(AstralTheme.textPrimary)

            TextField(L("schedule.titlePlaceholder", "Settings"), text: $title)
                .font(AstralTheme.body(14))
                .padding(11)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AstralTheme.surfaceSecondary))

            TextField(L("schedule.promptPlaceholder", "Settings"), text: $prompt, axis: .vertical)
                .font(AstralTheme.body(14))
                .lineLimit(2...4)
                .padding(11)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AstralTheme.surfaceSecondary))

            Picker(L("schedule.cadence", "Settings"), selection: $cadence) {
                ForEach(ScheduleCadence.allCases) { option in
                    Text(option.localizedLabel).tag(option)
                }
            }
            .pickerStyle(.segmented)

            Button {
                let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
                let p = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !t.isEmpty, !p.isEmpty else { return }
                store.add(title: t, prompt: p, cadence: cadence)
                title = ""
                prompt = ""
            } label: {
                Text(L("common.create", "Shared"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(GlassProminentButtonStyle())
            .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || prompt.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(16)
        .glassCard(cornerRadius: 20, depth: .panel)
    }

    private var schedulesListCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("schedule.listTitle", "Settings"))
                .font(AstralTheme.headline(14.5))
                .foregroundStyle(AstralTheme.textPrimary)

            if store.tasks.isEmpty {
                Text(L("schedule.empty", "Settings"))
                    .font(AstralTheme.body(13))
                    .foregroundStyle(AstralTheme.textSecondary)
                    .padding(.vertical, 6)
            } else {
                ForEach(store.tasks) { item in
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(item.title)
                                    .font(AstralTheme.headline(13.5))
                                    .foregroundStyle(AstralTheme.textPrimary)
                                Text(item.cadence.localizedLabel)
                                    .font(AstralTheme.mono(10))
                                    .foregroundStyle(AstralTheme.orbGreen)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(AstralTheme.orbGreen.opacity(0.12)))
                            }
                            Text(item.prompt)
                                .font(AstralTheme.body(12.5))
                                .foregroundStyle(AstralTheme.textSecondary)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 6)
                        Toggle("", isOn: Binding(
                            get: { item.isEnabled },
                            set: { _ in store.toggle(item.id) }))
                        .labelsHidden()
                        .tint(AstralTheme.orbGreen)

                        Button {
                            store.delete(item.id)
                        } label: {
                            AIcon(AstralIcons.trash, size: 13.5, strokeWidth: 2, color: AstralTheme.danger)
                                .frame(width: 30, height: 30)
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressableOrbStyle())
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 20, depth: .panel)
    }
}

// MARK: - Durable Cloud Runtime Sheet (eve Companion)

struct DurableCloudSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var language: LocalizationManager
    @ObservedObject private var runtime = DurableCloudRuntime.shared

    @State private var urlDraft = ""
    @State private var tokenDraft = ""
    @State private var savedBanner = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(AstralTheme.orbGreen.opacity(0.14))
                                    .frame(width: 34, height: 34)
                                AIcon(AstralIcons.cloud, size: 16, strokeWidth: 2.1, color: AstralTheme.orbGreen)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L("durable.title", "Settings"))
                                    .font(AstralTheme.headline(15))
                                    .foregroundStyle(AstralTheme.textPrimary)
                                Text(L("durable.subtitle", "Settings"))
                                    .font(AstralTheme.body(12))
                                    .foregroundStyle(AstralTheme.textSecondary)
                            }
                        }

                        TextField("https://your-eve-agent.vercel.app/api/run", text: $urlDraft)
                            .font(AstralTheme.mono(12.5))
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .padding(11)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(AstralTheme.surfaceSecondary))

                        SecureField(L("durable.tokenPlaceholder", "Settings"), text: $tokenDraft)
                            .font(AstralTheme.mono(12.5))
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .padding(11)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(AstralTheme.surfaceSecondary))

                        Button {
                            runtime.endpointURL = urlDraft
                            if !tokenDraft.isEmpty {
                                runtime.saveToken(tokenDraft)
                                tokenDraft = ""
                            }
                            withAnimation { savedBanner = true }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                withAnimation { savedBanner = false }
                            }
                        } label: {
                            Text(savedBanner ? L("common.done", "Shared") : L("common.save", "Shared"))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(GlassProminentButtonStyle())
                    }
                    .padding(16)
                    .glassCard(cornerRadius: 20, depth: .panel)
                }
                .padding(16)
            }
            .background(AstralTheme.background.ignoresSafeArea())
            .navigationTitle(L("durable.title", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    GlassCloseButton(inToolbar: true) { dismiss() }
                }
            }
            .onAppear {
                urlDraft = runtime.endpointURL
            }
        }
        .id(language.effectiveCode)
        .environment(\.layoutDirection, language.layoutDirection)
        .environment(\.locale, Locale(identifier: language.effectiveCode))
    }
}
