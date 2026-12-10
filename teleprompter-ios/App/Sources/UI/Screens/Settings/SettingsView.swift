import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CLStoreManager.self) private var storeManager
    @Environment(CameraRecorderEngine.self) private var cameraEngine

    @Query(sort: \TeleprompterScript.updatedAt, order: .reverse)
    private var scripts: [TeleprompterScript]

    @Query(sort: \RecordingTake.recordedAt, order: .reverse)
    private var takes: [RecordingTake]

    @State private var shareFileURL: URL? = nil
    @State private var showBackupImporter = false
    @State private var showPrivacySheet = false
    @State private var activeSafariURL: URL? = nil
    @State private var showResetConfirm = false
    @State private var statusAlertMessage: String? = nil
    @State private var pendingImportAlertMessage: String? = nil

    public init() {}

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack {
            Form {
                Section(L10n.tr("Membership", locale: locale)) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(
                                storeManager.isPro
                                    ? L10n.tr("CueLens Pro Active", locale: locale)
                                    : L10n.tr("Free Plan (5 User Scripts + HD Video Free)", locale: locale)
                            )
                            .font(AppTypography.sectionHeader)

                            Text(
                                storeManager.isPro
                                    ? L10n.tr("All Pro features unlocked via Apple StoreKit 2.", locale: locale)
                                    : L10n.tr("1080p HD recording, saving takes, and 1 WPM control stay free forever. Upgrade once for Voice Sync, 4K, Mirror X/Y & Widgets.", locale: locale)
                            )
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Spacer()
                        if !storeManager.isPro {
                            Button(L10n.tr("Upgrade", locale: locale)) {
                                router.showPaywall = true
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }

                    Button(L10n.tr("Restore Purchases", locale: locale)) {
                        Task { @MainActor in
                            let restored = await storeManager.restorePurchases()
                            CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                            statusAlertMessage = restored
                                ? L10n.tr("Pro purchase restored successfully.", locale: locale)
                                : L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                        }
                    }

                    Button(L10n.tr("Manage Apple Subscriptions", locale: locale)) {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    }
                }

                Section(L10n.tr("Teleprompter & Camera Defaults", locale: locale)) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.tr("Default Scroll Pace", locale: locale))
                            Spacer()
                            Button {
                                preferences.defaultWPM = TeleprompterScript.clampWPM(preferences.defaultWPM - 1)
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(L10n.tr("Decrease Scroll Pace", locale: locale))

                            Text(String(format: "%.1f WPM", preferences.defaultWPM))
                                .font(AppTypography.monoDigit)
                                .foregroundStyle(ThemeColors.brandPrimary)
                                .frame(minWidth: 88, alignment: .center)

                            Button {
                                preferences.defaultWPM = TeleprompterScript.clampWPM(preferences.defaultWPM + 1)
                            } label: {
                                Image(systemName: "plus.circle")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(L10n.tr("Increase Scroll Pace", locale: locale))
                        }
                        Slider(
                            value: $bindablePrefs.defaultWPM,
                            in: AppConstants.minWPM...AppConstants.maxWPM,
                            step: AppConstants.wpmStep
                        )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.tr("Default Font Size", locale: locale))
                            Spacer()
                            Text("\(Int(preferences.defaultFontSize)) pt")
                                .font(AppTypography.monoDigit)
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                        Slider(
                            value: $bindablePrefs.defaultFontSize,
                            in: AppConstants.minFontSize...AppConstants.maxFontSize,
                            step: 1
                        )
                    }

                    Picker(L10n.tr("Countdown Timer", locale: locale), selection: $bindablePrefs.defaultCountdown) {
                        ForEach(CountdownDurationOption.allCases) { option in
                            Text(option.localizedTitle(locale: locale)).tag(option)
                        }
                    }

                    Picker(L10n.tr("Default Camera Lens", locale: locale), selection: $bindablePrefs.preferredCameraLens) {
                        ForEach(CameraLensPosition.allCases) { lens in
                            Text(lens.localizedTitle(locale: locale)).tag(lens)
                        }
                    }

                    Picker(L10n.tr("Video Resolution", locale: locale), selection: $bindablePrefs.preferredResolution) {
                        ForEach(VideoResolutionPreset.allCases) { res in
                            Text(res.localizedTitle(locale: locale)).tag(res)
                        }
                    }
                    .onChange(of: preferences.preferredResolution) { _, newRes in
                        if newRes.requiresPro && !storeManager.canRecord4K() {
                            preferences.preferredResolution = .hd1080p
                            router.showPaywall = true
                        }
                    }

                    Picker(L10n.tr("Studio Dock Layout", locale: locale), selection: $bindablePrefs.preferredDockMode) {
                        ForEach(PrompterDockMode.allCases) { dock in
                            Text(dock.localizedTitle(locale: locale)).tag(dock)
                        }
                    }

                    Toggle(L10n.tr("Auto-Pause Voice Sync on Silence", locale: locale), isOn: $bindablePrefs.autoPauseOnSilence)
                    Toggle(L10n.tr("Keep Screen Awake", locale: locale), isOn: $bindablePrefs.keepScreenAwake)
                    Toggle(L10n.tr("Haptic Feedback", locale: locale), isOn: $bindablePrefs.hapticsEnabled)

                    Toggle(L10n.tr("Demo Camera Preview (Simulator Mode)", locale: locale), isOn: $bindablePrefs.isDemoCameraEnabled)
                        .onChange(of: preferences.isDemoCameraEnabled) { _, enabled in
                            if enabled {
                                cameraEngine.activateDemoCameraMode()
                            } else {
                                Task { @MainActor in
                                    await cameraEngine.startPreviewSession(
                                        position: preferences.preferredCameraLens,
                                        resolution: preferences.preferredResolution,
                                        preferDemoIfUnavailable: false
                                    )
                                    if let err = cameraEngine.lastErrorMessage {
                                        statusAlertMessage = err
                                    }
                                }
                            }
                        }
                }

                Section(L10n.tr("Bluetooth Remote & Keyboard", locale: locale)) {
                    Toggle(L10n.tr("Enable Bluetooth Clicker & Shortcuts", locale: locale), isOn: $bindablePrefs.bluetoothRemoteEnabled)
                        .onChange(of: preferences.bluetoothRemoteEnabled) { _, enabled in
                            if enabled && !storeManager.canUseBluetoothRemote() {
                                preferences.bluetoothRemoteEnabled = false
                                router.showPaywall = true
                            }
                        }

                    VStack(alignment: .leading, spacing: 6) {
                        shortcutRow(keys: "Space", desc: L10n.tr("Play / Pause Scroll", locale: locale))
                        shortcutRow(keys: "↑ / ↓ / + / -", desc: L10n.tr("Adjust ±1 WPM", locale: locale))
                        shortcutRow(keys: "PageUp / PageDown", desc: L10n.tr("Nudge Script Forward / Back", locale: locale))
                        shortcutRow(keys: "R · M · V", desc: L10n.tr("Record · Mirror · Voice Sync", locale: locale))
                    }
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                }

                Section(L10n.tr("Language", locale: locale)) {
                    NavigationLink {
                        LanguagePickerView()
                    } label: {
                        HStack {
                            Label(L10n.tr("App Language", locale: locale), systemImage: "globe")
                                .foregroundStyle(ThemeColors.textPrimary)
                            Spacer(minLength: 8)
                            let currentLang = preferences.currentLanguageOption
                            HStack(spacing: 5) {
                                Text(currentLang.flag)
                                Text(
                                    currentLang.isSystemDefault
                                        ? L10n.tr("System Default", locale: locale)
                                        : currentLang.nativeName
                                )
                                .font(.subheadline)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .lineLimit(1)
                            }
                        }
                    }
                }

                Section(L10n.tr("Scripts & JSON Backup", locale: locale)) {
                    Button(L10n.tr("Load Sample Creator Scripts", locale: locale)) {
                        let inserted = DemoScriptSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                        CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                        statusAlertMessage = inserted > 0
                            ? L10n.tr("Loaded %lld sample teleprompter scripts.", locale: locale, arguments: [inserted])
                            : L10n.tr("Sample teleprompter scripts are already present.", locale: locale)
                    }

                    Button(L10n.tr("Export Scripts JSON Backup", locale: locale)) {
                        cleanupTempShareFile()
                        do {
                            shareFileURL = try ScriptBackupService.writeJSONFile(scripts: scripts)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Import Scripts JSON Backup", locale: locale)) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Delete All Scripts & Takes", locale: locale), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                Section(L10n.tr("Privacy & Support", locale: locale)) {
                    Button(L10n.tr("On-Device Studio Privacy Policy", locale: locale)) {
                        showPrivacySheet = true
                    }

                    Button(L10n.tr("Online Privacy Policy", locale: locale)) {
                        activeSafariURL = AppConstants.privacyPolicyURL
                    }

                    Button(L10n.tr("Terms (EULA)", locale: locale)) {
                        activeSafariURL = AppConstants.appleStandardEULAURL
                    }

                    Button(L10n.tr("Help & Support", locale: locale)) {
                        activeSafariURL = AppConstants.supportURL
                    }

                    Button(L10n.tr("Contact Support", locale: locale)) {
                        contactSupport()
                    }

                    Button(L10n.tr("Replay Onboarding", locale: locale)) {
                        preferences.hasCompletedOnboarding = false
                    }
                }
            }
            .navigationTitle(L10n.tr("Settings", locale: locale))
            .sheet(isPresented: Binding(
                get: { shareFileURL != nil },
                set: { isPresented in
                    if !isPresented {
                        cleanupTempShareFile()
                    }
                }
            )) {
                if let url = shareFileURL {
                    ShareSheet(items: [url])
                }
            }
            .sheet(isPresented: $showPrivacySheet) {
                PrivacyPolicySheetView()
                    .environment(\.locale, preferences.effectiveLocale)
            }
            .sheet(isPresented: Binding(
                get: { activeSafariURL != nil },
                set: { if !$0 { activeSafariURL = nil } }
            )) {
                if let url = activeSafariURL {
                    SafariView(url: url)
                        .ignoresSafeArea()
                }
            }
            .sheet(isPresented: $showBackupImporter, onDismiss: {
                if let pending = pendingImportAlertMessage {
                    pendingImportAlertMessage = nil
                    statusAlertMessage = pending
                }
            }) {
                DocumentPickerRepresentable(
                    contentTypes: [.json],
                    onPickURL: { url in
                        showBackupImporter = false
                        handleJSONImport(url)
                    },
                    onCancel: {
                        showBackupImporter = false
                    }
                )
                .ignoresSafeArea()
            }
            .alert(L10n.tr("Delete All Scripts & Takes?", locale: locale), isPresented: $showResetConfirm) {
                Button(L10n.tr("Delete All", locale: locale), role: .destructive) {
                    deleteAllSavedData()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This permanently removes all scripts and locally recorded video takes from this device.", locale: locale))
            }
            .alert(L10n.tr("CueLens", locale: locale), isPresented: Binding(
                get: { statusAlertMessage != nil },
                set: { if !$0 { statusAlertMessage = nil } }
            )) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(statusAlertMessage ?? "")
            }
        }
    }

    private func shortcutRow(keys: String, desc: String) -> some View {
        HStack {
            Text(keys)
                .font(AppTypography.badge)
                .foregroundStyle(ThemeColors.brandPrimary)
                .frame(width: 120, alignment: .leading)
            Text(desc)
                .foregroundStyle(ThemeColors.textSecondary)
        }
    }

    @MainActor
    private func cleanupTempShareFile() {
        if let staleURL = shareFileURL {
            try? FileManager.default.removeItem(at: staleURL)
        }
        shareFileURL = nil
    }

    private func contactSupport() {
        if let url = URL(string: "mailto:\(AppConstants.supportEmail)?subject=CueLens%20Support") {
            openURL(url) { accepted in
                if !accepted {
                    UIPasteboard.general.string = AppConstants.supportEmail
                    statusAlertMessage = L10n.tr("Support email (%@) has been copied to your clipboard.", locale: locale, arguments: [AppConstants.supportEmail])
                }
            }
        } else {
            UIPasteboard.general.string = AppConstants.supportEmail
            statusAlertMessage = L10n.tr("Support email (%@) has been copied to your clipboard.", locale: locale, arguments: [AppConstants.supportEmail])
        }
    }

    private func handleJSONImport(_ url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try ScriptBackupService.decodeJSONBackup(data)
            let result = ScriptBackupService.restore(decoded, into: modelContext)
            CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
            pendingImportAlertMessage = L10n.tr(
                "Imported %lld script(s) (%lld duplicate IDs skipped).",
                locale: locale,
                arguments: [result.scriptsInserted, result.scriptsSkipped]
            )
        } catch {
            pendingImportAlertMessage = error.localizedDescription
        }
    }

    private func deleteAllSavedData() {
        cameraEngine.stopPreviewSession()
        for take in takes {
            take.deleteLocalVideoFile()
            modelContext.delete(take)
        }
        for script in scripts {
            modelContext.delete(script)
        }
        preferences.activeScriptID = nil
        router.selectedScriptID = nil
        try? modelContext.save()
        CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }
}
