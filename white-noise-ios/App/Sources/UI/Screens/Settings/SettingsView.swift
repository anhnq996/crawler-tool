import SwiftData
import SwiftUI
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
    @State private var showBackupImporter = false
    @State private var showPrivacySheet = false
    @State private var showResetConfirm = false
    @State private var statusAlertMessage: String? = nil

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
                                    ? L10n.tr("HushDrift Pro Active", locale: locale)
                                    : L10n.tr("Free Plan (1 Active Generator + Full Timer)", locale: locale)
                            )
                            .font(AppTypography.sectionHeader)

                            Text(
                                storeManager.isPro
                                    ? L10n.tr("All 6-layer mixing, Biquad EQ, Baby & Tinnitus presets, and Widgets unlocked via StoreKit 2.", locale: locale)
                                    : L10n.tr("All 9 sounds and sleep timer stay free forever with 0 ads. Upgrade once for 6-layer mixing, EQ, Baby & Tinnitus presets.", locale: locale)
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
                    Picker(L10n.tr("App Language", locale: locale), selection: $bindablePrefs.selectedLanguageCode) {
                        ForEach(AppLanguages.all) { option in
                            Text("\(option.flag) \(option.nativeName)").tag(option.code)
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
                            ? L10n.tr("Loaded %lld sample sleep sessions.", locale: locale, arguments: [inserted])
                            : L10n.tr("Sample sleep sessions are already present.", locale: locale)
                    }

                    Button(L10n.tr("Export Sleep Log (CSV)", locale: locale)) {
                        runExport {
                            try SoundBackupService.writeSleepLogCSVFile(sessions: sleepSessions, locale: locale)
                        }
                    }

                    Button(L10n.tr("Export JSON Backup", locale: locale)) {
                        runExport {
                            try SoundBackupService.writeJSONFile(mixes: mixes, sleepSessions: sleepSessions)
                        }
                    }

                    Button(L10n.tr("Import JSON Backup", locale: locale)) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Reset Custom Mixes & Sleep Log", locale: locale), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                Section(L10n.tr("Offline Privacy & Help", locale: locale)) {
                    Button(L10n.tr("Zero-Server Audio Privacy Promise", locale: locale)) {
                        showPrivacySheet = true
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
                LocalAudioPrivacySheetView()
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
        do {
            shareFileURL = try builder()
        } catch {
            statusAlertMessage = error.localizedDescription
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
                    arguments: [counts.mixesInserted, counts.sessionsInserted]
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

private struct LocalAudioPrivacySheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("100% Procedural Offline Synthesis", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("HushDrift generates every noise color, fan, rain, ocean, cabin, and heartbeat sound mathematically on your device via AVAudioSourceNode. Zero audio tracks are downloaded or streamed, and zero network requests are ever made for playback or license verification.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Zero Ads & Zero Trackers", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("HushDrift contains zero advertising SDKs, zero analytics trackers, and zero pop-up ads that could wake you up at night.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Local Data Control", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("Your custom mixes and sleep timer sessions live strictly in local SwiftData storage and can be exported or restored anytime as portable JSON.", locale: locale))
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
