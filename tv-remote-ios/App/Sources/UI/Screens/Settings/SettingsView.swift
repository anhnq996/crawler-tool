import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(\.locale) private var locale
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

    private enum ActiveModal: Identifiable {
        case shareFile(URL)
        case privacySheet
        case webURL(URL)

        var id: String {
            switch self {
            case .shareFile(let url): return "share-\(url.lastPathComponent)"
            case .privacySheet: return "privacy"
            case .webURL(let url): return "web-\(url.absoluteString)"
            }
        }
    }

    @State private var activeModal: ActiveModal? = nil
    @State private var pendingShareFileURL: URL? = nil
    @State private var showBackupImporter = false
    @State private var showResetConfirm = false
    @State private var statusAlertMessage: String? = nil

    public init() {}

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack {
            Form {
                // Pro Status Section
                Section(L10n.tr("Membership", locale: locale)) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(storeManager.isPro
                                 ? L10n.tr("BeamRemote Pro Active", locale: locale)
                                 : L10n.tr("Free Plan (1 TV + Demo TV)", locale: locale))
                                .font(AppTypography.sectionHeader)
                            Text(storeManager.isPro
                                 ? L10n.tr("All Pro features unlocked via Apple StoreKit 2.", locale: locale)
                                 : L10n.tr("Essential controls are free. Upgrade once for Keyboard, Touchpad, Apps & Wake-on-LAN.", locale: locale))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Spacer()
                        if !storeManager.isPro {
                            Button(L10n.tr("Upgrade", locale: locale)) {
                                HapticEngine.impact(.light)
                                router.showPaywall = true
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }

                    Button(L10n.tr("Restore Purchases", locale: locale)) {
                        HapticEngine.impact(.light)
                        Task {
                            let restored = await storeManager.restorePurchases()
                            TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                            statusAlertMessage = restored
                                ? L10n.tr("Pro purchase restored successfully.", locale: locale)
                                : L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                        }
                    }

                    Button(L10n.tr("Manage Apple Subscriptions", locale: locale)) {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    }
                }

                // Remote Feel & Controls
                Section(L10n.tr("Remote Feel", locale: locale)) {
                    Toggle(L10n.tr("Haptic Feedback", locale: locale), isOn: $bindablePrefs.hapticsEnabled)

                    Toggle(L10n.tr("Keep Screen Awake While Using Remote", locale: locale), isOn: $bindablePrefs.keepScreenAwake)

                    Picker(L10n.tr("Touchpad Sensitivity", locale: locale), selection: $bindablePrefs.touchpadSensitivity) {
                        ForEach(TouchpadSensitivity.allCases) { sensitivity in
                            Text(sensitivity.localizedTitle(locale: locale)).tag(sensitivity)
                        }
                    }
                }

                // Language Section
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
                                    .accessibilityHidden(true)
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

                // Data & Backup Section
                Section(L10n.tr("Devices & Backup", locale: locale)) {
                    Button(L10n.tr("Load Interactive Demo TV & Macros", locale: locale)) {
                        HapticEngine.impact(.light)
                        let inserted = DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                        TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                        statusAlertMessage = inserted > 0
                            ? L10n.tr("Demo TV and starter macros loaded.", locale: locale)
                            : L10n.tr("Demo TV and macros are already present.", locale: locale)
                    }

                    Button(L10n.tr("Export Saved TVs (CSV)", locale: locale)) {
                        cleanupTempShareFile()
                        do {
                            let url = try TVBackupService.writeTemporaryCSV(devices: devices)
                            pendingShareFileURL = url
                            activeModal = .shareFile(url)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Export JSON Backup", locale: locale)) {
                        cleanupTempShareFile()
                        do {
                            let url = try TVBackupService.writeTemporaryJSON(devices: devices, macros: macros)
                            pendingShareFileURL = url
                            activeModal = .shareFile(url)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Import JSON Backup", locale: locale)) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Reset All Saved Data", locale: locale), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                // Privacy & Support
                Section(L10n.tr("Privacy & Support", locale: locale)) {
                    Button(L10n.tr("Local Network Privacy Policy", locale: locale)) {
                        activeModal = .privacySheet
                    }

                    Button(L10n.tr("Privacy Policy", locale: locale)) {
                        activeModal = .webURL(AppConstants.privacyPolicyURL)
                    }

                    Button(L10n.tr("Support", locale: locale)) {
                        activeModal = .webURL(AppConstants.supportURL)
                    }

                    Button(L10n.tr("Terms (EULA)", locale: locale)) {
                        activeModal = .webURL(AppConstants.appleStandardEULAURL)
                    }

                    Button(L10n.tr("Replay Onboarding", locale: locale)) {
                        preferences.hasCompletedOnboarding = false
                    }
                }
            }
            .navigationTitle(L10n.tr("Settings", locale: locale))
            .sheet(item: $activeModal, onDismiss: cleanupTempShareFile) { modal in
                switch modal {
                case .shareFile(let url):
                    ShareSheet(items: [url])
                case .privacySheet:
                    PrivacyInfoSheetView()
                case .webURL(let url):
                    SafariView(url: url)
                }
            }
            .fileImporter(
                isPresented: $showBackupImporter,
                allowedContentTypes: [.json]
            ) { result in
                handleJSONImport(result)
            }
            .alert(L10n.tr("Reset All Saved Data?", locale: locale), isPresented: $showResetConfirm) {
                Button(L10n.tr("Reset", locale: locale), role: .destructive) {
                    deleteAllSavedData()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This removes all saved TVs, pairing tokens, and custom macros from this device.", locale: locale))
            }
            .alert(L10n.tr("BeamRemote", locale: locale), isPresented: Binding(
                get: { statusAlertMessage != nil },
                set: { if !$0 { statusAlertMessage = nil } }
            )) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(statusAlertMessage ?? "")
            }
        }
    }

    private func cleanupTempShareFile() {
        if let staleURL = pendingShareFileURL {
            try? FileManager.default.removeItem(at: staleURL)
        }
        pendingShareFileURL = nil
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
                    locale: locale,
                    arguments: [counts.devicesInserted, counts.macrosInserted]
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
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("Zero-Server Local Wi-Fi Architecture", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("BeamRemote communicates solely with Smart TVs on your local Wi-Fi network. Your saved TV IP addresses, MAC addresses, pairing tokens, and custom macros remain stored exclusively in SwiftData on your device.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Why Local Network Access Is Requested", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("iOS requires explicit Local Network permission to discover TVs over Bonjour/SSDP and send WebSocket, HTTP ECP, or Wake-on-LAN commands to TVs on your LAN.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Zero Ads & Zero Tracking", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("BeamRemote contains no advertising SDKs, no analytics trackers, and never uploads home network details.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .padding(20)
            }
            .navigationTitle(L10n.tr("Privacy Policy", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }
}
