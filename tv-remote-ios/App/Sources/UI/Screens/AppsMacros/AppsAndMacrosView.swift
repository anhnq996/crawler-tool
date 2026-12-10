import SwiftData
import SwiftUI

public struct AppsAndMacrosView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(TVConnectionManager.self) private var connectionManager
    @Environment(TVStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\TVMacro.createdAt)])
    private var macros: [TVMacro]

    @Query(sort: [SortDescriptor(\TVDevice.sortOrder), SortDescriptor(\TVDevice.createdAt)])
    private var devices: [TVDevice]

    @State private var showMacroEditor = false
    @State private var feedbackMessage: String? = nil

    public init() {}

    private let appColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if let feedbackMessage {
                            CardSurface(padding: 12, cornerRadius: 14) {
                                HStack(spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(ThemeColors.statusConnected)
                                        .accessibilityHidden(true)
                                    Text(feedbackMessage)
                                        .font(AppTypography.caption)
                                    Spacer()
                                }
                            }
                        }

                        // Streaming Apps Section
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(L10n.tr("Streaming Apps", locale: locale))
                                    .font(AppTypography.sectionHeader)
                                Spacer()
                                if !storeManager.canLaunchApps() {
                                    Button(L10n.tr("Pro", locale: locale)) {
                                        router.showPaywall = true
                                    }
                                    .font(AppTypography.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(ThemeColors.brandPrimary.opacity(0.16), in: Capsule())
                                }
                            }

                            LazyVGrid(columns: appColumns, spacing: 12) {
                                ForEach(TVStreamingApp.allCases) { app in
                                    Button {
                                        launchApp(app)
                                    } label: {
                                        HStack(spacing: 10) {
                                            ZStack {
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .fill(ThemeColors.fromHex(app.brandColorHex).opacity(0.18))
                                                    .frame(width: 38, height: 38)
                                                Image(systemName: app.sfSymbol)
                                                    .foregroundStyle(ThemeColors.fromHex(app.brandColorHex))
                                                    .accessibilityHidden(true)
                                            }
                                            Text(app.displayName)
                                                .font(AppTypography.cardTitle)
                                                .foregroundStyle(ThemeColors.textPrimary)
                                            Spacer(minLength: 0)
                                            if !storeManager.canLaunchApps() {
                                                Image(systemName: "lock.fill")
                                                    .font(.caption2)
                                                    .foregroundStyle(ThemeColors.textSecondary)
                                                    .accessibilityHidden(true)
                                            }
                                        }
                                        .padding(12)
                                    }
                                    .buttonStyle(RemoteTactileButtonStyle(cornerRadius: 16, fillColor: ThemeColors.cardBackground))
                                }
                            }
                        }

                        // Macros Section
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(L10n.tr("One-Tap Macros", locale: locale))
                                    .font(AppTypography.sectionHeader)
                                Spacer()
                                Button {
                                    if storeManager.canCreateCustomMacro(currentCount: macros.count) {
                                        showMacroEditor = true
                                    } else {
                                        router.showPaywall = true
                                    }
                                } label: {
                                    Label(L10n.tr("New Macro", locale: locale), systemImage: "plus")
                                        .font(AppTypography.caption.weight(.semibold))
                                }
                            }

                            if macros.isEmpty {
                                CardSurface {
                                    VStack(spacing: 10) {
                                        Text(L10n.tr("No macros yet. Create routines like Movie Night (Wake TV + Launch Netflix) or Bedtime Off.", locale: locale))
                                            .font(AppTypography.caption)
                                            .foregroundStyle(ThemeColors.textSecondary)
                                            .multilineTextAlignment(.center)
                                        Button(L10n.tr("Load Starter Macros", locale: locale)) {
                                            DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                                        }
                                        .buttonStyle(.borderedProminent)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                            } else {
                                ForEach(Array(macros.enumerated()), id: \.element.id) { index, macro in
                                    let allowed = storeManager.canUseMacro(at: index, currentCount: macros.count)
                                    CardSurface(padding: 14, cornerRadius: 18) {
                                        HStack(spacing: 12) {
                                            ZStack {
                                                Circle()
                                                    .fill(ThemeColors.fromHex(macro.accentHex).opacity(0.16))
                                                    .frame(width: 42, height: 42)
                                                Image(systemName: macro.symbolName)
                                                    .foregroundStyle(ThemeColors.fromHex(macro.accentHex))
                                                    .accessibilityHidden(true)
                                            }

                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(macro.name)
                                                    .font(AppTypography.cardTitle)
                                                    .foregroundStyle(ThemeColors.textPrimary)
                                                Text(L10n.tr("%d steps", locale: locale, arguments: [macro.steps.count]))
                                                    .font(AppTypography.caption)
                                                    .foregroundStyle(ThemeColors.textSecondary)
                                            }

                                            Spacer()

                                            Button {
                                                if allowed {
                                                    runMacro(macro)
                                                } else {
                                                    router.showPaywall = true
                                                }
                                            } label: {
                                                HStack(spacing: 4) {
                                                    Image(systemName: allowed ? "play.fill" : "lock.fill")
                                                        .accessibilityHidden(true)
                                                    Text(allowed ? L10n.tr("Run", locale: locale) : L10n.tr("Pro", locale: locale))
                                                }
                                                .font(AppTypography.caption.weight(.semibold))
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 8)
                                                .background(
                                                    allowed ? ThemeColors.brandPrimary : ThemeColors.remoteKeySurface,
                                                    in: Capsule()
                                                )
                                                .foregroundStyle(allowed ? Color.white : ThemeColors.textPrimary)
                                            }

                                            Button(role: .destructive) {
                                                modelContext.delete(macro)
                                                try? modelContext.save()
                                            } label: {
                                                Image(systemName: "trash")
                                                    .font(.subheadline)
                                                    .foregroundStyle(ThemeColors.textSecondary)
                                            }
                                            .accessibilityLabel(L10n.tr("Delete", locale: locale))
                                            .padding(.leading, 4)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle(L10n.tr("Apps & Macros", locale: locale))
            .sheet(isPresented: $showMacroEditor) {
                MacroEditorSheetView(onSave: { newMacro in
                    modelContext.insert(newMacro)
                    try? modelContext.save()
                })
            }
        }
    }

    private func launchApp(_ app: TVStreamingApp) {
        HapticEngine.impact(.medium)
        guard storeManager.canLaunchApps() else {
            router.showPaywall = true
            return
        }
        Task {
            await ensureConnectedIfNeeded()
            let ok = await connectionManager.send(.launchApp(app))
            feedbackMessage = ok
                ? L10n.tr("Sent launch command for %@.", locale: locale, arguments: [app.displayName])
                : (connectionManager.lastErrorMessage ?? L10n.tr("Could not launch %@.", locale: locale, arguments: [app.displayName]))
        }
    }

    private func runMacro(_ macro: TVMacro) {
        HapticEngine.success()
        Task {
            let startsWithPowerOn = macro.steps.first?.command == .powerOn
            await ensureConnectedIfNeeded(skipConnectIfFirstStepIsPowerOn: startsWithPowerOn)
            connectionManager.runMacro(macro)
            feedbackMessage = L10n.tr("Running macro \"%@\"…", locale: locale, arguments: [macro.name])
        }
    }

    private func ensureConnectedIfNeeded(skipConnectIfFirstStepIsPowerOn: Bool = false) async {
        let target: TVDevice?
        if let activeID = preferences.activeDeviceID,
           let matched = devices.first(where: { $0.id == activeID }) {
            target = matched
        } else if let first = devices.first {
            preferences.activeDeviceID = first.id
            target = first
        } else {
            target = nil
        }

        guard let target else { return }

        let alreadyConnectedToTarget = connectionManager.activeDeviceID == target.id && connectionManager.connectionState.isConnected
        if skipConnectIfFirstStepIsPowerOn && !alreadyConnectedToTarget {
            connectionManager.syncActiveDeviceMetadata(target)
            return
        }

        if !alreadyConnectedToTarget {
            await connectionManager.connect(to: target, modelContext: modelContext)
        }
    }
}

public struct MacroEditorSheetView: View {
    private enum Field: Hashable {
        case name
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    @State private var name: String = ""
    @State private var symbolName: String = "sparkles"
    @State private var selectedSteps: [TVMacroStep] = [
        TVMacroStep(command: .powerOn, delayMilliseconds: 500),
        TVMacroStep(command: .launchApp(.netflix), delayMilliseconds: 400)
    ]
    @State private var selectedCommand: TVCommand = .volumeUp
    @FocusState private var focusedField: Field?

    public let onSave: (TVMacro) -> Void

    public init(onSave: @escaping (TVMacro) -> Void) {
        self.onSave = onSave
    }

    private let iconOptions: [(symbol: String, titleKey: String)] = [
        ("sparkles", "Sparkles"),
        ("popcorn.fill", "Movie Night"),
        ("moon.stars.fill", "Sleep"),
        ("sportscourt.fill", "Sports"),
        ("music.note", "Music"),
        ("gamecontroller.fill", "Gaming")
    ]

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Macro Details", locale: locale)) {
                    TextField(L10n.tr("Macro name (e.g. Movie Night)", locale: locale), text: $name)
                        .focused($focusedField, equals: .name)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(iconOptions, id: \.symbol) { option in
                                Button {
                                    symbolName = option.symbol
                                } label: {
                                    Image(systemName: option.symbol)
                                        .font(.title3)
                                        .frame(width: 42, height: 42)
                                        .background(
                                            symbolName == option.symbol
                                                ? ThemeColors.brandPrimary.opacity(0.22)
                                                : ThemeColors.remoteKeySurface,
                                            in: Circle()
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(L10n.tr(option.titleKey, locale: locale))
                                .accessibilityAddTraits(symbolName == option.symbol ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section(L10n.tr("Add Step", locale: locale)) {
                    Picker(L10n.tr("Command", locale: locale), selection: $selectedCommand) {
                        ForEach(TVCommand.macroPresetCommands, id: \.self) { command in
                            Label(command.localizedTitle(locale: locale), systemImage: command.sfSymbol)
                                .tag(command)
                        }
                    }

                    Button {
                        selectedSteps.append(TVMacroStep(command: selectedCommand, delayMilliseconds: 400))
                    } label: {
                        Label(L10n.tr("Add Command Step", locale: locale), systemImage: "plus.circle.fill")
                    }
                }

                Section(L10n.tr("Sequence (%d steps)", locale: locale, arguments: [selectedSteps.count])) {
                    ForEach(selectedSteps) { step in
                        HStack {
                            Image(systemName: step.command.sfSymbol)
                                .foregroundStyle(ThemeColors.brandPrimary)
                                .accessibilityHidden(true)
                            Text(step.command.localizedTitle(locale: locale))
                            Spacer()
                            Text("\(step.delayMilliseconds) ms")
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                    .onDelete { offsets in
                        selectedSteps.remove(atOffsets: offsets)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(L10n.tr("New Macro", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) {
                        let cleanName = TVMacro.sanitizeName(name)
                        let macro = TVMacro(
                            name: cleanName,
                            symbolName: symbolName,
                            accentHex: "#6366F1",
                            steps: selectedSteps
                        )
                        onSave(macro)
                        dismiss()
                    }
                    .disabled(selectedSteps.isEmpty)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done", locale: locale)) {
                        focusedField = nil
                    }
                }
            }
        }
    }
}
