import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VCStoreManager.self) private var storeManager
    @Environment(VideoCompressionEngine.self) private var engine

    @Query(sort: [SortDescriptor(\CompressionJobRecord.createdAt, order: .reverse)])
    private var jobs: [CompressionJobRecord]

    @State private var shareFileURL: URL? = nil
    @State private var activeSafariURL: URL? = nil
    @State private var showBackupImporter = false
    @State private var showResetConfirm = false
    @State private var statusAlertMessage: String? = nil

    public init() {}

    public var body: some View {
        @Bindable var bindablePrefs = preferences
        let _ = preferences.selectedLanguageCode

        NavigationStack {
            Form {
                // Membership Section
                Section(L10n.tr("Membership", locale: locale)) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(
                                storeManager.isPro
                                    ? L10n.tr("ClipSlim Pro Active", locale: locale)
                                    : L10n.tr("Free Plan", locale: locale)
                            )
                            .font(AppTypography.sectionHeader)

                            Text(
                                storeManager.isPro
                                    ? L10n.tr("All Pro tools unlocked via StoreKit 2 (Batch Queue, Custom Target MB & Widgets).", locale: locale)
                                    : L10n.tr(
                                        "Single-video presets are free forever. Upgrade once (%@) for Batch Queue & Custom Controls.",
                                        locale: locale,
                                        arguments: [storeManager.lifetimePriceDisplay]
                                    )
                            )
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Spacer()
                        if !storeManager.isPro {
                            Button(L10n.tr("Upgrade", locale: locale)) {
                                router.presentPaywall()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }

                    Button(L10n.tr("Restore Purchases", locale: locale)) {
                        Task {
                            let restored = await storeManager.restorePurchases()
                            VCSyncService.syncAll(
                                preferences: preferences,
                                isPro: storeManager.isPro,
                                modelContext: modelContext
                            )
                            statusAlertMessage = restored
                                ? L10n.tr("Pro purchase restored successfully.", locale: locale)
                                : L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                        }
                    }

                    Button(L10n.tr("Manage Apple Subscriptions", locale: locale)) {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    }
                }

                // Default Compression Preferences
                Section {
                    Picker(L10n.tr("Default Preset", locale: locale), selection: $bindablePrefs.defaultPreset) {
                        ForEach(CompressionPreset.allCases) { preset in
                            Text(preset.localizedTitle(locale: locale)).tag(preset)
                        }
                    }
                    .onChange(of: preferences.defaultPreset) { oldValue, newValue in
                        if !storeManager.canUsePreset(newValue) {
                            preferences.defaultPreset = oldValue.requiresPro ? .balancedHEVC : oldValue
                            router.presentPaywall()
                        }
                    }

                    Toggle(L10n.tr("Preserve GPS & Creation Date", locale: locale), isOn: $bindablePrefs.preserveMetadata)

                    Toggle(L10n.tr("Clean Audio Bitrate (96 kbps)", locale: locale), isOn: $bindablePrefs.useCleanAudioBitrate)

                    Toggle(L10n.tr("Remove Audio Track by Default", locale: locale), isOn: $bindablePrefs.stripAudio)

                    Toggle(L10n.tr("Auto-Save Compressed Videos to Photos", locale: locale), isOn: $bindablePrefs.autoSaveToPhotos)

                    Toggle(L10n.tr("Haptic Feedback", locale: locale), isOn: $bindablePrefs.hapticsEnabled)

                    if storeManager.canCustomizeCodecAndResolution() {
                        Picker(L10n.tr("Default Pro Codec", locale: locale), selection: $bindablePrefs.defaultCodec) {
                            ForEach(VideoCodecChoice.allCases) { codec in
                                Text(codec.localizedTitle(locale: locale)).tag(codec)
                            }
                        }

                        Picker(L10n.tr("Default Pro Resolution", locale: locale), selection: $bindablePrefs.defaultResolutionScale) {
                            ForEach(ResolutionScaleOption.allCases) { scale in
                                Text(scale.localizedTitle(locale: locale)).tag(scale)
                            }
                        }

                        Picker(L10n.tr("Default Pro Frame Rate", locale: locale), selection: $bindablePrefs.defaultFrameRateCap) {
                            ForEach(FrameRateCapOption.allCases) { fps in
                                Text(fps.localizedTitle(locale: locale)).tag(fps)
                            }
                        }
                    }
                } header: {
                    Text(L10n.tr("Compression Defaults", locale: locale))
                } footer: {
                    Text(L10n.tr("Clean audio bitrate uses 96 kbps AAC instead of 128 kbps to preserve extra visual bitrate for video.", locale: locale))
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

                // History & Backup Section
                Section(L10n.tr("History & Backup", locale: locale)) {
                    Button(L10n.tr("Seed Demo History", locale: locale)) {
                        let inserted = DemoDataSeeder.seedIfNeeded(
                            into: modelContext,
                            locale: preferences.effectiveLocale
                        )
                        VCSyncService.syncAll(
                            preferences: preferences,
                            isPro: storeManager.isPro,
                            modelContext: modelContext
                        )
                        statusAlertMessage = inserted > 0
                            ? L10n.tr("Added %d sample compression job(s) to History.", locale: locale, arguments: [inserted])
                            : L10n.tr("Demo compression history is already loaded.", locale: locale)
                    }

                    Button(L10n.tr("Export History (CSV)", locale: locale)) {
                        cleanupTempShareFile()
                        do {
                            shareFileURL = try VCBackupService.writeTemporaryCSV(jobs: jobs, locale: locale)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Export JSON Backup", locale: locale)) {
                        cleanupTempShareFile()
                        do {
                            shareFileURL = try VCBackupService.writeTemporaryJSON(jobs: jobs)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Import JSON Backup", locale: locale)) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Reset All Data", locale: locale), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                // Privacy & Support Section
                Section(L10n.tr("Privacy & Support", locale: locale)) {
                    Button(L10n.tr("On-Device Privacy Policy", locale: locale)) {
                        router.activeSheet = .privacyPolicy
                    }

                    Button(L10n.tr("Online Privacy Policy", locale: locale)) {
                        activeSafariURL = AppConstants.privacyPolicyURL
                    }

                    Button(L10n.tr("Support", locale: locale)) {
                        activeSafariURL = AppConstants.supportURL
                    }

                    Button(L10n.tr("Terms of Use (EULA)", locale: locale)) {
                        activeSafariURL = AppConstants.appleStandardEULAURL
                    }

                    Button(L10n.tr("Replay Onboarding", locale: locale)) {
                        preferences.hasCompletedOnboarding = false
                    }

                    HStack {
                        Text(L10n.tr("Version", locale: locale))
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")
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
                    ShareSheet(items: [url]) {
                        cleanupTempShareFile()
                    }
                }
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
            .alert(L10n.tr("Reset All Saved Data?", locale: locale), isPresented: $showResetConfirm) {
                Button(L10n.tr("Reset", locale: locale), role: .destructive) {
                    deleteAllSavedData()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This deletes all compression history records and resets compression preferences on this device.", locale: locale))
            }
            .alert(L10n.tr("ClipSlim", locale: locale), isPresented: Binding(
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
        if let staleURL = shareFileURL {
            PhotoLibraryVideoService.cleanupTemporaryFiles(urls: [staleURL])
        }
        shareFileURL = nil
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
                let decoded = try VCBackupService.decodeJSONBackup(data)
                let inserted = VCBackupService.restore(decoded, into: modelContext)
                VCSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    modelContext: modelContext
                )
                statusAlertMessage = L10n.tr("Imported %d compression job(s).", locale: locale, arguments: [inserted])
            } catch {
                statusAlertMessage = error.localizedDescription
            }
        case .failure(let error):
            statusAlertMessage = error.localizedDescription
        }
    }

    private func deleteAllSavedData() {
        if engine.isCompressing {
            engine.cancelCurrentCompression()
        }

        let freshJobs = (try? modelContext.fetch(FetchDescriptor<CompressionJobRecord>())) ?? []
        for job in freshJobs {
            modelContext.delete(job)
        }
        try? modelContext.save()

        preferences.resetAll()
        preferences.hasCompletedOnboarding = true

        let tempDir = FileManager.default.temporaryDirectory
        if let tempItems = try? FileManager.default.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil) {
            let clipSlimFiles = tempItems.filter { $0.lastPathComponent.hasPrefix("ClipSlim-") }
            PhotoLibraryVideoService.cleanupTemporaryFiles(urls: clipSlimFiles)
        }

        VCSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            modelContext: modelContext
        )
        statusAlertMessage = L10n.tr("All compression history and settings have been reset.", locale: locale)
    }
}
