import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(TVStoreManager.self) private var storeManager
    @Environment(TVConnectionManager.self) private var connectionManager

    @Query(sort: [SortDescriptor(\TVDevice.sortOrder), SortDescriptor(\TVDevice.createdAt)])
    private var devices: [TVDevice]

    @Query(sort: [SortDescriptor(\TVMacro.createdAt)])
    private var macros: [TVMacro]

    @State private var shareFileURL: URL? = nil
    @State private var showBackupImporter = false
    @State private var showPrivacySheet = false
    @State private var showResetConfirm = false
    @State private var statusAlertMessage: String? = nil

    public init() {}

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack {
            Form {
                // Pro Status Section
                Section(L10n.tr("Membership")) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(storeManager.isPro ? L10n.tr("BeamRemote Pro Active") : L10n.tr("Free Plan (1 TV + Demo TV)"))
                                .font(AppTypography.sectionHeader)
                            Text(storeManager.isPro
                                 ? L10n.tr("All Pro features unlocked via Apple StoreKit 2.")
                                 : L10n.tr("Essential controls are free. Upgrade once for Keyboard, Touchpad, Apps & Wake-on-LAN."))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Spacer()
                        if !storeManager.isPro {
                            Button(L10n.tr("Upgrade")) {
                                router.showPaywall = true
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }

                    Button(L10n.tr("Restore Purchases")) {
                        Task {
                            let restored = await storeManager.restorePurchases()
                            TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                            statusAlertMessage = restored
                                ? L10n.tr("Pro purchase restored successfully.")
                                : L10n.tr("No active App Store purchases found for this Apple ID.")
                        }
                    }

                    Button(L10n.tr("Manage Apple Subscriptions")) {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    }
                }

                // Remote Feel & Controls
                Section(L10n.tr("Remote Feel")) {
                    Toggle(L10n.tr("Haptic Feedback"), isOn: $bindablePrefs.hapticsEnabled)

                    Toggle(L10n.tr("Keep Screen Awake While Using Remote"), isOn: $bindablePrefs.keepScreenAwake)

                    Picker(L10n.tr("Touchpad Sensitivity"), selection: $bindablePrefs.touchpadSensitivity) {
                        ForEach(TouchpadSensitivity.allCases) { sensitivity in
                            Text(sensitivity.localizedTitle).tag(sensitivity)
                        }
                    }
                }

                // Language Section
                Section(L10n.tr("Language")) {
                    Picker(L10n.tr("App Language"), selection: $bindablePrefs.selectedLanguageCode) {
                        ForEach(AppLanguages.all) { option in
                            Text("\(option.flag) \(option.nativeName)").tag(option.code)
                        }
                    }
                }

                // Data & Backup Section
                Section(L10n.tr("Devices & Backup")) {
                    Button(L10n.tr("Load Interactive Demo TV & Macros")) {
                        let inserted = DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                        TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                        statusAlertMessage = inserted > 0
                            ? L10n.tr("Demo TV and starter macros loaded.")
                            : L10n.tr("Demo TV and macros are already present.")
                    }

                    Button(L10n.tr("Export Saved TVs (CSV)")) {
                        do {
                            shareFileURL = try TVBackupService.writeTemporaryCSV(devices: devices)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Export JSON Backup")) {
                        do {
                            shareFileURL = try TVBackupService.writeTemporaryJSON(devices: devices, macros: macros)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Import JSON Backup")) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Reset All Saved Data"), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                // Privacy & Support
                Section(L10n.tr("Privacy & Support")) {
                    Button(L10n.tr("Local Network Privacy Policy")) {
                        showPrivacySheet = true
                    }

                    Button(L10n.tr("Replay Onboarding")) {
                        preferences.hasCompletedOnboarding = false
                    }
                }
            }
            .navigationTitle(L10n.tr("Settings"))
            .sheet(isPresented: Binding(
                get: { shareFileURL != nil },
                set: {
                    if !$0 {
                        if let staleURL = shareFileURL {
                            try? FileManager.default.removeItem(at: staleURL)
                        }
                        shareFileURL = nil
                    }
                }
            )) {
                if let url = shareFileURL {
                    ShareSheet(items: [url])
                }
            }
            .sheet(isPresented: $showPrivacySheet) {
                PrivacyInfoSheetView()
            }
            .fileImporter(
                isPresented: $showBackupImporter,
                allowedContentTypes: [.json]
            ) { result in
                handleJSONImport(result)
            }
            .alert(L10n.tr("Reset All Saved Data?"), isPresented: $showResetConfirm) {
                Button(L10n.tr("Reset"), role: .destructive) {
                    deleteAllSavedData()
                }
                Button(L10n.tr("Cancel"), role: .cancel) {}
            } message: {
                Text(L10n.tr("This removes all saved TVs, pairing tokens, and custom macros from this device."))
            }
            .alert(L10n.tr("BeamRemote"), isPresented: Binding(
                get: { statusAlertMessage != nil },
                set: { if !$0 { statusAlertMessage = nil } }
            )) {
                Button(L10n.tr("OK"), role: .cancel) {}
            } message: {
                Text(statusAlertMessage ?? "")
            }
        }
    }

    private func handleJSONImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                let decoded = try TVBackupService.decodeJSONBackup(data)
                let counts = TVBackupService.restore(decoded, into: modelContext)
                TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                statusAlertMessage = L10n.tr(
                    "Imported %d TV(s) and %d macro(s).",
                    counts.devicesInserted,
                    counts.macrosInserted
                )
            } catch {
                statusAlertMessage = error.localizedDescription
            }
        case .failure(let error):
            statusAlertMessage = error.localizedDescription
        }
    }

    private func deleteAllSavedData() {
        connectionManager.disconnect()
        let freshDevices = (try? modelContext.fetch(FetchDescriptor<TVDevice>())) ?? []
        let freshMacros = (try? modelContext.fetch(FetchDescriptor<TVMacro>())) ?? []
        for device in freshDevices {
            modelContext.delete(device)
        }
        for macro in freshMacros {
            modelContext.delete(macro)
        }
        try? modelContext.save()
        preferences.activeDeviceID = nil
        connectionManager.demoState.reset()
        TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }
}

private struct PrivacyInfoSheetView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("Zero-Server Local Wi-Fi Architecture"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("BeamRemote communicates solely with Smart TVs on your local Wi-Fi network. Your saved TV IP addresses, MAC addresses, pairing tokens, and custom macros remain stored exclusively in SwiftData on your device."))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Why Local Network Access Is Requested"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("iOS requires explicit Local Network permission to discover TVs over Bonjour/SSDP and send WebSocket, HTTP ECP, or Wake-on-LAN commands to TVs on your LAN."))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Zero Ads & Zero Tracking"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("BeamRemote contains no advertising SDKs, no analytics trackers, and never uploads home network details."))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .padding(20)
            }
            .navigationTitle(L10n.tr("Privacy Policy"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done")) {
                        dismiss()
                    }
                }
            }
        }
    }
}
