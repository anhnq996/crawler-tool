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
    @Environment(HDStoreManager.self) private var storeManager
    @Environment(SleepAudioEngine.self) private var audioEngine

    @Query(sort: \SavedSoundMix.createdAt, order: .reverse)
    private var mixes: [SavedSoundMix]

    @Query(sort: \SleepTimerSession.startedAt, order: .reverse)
    private var sleepSessions: [SleepTimerSession]

    @State private var shareFileURL: URL? = nil
    @State private var activeSafariURL: URL? = nil
    @State private var showBackupImporter = false
    @State private var showPrivacySheet = false
    @State private var showResetConfirm = false
    @State private var statusAlertMessage: String? = nil

    public init() {}

    private var appVersionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack {
            Form {
                Section(L10n.tr("Membership", locale: locale)) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(
                                storeManager.isPro
                                    ? L10n.tr("StillHum Pro Active", locale: locale)
                                    : L10n.tr("Free Plan (9 Core Sounds + Full Timer)", locale: locale)
                            )
                            .font(AppTypography.sectionHeader)

                            Text(
                                storeManager.isPro
                                    ? L10n.tr("All 25 sounds, 6-layer mixing, 3-band EQ, unlimited custom mixes, backup & Widgets unlocked via StoreKit 2.", locale: locale)
                                    : L10n.tr("9 core sounds, 15s Pro previews, 4 presets, and full sleep timer stay free forever with 0 ads.", locale: locale)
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
                            .fixedSize(horizontal: true, vertical: false)
                        }
                    }

                    Button(L10n.tr("Restore Purchases", locale: locale)) {
                        Task { @MainActor in
                            let restored = await storeManager.restorePurchases()
                            HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                            statusAlertMessage = restored
                                ? L10n.tr("Pro purchase restored successfully.", locale: locale)
                                : L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                        }
                    }

                    Button(L10n.tr("Manage Apple Subscriptions", locale: locale)) {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    }
                }

                Section(L10n.tr("Audio & Bedside Behavior", locale: locale)) {
                    Toggle(L10n.tr("Mix With Other Audio", locale: locale), isOn: $bindablePrefs.mixWithOtherAudio)
                    Toggle(L10n.tr("Dim Nightstand Orb", locale: locale), isOn: $bindablePrefs.dimBedsideVisualizer)
                    Toggle(L10n.tr("Keep Screen Awake", locale: locale), isOn: $bindablePrefs.keepScreenAwake)
                    Toggle(L10n.tr("Haptic Feedback", locale: locale), isOn: $bindablePrefs.hapticsEnabled)

                    Picker(L10n.tr("Fade Curve", locale: locale), selection: $bindablePrefs.fadeCurve) {
                        ForEach(SleepFadeCurve.allCases) { curve in
                            Text(curve.localizedTitle(locale: locale)).tag(curve)
                        }
                    }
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

                Section(L10n.tr("Mixes & Backup", locale: locale)) {
                    Button(L10n.tr("Load Sample Sleep History", locale: locale)) {
                        let inserted = PresetCatalogSeeder.seedSampleSleepSessionsIfNeeded(
                            into: modelContext,
                            locale: preferences.effectiveLocale
                        )
                        HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                        statusAlertMessage = inserted > 0
                            ? L10n.tr("Loaded %lld sample sleep sessions.", locale: locale, arguments: [Int64(inserted)])
                            : L10n.tr("Sample sleep sessions are already present.", locale: locale)
                    }

                    Button {
                        if storeManager.canExportBackup() {
                            runExport {
                                try SoundBackupService.writeSleepLogCSVFile(sessions: sleepSessions, locale: locale)
                            }
                        } else {
                            router.presentPaywallSafely()
                        }
                    } label: {
                        HStack {
                            Text(L10n.tr("Export Sleep Log (CSV)", locale: locale))
                            Spacer()
                            if !storeManager.canExportBackup() {
                                ProBadgePill()
                            }
                        }
                    }

                    Button {
                        if storeManager.canExportBackup() {
                            runExport {
                                try SoundBackupService.writeJSONFile(mixes: mixes, sleepSessions: sleepSessions)
                            }
                        } else {
                            router.presentPaywallSafely()
                        }
                    } label: {
                        HStack {
                            Text(L10n.tr("Export JSON Backup", locale: locale))
                            Spacer()
                            if !storeManager.canExportBackup() {
                                ProBadgePill()
                            }
                        }
                    }

                    Button {
                        if storeManager.canExportBackup() {
                            showBackupImporter = true
                        } else {
                            router.presentPaywallSafely()
                        }
                    } label: {
                        HStack {
                            Text(L10n.tr("Import JSON Backup", locale: locale))
                            Spacer()
                            if !storeManager.canExportBackup() {
                                ProBadgePill()
                            }
                        }
                    }

                    Button(L10n.tr("Reset Custom Mixes & Sleep Log", locale: locale), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                Section(L10n.tr("Offline Privacy & Help", locale: locale)) {
                    Button(L10n.tr("Privacy Policy", locale: locale)) {
                        showPrivacySheet = true
                    }

                    Button(L10n.tr("Online Privacy Policy", locale: locale)) {
                        activeSafariURL = AppConstants.privacyPolicyURL
                    }

                    Button(L10n.tr("Terms of Use (EULA)", locale: locale)) {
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

                    HStack {
                        Text(L10n.tr("Version", locale: locale))
                            .foregroundStyle(ThemeColors.textPrimary)
                        Spacer()
                        Text(appVersionString)
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textSecondary)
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
                LocalAudioPrivacySheetView()
            }
            .sheet(isPresented: Binding(
                get: { activeSafariURL != nil },
                set: { if !$0 { activeSafariURL = nil } }
            )) {
                if let url = activeSafariURL {
                    SafariView(url: url)
                }
            }
            .fileImporter(
                isPresented: $showBackupImporter,
                allowedContentTypes: [.json]
            ) { result in
                handleJSONImport(result)
            }
            .alert(L10n.tr("Reset Custom Data?", locale: locale), isPresented: $showResetConfirm) {
                Button(L10n.tr("Reset", locale: locale), role: .destructive) {
                    deleteUserData()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This removes custom saved mixes and sleep timer history from this device while keeping built-in presets.", locale: locale))
            }
            .alert(AppConstants.appName, isPresented: Binding(
                get: { statusAlertMessage != nil },
                set: { if !$0 { statusAlertMessage = nil } }
            )) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(statusAlertMessage ?? "")
            }
        }
    }

    @MainActor
    private func runExport(_ builder: () throws -> URL) {
        cleanupTempShareFile()
        do {
            shareFileURL = try builder()
        } catch {
            statusAlertMessage = error.localizedDescription
        }
    }

    @MainActor
    private func contactSupport() {
        if let url = URL(string: "mailto:\(AppConstants.supportEmail)?subject=StillHum%20Support") {
            openURL(url) { accepted in
                if !accepted {
                    UIPasteboard.general.string = AppConstants.supportEmail
                    statusAlertMessage = L10n.tr(
                        "Support email (%@) has been copied to your clipboard.",
                        locale: locale,
                        arguments: [AppConstants.supportEmail]
                    )
                }
            }
        } else {
            UIPasteboard.general.string = AppConstants.supportEmail
            statusAlertMessage = L10n.tr(
                "Support email (%@) has been copied to your clipboard.",
                locale: locale,
                arguments: [AppConstants.supportEmail]
            )
        }
    }

    @MainActor
    private func cleanupTempShareFile() {
        if let staleURL = shareFileURL {
            try? FileManager.default.removeItem(at: staleURL)
        }
        shareFileURL = nil
    }

    @MainActor
    private func handleJSONImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                let decoded = try SoundBackupService.decodeJSONBackup(data)
                let counts = SoundBackupService.restore(decoded, into: modelContext)
                HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                statusAlertMessage = L10n.tr(
                    "Imported %lld mix(es) and %lld sleep session(s).",
                    locale: locale,
                    arguments: [Int64(counts.mixesInserted), Int64(counts.sessionsInserted)]
                )
            } catch {
                statusAlertMessage = error.localizedDescription
            }
        case .failure(let error):
            statusAlertMessage = error.localizedDescription
        }
    }

    @MainActor
    private func deleteUserData() {
        audioEngine.stopImmediately(recordSession: false)

        let allMixes = (try? modelContext.fetch(FetchDescriptor<SavedSoundMix>())) ?? []
        for mix in allMixes where !mix.isBuiltInPreset {
            if audioEngine.activeMixID == mix.id {
                audioEngine.activeMixID = nil
            }
            modelContext.delete(mix)
        }

        let allSessions = (try? modelContext.fetch(FetchDescriptor<SleepTimerSession>())) ?? []
        for session in allSessions {
            modelContext.delete(session)
        }

        try? modelContext.save()
        HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
    }
}
