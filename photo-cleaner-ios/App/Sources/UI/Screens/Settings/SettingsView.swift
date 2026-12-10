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
    @Environment(CleanerStoreManager.self) private var storeManager
    @Environment(PhotoLibraryScanner.self) private var scanner

    @Query(sort: [SortDescriptor(\CleaningHistoryEntry.cleanedAt, order: .reverse)])
    private var historyEntries: [CleaningHistoryEntry]

    @Query(sort: [SortDescriptor(\ScanSessionRecord.scannedAt, order: .reverse)])
    private var scanSessions: [ScanSessionRecord]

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
                                    ? L10n.tr("CleanRoll Pro Active", locale: locale)
                                    : L10n.tr("Free Plan (50 Cleanings/Day)", locale: locale)
                            )
                            .font(AppTypography.sectionHeader)
                            Text(
                                storeManager.isPro
                                    ? L10n.tr("Unlimited cleanings, Auto-Mark All, Video Compression & Loupe unlocked.", locale: locale)
                                    : L10n.tr(
                                        "Full scans & Review Bin Rescue are always free. %lld free left today.",
                                        locale: locale,
                                        arguments: [storeManager.remainingFreeDeletionsToday]
                                    )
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
                            WidgetSyncService.syncAll(
                                scanner: scanner,
                                storeManager: storeManager,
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

                Section(L10n.tr("Scanner & Cleaning Rules", locale: locale)) {
                    Picker(L10n.tr("Similarity Sensitivity", locale: locale), selection: $bindablePrefs.sensitivityPreset) {
                        ForEach(SensitivityPreset.allCases) { preset in
                            Text(preset.localizedTitle(locale: locale)).tag(preset)
                        }
                    }

                    Text(preferences.sensitivityPreset.localizedDescription(locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Toggle(L10n.tr("Protect Favorited Photos in Auto-Mark", locale: locale), isOn: $bindablePrefs.protectFavorites)
                    Toggle(L10n.tr("Haptic Feedback", locale: locale), isOn: $bindablePrefs.hapticsEnabled)
                    Toggle(L10n.tr("Use Built-in Demo Library", locale: locale), isOn: $bindablePrefs.useDemoLibrary)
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

                Section(L10n.tr("Recent Cleaning History", locale: locale)) {
                    if historyEntries.isEmpty {
                        Text(L10n.tr("No cleanings recorded yet.", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    } else {
                        ForEach(historyEntries.prefix(6)) { entry in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.category.localizedLongTitle(locale: locale))
                                        .font(AppTypography.cardTitle)
                                    Text(
                                        entry.cleanedAt.formatted(
                                            Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale)
                                        )
                                    )
                                    .font(.caption2)
                                    .foregroundStyle(ThemeColors.textSecondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(ByteFormatting.formatCompactMB(entry.bytesReclaimed))
                                        .font(AppTypography.monoMetric)
                                        .foregroundStyle(ThemeColors.keepEmerald)
                                    Text(L10n.tr("%lld items", locale: locale, arguments: [entry.itemsDeleted]))
                                        .font(.caption2)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }
                            }
                        }
                    }
                }

                Section(L10n.tr("Backup & Reports", locale: locale)) {
                    Button(L10n.tr("Reset & Reload Demo Library", locale: locale)) {
                        DemoPhotoLibraryProvider.shared.reset()
                        DemoDataSeeder.seedIfNeeded(into: modelContext, forceReset: true, locale: locale)
                        preferences.useDemoLibrary = true
                        scanner.startScan(
                            preferences: preferences,
                            storeManager: storeManager,
                            modelContext: modelContext,
                            forceDemo: true
                        )
                        statusAlertMessage = L10n.tr("Demo photo & video library reloaded.", locale: locale)
                    }

                    Button(L10n.tr("Export Cleaning Log (CSV)", locale: locale)) {
                        runExport {
                            try CleanerReportService.writeTemporaryCSV(historyEntries: historyEntries, locale: locale)
                        }
                    }

                    Button(L10n.tr("Export JSON Backup", locale: locale)) {
                        runExport {
                            try CleanerReportService.writeTemporaryJSON(
                                historyEntries: historyEntries,
                                scanSessions: scanSessions
                            )
                        }
                    }

                    Button(L10n.tr("Import JSON Backup", locale: locale)) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Reset Cleaning History", locale: locale), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                Section(L10n.tr("Privacy & Support", locale: locale)) {
                    Button(L10n.tr("100% On-Device Privacy Policy", locale: locale)) {
                        showPrivacySheet = true
                    }

                    Button(L10n.tr("Online Privacy Policy", locale: locale)) {
                        activeSafariURL = AppConstants.privacyPolicyURL
                    }

                    Button(L10n.tr("Help & Support", locale: locale)) {
                        activeSafariURL = AppConstants.supportURL
                    }

                    Button(L10n.tr("Terms of Use (EULA)", locale: locale)) {
                        activeSafariURL = AppConstants.appleStandardEULAURL
                    }

                    Button(L10n.tr("Contact Support", locale: locale)) {
                        contactSupport()
                    }

                    Button(L10n.tr("Replay Onboarding", locale: locale)) {
                        preferences.hasCompletedOnboarding = false
                    }

                    HStack {
                        Text(L10n.tr("Version", locale: locale))
                            .foregroundStyle(ThemeColors.textSecondary)
                        Spacer()
                        Text(appVersionString)
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
            }
            .navigationTitle(L10n.tr("Settings", locale: locale))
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
                    DemoDataSeeder.seedIfNeeded(into: modelContext, locale: locale)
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
                PrivacyInfoSheetView()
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
            .alert(L10n.tr("Reset Cleaning History?", locale: locale), isPresented: $showResetConfirm) {
                Button(L10n.tr("Reset", locale: locale), role: .destructive) {
                    deleteAllSavedData()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This clears your local cleaning history and scan logs on this device. Your Apple Photos library is not touched.", locale: locale))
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
    private func cleanupTempShareFile() {
        if let staleURL = shareFileURL {
            try? FileManager.default.removeItem(at: staleURL)
        }
        shareFileURL = nil
    }

    @MainActor
    private func contactSupport() {
        if let mailURL = URL(string: "mailto:\(AppConstants.supportEmail)?subject=CleanRoll%20Support") {
            openURL(mailURL) { accepted in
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
                    "Imported %lld cleaning record(s) and %lld scan session(s).",
                    locale: locale,
                    arguments: [counts.historyInserted, counts.sessionsInserted]
                )
            } catch {
                statusAlertMessage = error.localizedDescription
            }
        case .failure(let error):
            statusAlertMessage = error.localizedDescription
        }
    }

    @MainActor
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
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("100% On-Device Photo Processing", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("CleanRoll computes perceptual hashes (dHash), Apple Vision image feature prints, Laplacian blur scores, and video compression completely inside your iPhone. No photo, video, or thumbnail ever leaves your device.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Two-Step Safety & 30-Day Recovery", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("Swiping or marking duplicates only queues items into your Safe Review Bin. Confirming deletion asks Apple Photos to move items to Recently Deleted, where they remain recoverable for 30 days.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Zero Ads & Zero Analytics SDKs", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("CleanRoll contains zero advertising networks, zero third-party telemetry, and never requires an account.", locale: locale))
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
