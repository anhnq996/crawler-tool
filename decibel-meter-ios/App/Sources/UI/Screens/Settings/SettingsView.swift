import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

public struct SettingsView: View {
    private enum ActiveModal: Identifiable {
        case shareFile(ShareableFileItem)
        case privacySheet
        case safari(URL)

        var id: String {
            switch self {
            case .shareFile(let item): return "share-\(item.id.uuidString)"
            case .privacySheet: return "privacy-sheet"
            case .safari(let url): return "safari-\(url.absoluteString)"
            }
        }
    }

    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(DMStoreManager.self) private var storeManager
    @Environment(AudioMeterEngine.self) private var meterEngine

    @Query(sort: \NoiseSession.startedAt, order: .reverse)
    private var sessions: [NoiseSession]

    @State private var activeModal: ActiveModal? = nil
    @State private var pendingShareFileURL: URL? = nil
    @State private var showBackupImporter = false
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
                                    ? L10n.tr("DecibelLab Pro Active", locale: locale)
                                    : L10n.tr("Free Plan (5 Saved Sessions + Unlimited Live Meter)", locale: locale)
                            )
                            .font(AppTypography.sectionHeader)

                            Text(
                                storeManager.isPro
                                    ? L10n.tr("All Pro features unlocked via Apple StoreKit 2.", locale: locale)
                                    : L10n.tr("Live metering and calibration stay free forever with 0 ads. Upgrade once for unlimited saves, alerts & PDF reports.", locale: locale)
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
                            DMSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                            statusAlertMessage = restored
                                ? L10n.tr("Pro purchase restored successfully.", locale: locale)
                                : L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                        }
                    }

                    Button(L10n.tr("Manage Apple Subscriptions", locale: locale)) {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    }
                }

                Section {
                    Picker(L10n.tr("Frequency Weighting", locale: locale), selection: $bindablePrefs.preferredWeighting) {
                        ForEach(FrequencyWeighting.allCases) { item in
                            Text(item.localizedTitle(locale: locale)).tag(item)
                        }
                    }

                    Picker(L10n.tr("Time Response", locale: locale), selection: $bindablePrefs.preferredResponseSpeed) {
                        ForEach(MeterResponseSpeed.allCases) { speed in
                            Text(speed.localizedTitle(locale: locale)).tag(speed)
                        }
                    }

                    Picker(L10n.tr("Dosimeter Standard", locale: locale), selection: $bindablePrefs.dosimeterStandard) {
                        ForEach(DosimeterStandard.allCases) { standard in
                            Text(standard.localizedTitle(locale: locale)).tag(standard)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(L10n.tr("Microphone Calibration", locale: locale))
                            Spacer()
                            Text(String(format: "%+.1f dB", preferences.calibrationOffsetDB))
                                .font(AppTypography.monoDigit)
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                        Slider(
                            value: $bindablePrefs.calibrationOffsetDB,
                            in: AppConstants.minCalibrationOffsetDB...AppConstants.maxCalibrationOffsetDB,
                            step: 0.5
                        ) {
                            Text(L10n.tr("Microphone Calibration", locale: locale))
                        }
                        if abs(preferences.calibrationOffsetDB) >= 0.05 {
                            Button(L10n.tr("Reset to 0.0 dB", locale: locale)) {
                                preferences.resetCalibration()
                            }
                            .font(AppTypography.captionBold)
                        }
                    }

                    Toggle(L10n.tr("Keep Screen Awake", locale: locale), isOn: $bindablePrefs.keepScreenAwake)
                    Toggle(L10n.tr("Haptic Feedback", locale: locale), isOn: $bindablePrefs.hapticsEnabled)

                    Toggle(L10n.tr("Demo Audio Signal (Simulator Mode)", locale: locale), isOn: $bindablePrefs.isDemoSignalEnabled)
                        .onChange(of: preferences.isDemoSignalEnabled) { _, enabled in
                            if enabled {
                                meterEngine.startDemoMode(scenario: preferences.demoScenario)
                            } else {
                                Task { @MainActor in
                                    await meterEngine.startLiveMeter(preferDemoIfDenied: false)
                                }
                            }
                        }

                    if preferences.isDemoSignalEnabled {
                        Picker(L10n.tr("Demo Signal Scenario", locale: locale), selection: $bindablePrefs.demoScenario) {
                            ForEach(DemoSignalScenario.allCases) { scenario in
                                Text(scenario.localizedTitle(locale: locale)).tag(scenario)
                            }
                        }
                    }
                } header: {
                    Text(L10n.tr("Meter & Calibration", locale: locale))
                } footer: {
                    Text(L10n.tr("iPhone microphone readings are indicative estimates only — not a certified Type 1 or Type 2 sound level meter, an official NIOSH/OSHA occupational safety compliance instrument, or a medical hearing device.", locale: locale))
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

                Section(L10n.tr("Sessions & Backup", locale: locale)) {
                    Button(L10n.tr("Load Sample Noise Sessions", locale: locale)) {
                        let inserted = DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                        DMSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                        statusAlertMessage = inserted > 0
                            ? L10n.tr("Loaded %lld sample noise sessions.", locale: locale, arguments: [inserted])
                            : L10n.tr("Sample noise sessions are already present.", locale: locale)
                    }

                    Button(L10n.tr("Export Summary PDF Report", locale: locale)) {
                        runProExport {
                            try NoiseReportPDFService.writeSummaryPDFFile(
                                sessions: sessions,
                                rangeTitle: L10n.tr("All Recorded Sessions", locale: locale),
                                locale: locale
                            )
                        }
                    }

                    Button(L10n.tr("Export Sessions (CSV)", locale: locale)) {
                        runProExport {
                            try NoiseReportPDFService.writeCSVFile(sessions: sessions, locale: locale)
                        }
                    }

                    Button(L10n.tr("Export JSON Backup", locale: locale)) {
                        runProExport {
                            guard !sessions.isEmpty else {
                                throw NoiseExportError.noSessionsToExport
                            }
                            return try NoiseReportPDFService.writeJSONFile(sessions: sessions)
                        }
                    }

                    Button(L10n.tr("Import JSON Backup", locale: locale)) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Reset All Saved Data", locale: locale), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                Section(L10n.tr("Privacy & Support", locale: locale)) {
                    Button {
                        activeModal = .privacySheet
                    } label: {
                        Label(L10n.tr("Local Acoustic Privacy Policy", locale: locale), systemImage: "lock.shield.fill")
                    }

                    Button {
                        activeModal = .safari(AppConstants.privacyPolicyURL)
                    } label: {
                        Label(L10n.tr("Privacy Policy (Online)", locale: locale), systemImage: "hand.raised.fill")
                    }

                    Button {
                        activeModal = .safari(AppConstants.supportURL)
                    } label: {
                        Label(L10n.tr("Help & Support", locale: locale), systemImage: "questionmark.circle")
                    }

                    Button {
                        contactSupport()
                    } label: {
                        Label(L10n.tr("Contact Support", locale: locale), systemImage: "envelope")
                    }

                    Button {
                        activeModal = .safari(AppConstants.appleStandardEULAURL)
                    } label: {
                        Label(L10n.tr("Terms of Use (EULA)", locale: locale), systemImage: "doc.text")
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
            .sheet(item: $activeModal, onDismiss: cleanupTempShareFile) { modal in
                switch modal {
                case .shareFile(let item):
                    ShareSheet(items: [item.url])
                case .privacySheet:
                    LocalPrivacySheetView()
                case .safari(let url):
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
                Text(L10n.tr("This removes all saved sound sessions and sample timelines from this device.", locale: locale))
            }
            .alert(L10n.tr("DecibelLab", locale: locale), isPresented: Binding(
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
    private func runProExport(_ builder: () throws -> URL) {
        guard storeManager.canExportReports() else {
            router.showPaywall = true
            return
        }
        cleanupTempShareFile()
        do {
            let url = try builder()
            pendingShareFileURL = url
            activeModal = .shareFile(ShareableFileItem(url: url))
        } catch {
            statusAlertMessage = error.localizedDescription
        }
    }

    @MainActor
    private func contactSupport() {
        if let url = URL(string: "mailto:\(AppConstants.supportEmail)?subject=DecibelLab%20Support") {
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
        if let staleURL = pendingShareFileURL {
            try? FileManager.default.removeItem(at: staleURL)
        }
        pendingShareFileURL = nil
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
                let decoded = try NoiseReportPDFService.decodeJSONBackup(data)
                let counts = NoiseReportPDFService.restore(decoded, into: modelContext)
                DMSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                statusAlertMessage = L10n.tr(
                    "Imported %lld session(s) and %lld sample point(s).",
                    locale: locale,
                    arguments: [counts.sessionsInserted, counts.samplesInserted]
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
        meterEngine.cancelRecordingSession()
        meterEngine.resetLiveStats()
        let freshSessions = (try? modelContext.fetch(FetchDescriptor<NoiseSession>())) ?? []
        for session in freshSessions {
            modelContext.delete(session)
        }
        try? modelContext.save()
        DMSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }
}
