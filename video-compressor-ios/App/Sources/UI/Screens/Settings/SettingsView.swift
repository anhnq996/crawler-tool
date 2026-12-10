import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VCStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\CompressionJobRecord.createdAt, order: .reverse)])
    private var jobs: [CompressionJobRecord]

    @State private var shareFileURL: URL? = nil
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
                Section(L10n.tr("Membership")) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(storeManager.isPro ? L10n.tr("ClipSlim Pro Active") : L10n.tr("Free Plan"))
                                .font(AppTypography.sectionHeader)
                            Text(
                                storeManager.isPro
                                    ? L10n.tr("All Pro tools unlocked via StoreKit 2 (Batch Queue, Custom Target MB & Widgets).")
                                    : L10n.tr("Single-video presets are free forever. Upgrade once ($8.99) for Batch Queue & Custom Controls.")
                            )
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Spacer()
                        if !storeManager.isPro {
                            Button(L10n.tr("Upgrade")) {
                                router.presentPaywall()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }

                    Button(L10n.tr("Restore Purchases")) {
                        Task {
                            let restored = await storeManager.restorePurchases()
                            VCSyncService.syncAll(
                                preferences: preferences,
                                isPro: storeManager.isPro,
                                modelContext: modelContext
                            )
                            statusAlertMessage = restored
                                ? L10n.tr("Pro purchase restored successfully.")
                                : L10n.tr("No active App Store purchases found for this Apple ID.")
                        }
                    }

                    Button(L10n.tr("Manage Apple Subscriptions")) {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    }
                }

                // Default Compression Preferences
                Section {
                    Picker(L10n.tr("Default Preset"), selection: $bindablePrefs.defaultPreset) {
                        ForEach(CompressionPreset.allCases) { preset in
                            Text(preset.displayName).tag(preset)
                        }
                    }
                    .onChange(of: preferences.defaultPreset) { oldValue, newValue in
                        if !storeManager.canUsePreset(newValue) {
                            preferences.defaultPreset = oldValue.requiresPro ? .balancedHEVC : oldValue
                            router.presentPaywall()
                        }
                    }

                    Toggle(L10n.tr("Preserve GPS & Creation Date"), isOn: $bindablePrefs.preserveMetadata)

                    Toggle(L10n.tr("Clean Audio Bitrate (96 kbps)"), isOn: $bindablePrefs.useCleanAudioBitrate)

                    Toggle(L10n.tr("Remove Audio Track by Default"), isOn: $bindablePrefs.stripAudio)

                    Toggle(L10n.tr("Auto-Save Compressed Videos to Photos"), isOn: $bindablePrefs.autoSaveToPhotos)

                    Toggle(L10n.tr("Haptic Feedback"), isOn: $bindablePrefs.hapticsEnabled)

                    if storeManager.canCustomizeCodecAndResolution() {
                        Picker(L10n.tr("Default Pro Codec"), selection: $bindablePrefs.defaultCodec) {
                            ForEach(VideoCodecChoice.allCases) { codec in
                                Text(codec.displayName).tag(codec)
                            }
                        }

                        Picker(L10n.tr("Default Pro Resolution"), selection: $bindablePrefs.defaultResolutionScale) {
                            ForEach(ResolutionScaleOption.allCases) { scale in
                                Text(scale.displayName).tag(scale)
                            }
                        }

                        Picker(L10n.tr("Default Pro Frame Rate"), selection: $bindablePrefs.defaultFrameRateCap) {
                            ForEach(FrameRateCapOption.allCases) { fps in
                                Text(fps.displayName).tag(fps)
                            }
                        }
                    }
                } header: {
                    Text(L10n.tr("Compression Defaults"))
                } footer: {
                    Text(L10n.tr("Clean audio bitrate uses 96 kbps AAC instead of 128 kbps to preserve extra visual bitrate for video."))
                }

                // Language Section
                Section(L10n.tr("Language")) {
                    Picker(L10n.tr("App Language"), selection: $bindablePrefs.selectedLanguageCode) {
                        ForEach(AppLanguages.all) { option in
                            Text("\(option.flag) \(option.nativeName)").tag(option.code)
                        }
                    }
                }

                // History & Backup Section
                Section(L10n.tr("History & Backup")) {
                    Button(L10n.tr("Seed Demo History")) {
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
                            ? L10n.tr("Added %d sample compression job(s) to History.", inserted)
                            : L10n.tr("Demo compression history is already loaded.")
                    }

                    Button(L10n.tr("Export History (CSV)")) {
                        do {
                            shareFileURL = try VCBackupService.writeTemporaryCSV(jobs: jobs)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Export JSON Backup")) {
                        do {
                            shareFileURL = try VCBackupService.writeTemporaryJSON(jobs: jobs)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Import JSON Backup")) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Reset All Data"), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                // Privacy & Support Section
                Section(L10n.tr("Privacy & Support")) {
                    Button(L10n.tr("On-Device Privacy Policy")) {
                        router.activeSheet = .privacyPolicy
                    }

                    Button(L10n.tr("Replay Onboarding")) {
                        preferences.hasCompletedOnboarding = false
                    }

                    HStack {
                        Text(L10n.tr("Version"))
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
            }
            .navigationTitle(L10n.tr("Settings"))
            .sheet(isPresented: Binding(
                get: { shareFileURL != nil },
                set: { isPresented in
                    if !isPresented {
                        if let staleURL = shareFileURL {
                            PhotoLibraryVideoService.cleanupTemporaryFiles(urls: [staleURL])
                        }
                        shareFileURL = nil
                    }
                }
            )) {
                if let url = shareFileURL {
                    ShareSheet(items: [url]) {
                        PhotoLibraryVideoService.cleanupTemporaryFiles(urls: [url])
                        shareFileURL = nil
                    }
                }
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
                Text(L10n.tr("This deletes all compression history records and resets compression preferences on this device."))
            }
            .alert(L10n.tr("ClipSlim"), isPresented: Binding(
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
                let decoded = try VCBackupService.decodeJSONBackup(data)
                let inserted = VCBackupService.restore(decoded, into: modelContext)
                VCSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    modelContext: modelContext
                )
                statusAlertMessage = L10n.tr("Imported %d compression job(s).", inserted)
            } catch {
                statusAlertMessage = error.localizedDescription
            }
        case .failure(let error):
            statusAlertMessage = error.localizedDescription
        }
    }

    private func deleteAllSavedData() {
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
        statusAlertMessage = L10n.tr("All compression history and settings have been reset.")
    }
}
