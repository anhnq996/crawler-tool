import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CleanerStoreManager.self) private var storeManager
    @Environment(PhotoLibraryScanner.self) private var scanner

    @Query(sort: [SortDescriptor(\CleaningHistoryEntry.cleanedAt, order: .reverse)])
    private var historyEntries: [CleaningHistoryEntry]

    @Query(sort: [SortDescriptor(\ScanSessionRecord.scannedAt, order: .reverse)])
    private var scanSessions: [ScanSessionRecord]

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
                Section(L10n.tr("Membership")) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(storeManager.isPro ? L10n.tr("CleanRoll Pro Active") : L10n.tr("Free Plan (50 Cleanings/Day)"))
                                .font(AppTypography.sectionHeader)
                            Text(
                                storeManager.isPro
                                    ? L10n.tr("Unlimited cleanings, Auto-Mark All, Video Compression & Loupe unlocked.")
                                    : L10n.tr("Full scans & Review Bin Rescue are always free. %d free left today.", storeManager.remainingFreeDeletionsToday)
                            )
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
                            WidgetSyncService.syncAll(
                                scanner: scanner,
                                storeManager: storeManager,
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

                Section(L10n.tr("Scanner & Cleaning Rules")) {
                    Picker(L10n.tr("Similarity Sensitivity"), selection: $bindablePrefs.sensitivityPreset) {
                        ForEach(SensitivityPreset.allCases) { preset in
                            Text(preset.localizedTitle).tag(preset)
                        }
                    }

                    Text(preferences.sensitivityPreset.localizedDescription)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Toggle(L10n.tr("Protect Favorited Photos in Auto-Mark"), isOn: $bindablePrefs.protectFavorites)
                    Toggle(L10n.tr("Haptic Feedback"), isOn: $bindablePrefs.hapticsEnabled)
                    Toggle(L10n.tr("Use Built-in Demo Library"), isOn: $bindablePrefs.useDemoLibrary)
                }

                Section(L10n.tr("Language")) {
                    Picker(L10n.tr("App Language"), selection: $bindablePrefs.selectedLanguageCode) {
                        ForEach(AppLanguages.all) { option in
                            Text("\(option.flag) \(option.nativeName)").tag(option.code)
                        }
                    }
                }

                Section(L10n.tr("Recent Cleaning History")) {
                    if historyEntries.isEmpty {
                        Text(L10n.tr("No cleanings recorded yet."))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    } else {
                        ForEach(historyEntries.prefix(6)) { entry in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.category.localizedLongTitle)
                                        .font(AppTypography.cardTitle)
                                    Text(entry.cleanedAt.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption2)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(ByteFormatting.formatCompactMB(entry.bytesReclaimed))
                                        .font(AppTypography.monoMetric)
                                        .foregroundStyle(ThemeColors.keepEmerald)
                                    Text(L10n.tr("%d items", entry.itemsDeleted))
                                        .font(.caption2)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }
                            }
                        }
                    }
                }

                Section(L10n.tr("Backup & Reports")) {
                    Button(L10n.tr("Reset & Reload Demo Library")) {
                        DemoPhotoLibraryProvider.shared.reset()
                        DemoDataSeeder.seedIfNeeded(into: modelContext, forceReset: true)
                        preferences.useDemoLibrary = true
                        scanner.startScan(
                            preferences: preferences,
                            storeManager: storeManager,
                            modelContext: modelContext,
                            forceDemo: true
                        )
                        statusAlertMessage = L10n.tr("Demo photo & video library reloaded.")
                    }

                    Button(L10n.tr("Export Cleaning Log (CSV)")) {
                        do {
                            shareFileURL = try CleanerReportService.writeTemporaryCSV(historyEntries: historyEntries)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Export JSON Backup")) {
                        do {
                            shareFileURL = try CleanerReportService.writeTemporaryJSON(
                                historyEntries: historyEntries,
                                scanSessions: scanSessions
                            )
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Import JSON Backup")) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Reset Cleaning History"), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                Section(L10n.tr("Privacy & Support")) {
                    Button(L10n.tr("100% On-Device Privacy Policy")) {
                        showPrivacySheet = true
                    }

                    Button(L10n.tr("Contact Support")) {
                        if let mailURL = URL(string: "mailto:\(AppConstants.supportEmail)") {
                            openURL(mailURL)
                        }
                    }

                    Button(L10n.tr("Replay Onboarding")) {
                        preferences.hasCompletedOnboarding = false
                    }
                }
            }
            .navigationTitle(L10n.tr("Settings"))
            .onChange(of: preferences.sensitivityPreset) { _, _ in
                if preferences.useDemoLibrary || scanner.permissionState.isReadable {
                    scanner.startScan(
                        preferences: preferences,
                        storeManager: storeManager,
                        modelContext: modelContext
                    )
                }
            }
            .onChange(of: preferences.useDemoLibrary) { _, newValue in
                if newValue {
                    DemoDataSeeder.seedIfNeeded(into: modelContext)
                    scanner.startScan(
                        preferences: preferences,
                        storeManager: storeManager,
                        modelContext: modelContext,
                        forceDemo: true
                    )
                } else {
                    scanner.refreshPermissionStatus()
                    if scanner.permissionState.isReadable {
                        scanner.startScan(
                            preferences: preferences,
                            storeManager: storeManager,
                            modelContext: modelContext,
                            forceDemo: false
                        )
                    } else {
                        scanner.exitDemoMode(
                            storeManager: storeManager,
                            modelContext: modelContext
                        )
                    }
                }
            }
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
            .alert(L10n.tr("Reset Cleaning History?"), isPresented: $showResetConfirm) {
                Button(L10n.tr("Reset"), role: .destructive) {
                    deleteAllSavedData()
                }
                Button(L10n.tr("Cancel"), role: .cancel) {}
            } message: {
                Text(L10n.tr("This clears your local cleaning history and scan logs on this device. Your Apple Photos library is not touched."))
            }
            .alert(AppConstants.appName, isPresented: Binding(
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
                let decoded = try CleanerReportService.decodeJSONBackup(data)
                let counts = CleanerReportService.restore(decoded, into: modelContext)
                WidgetSyncService.syncAll(
                    scanner: scanner,
                    storeManager: storeManager,
                    modelContext: modelContext
                )
                statusAlertMessage = L10n.tr(
                    "Imported %d cleaning record(s) and %d scan session(s).",
                    counts.historyInserted,
                    counts.sessionsInserted
                )
            } catch {
                statusAlertMessage = error.localizedDescription
            }
        case .failure(let error):
            statusAlertMessage = error.localizedDescription
        }
    }

    private func deleteAllSavedData() {
        let freshEntries = (try? modelContext.fetch(FetchDescriptor<CleaningHistoryEntry>())) ?? []
        let freshSessions = (try? modelContext.fetch(FetchDescriptor<ScanSessionRecord>())) ?? []
        for entry in freshEntries {
            modelContext.delete(entry)
        }
        for session in freshSessions {
            modelContext.delete(session)
        }
        try? modelContext.save()
        scanner.rescueAll()
        WidgetSyncService.syncAll(
            scanner: scanner,
            storeManager: storeManager,
            modelContext: modelContext
        )
    }
}

private struct PrivacyInfoSheetView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("100% On-Device Photo Processing"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("CleanRoll computes perceptual hashes (dHash), Apple Vision image feature prints, Laplacian blur scores, and video compression completely inside your iPhone. No photo, video, or thumbnail ever leaves your device."))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Two-Step Safety & 30-Day Recovery"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("Swiping or marking duplicates only queues items into your Safe Review Bin. Confirming deletion asks Apple Photos to move items to Recently Deleted, where they remain recoverable for 30 days."))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Zero Ads & Zero Analytics SDKs"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("CleanRoll contains zero advertising networks, zero third-party telemetry, and never requires an account."))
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
