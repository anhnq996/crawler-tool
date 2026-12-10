import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(SLStoreManager.self) private var storeManager
    @Environment(TimeClockManager.self) private var clockManager
    @Environment(GeofenceReminderService.self) private var geofenceService

    @Query(sort: [SortDescriptor(\JobProfile.createdAt, order: .forward)])
    private var allJobs: [JobProfile]

    @Query(sort: [SortDescriptor(\WorkShift.clockInAt, order: .reverse)])
    private var allShifts: [WorkShift]

    @State private var shareFileURL: URL? = nil
    @State private var showBackupImporter = false
    @State private var showResetConfirm = false
    @State private var showPrivacySheet = false
    @State private var activeSafariURL: URL? = nil
    @State private var statusAlertMessage: String? = nil

    public init() {}

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack {
            Form {
                Section(L10n.tr("ShiftLedger Pro", locale: locale)) {
                    HStack {
                        Label(
                            storeManager.isPro
                                ? L10n.tr("Pro Unlocked", locale: locale)
                                : L10n.tr("Free Tier (1 Job + Unlimited Clock)", locale: locale),
                            systemImage: storeManager.isPro ? "checkmark.seal.fill" : "briefcase.fill"
                        )
                        .foregroundStyle(storeManager.isPro ? ThemeColors.statusActive : ThemeColors.textPrimary)
                        Spacer()
                        if !storeManager.isPro {
                            Button(L10n.tr("Upgrade", locale: locale)) {
                                router.presentPaywallSafely()
                            }
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.brandPrimary)
                        }
                    }

                    Button {
                        Task { @MainActor in
                            let restored = await storeManager.restorePurchases()
                            SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                            statusAlertMessage = restored
                                ? L10n.tr("Pro purchase restored successfully.", locale: locale)
                                : L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                        }
                    } label: {
                        Label(L10n.tr("Restore Purchases", locale: locale), systemImage: "arrow.clockwise.circle")
                    }
                }

                Section(L10n.tr("Time Clock & Payroll", locale: locale)) {
                    Picker(L10n.tr("Default Currency", locale: locale), selection: $bindablePrefs.defaultCurrencyCode) {
                        ForEach(AppConstants.supportedCurrencies, id: \.self) { code in
                            Text(code).tag(code)
                        }
                    }

                    Toggle(L10n.tr("Split Overnight Shifts at Midnight", locale: locale), isOn: $bindablePrefs.splitOvernightAtMidnight)
                    Toggle(L10n.tr("Show After-Tax Net Estimate", locale: locale), isOn: $bindablePrefs.showNetPayEstimate)
                    Toggle(L10n.tr("Long-Shift & Geofence Reminders", locale: locale), isOn: $bindablePrefs.clockRemindersEnabled)

                    if preferences.clockRemindersEnabled {
                        Stepper(
                            L10n.tr("Long-Shift Alert After %.0fh", locale: locale, arguments: [preferences.longShiftReminderHours]),
                            value: $bindablePrefs.longShiftReminderHours,
                            in: 4...24,
                            step: 1
                        )
                    }

                    Toggle(L10n.tr("Haptic Feedback", locale: locale), isOn: $bindablePrefs.hapticsEnabled)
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

                Section(L10n.tr("Data, Backups & Exports", locale: locale)) {
                    Button {
                        HapticEngine.impact(.light)
                        if clockManager.activeShift?.isDemo == true {
                            clockManager.discardActiveShift(in: modelContext)
                        }
                        let inserted = DemoDataSeeder.seedIfNeeded(
                            into: modelContext,
                            locale: preferences.effectiveLocale,
                            forceReset: true
                        )
                        SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                        statusAlertMessage = L10n.tr("Loaded %lld sample shifts across 2 demo jobs.", locale: locale, arguments: [inserted])
                    } label: {
                        Label(L10n.tr("Load Sample Jobs & Shifts", locale: locale), systemImage: "sparkles")
                    }

                    Button {
                        runProExport {
                            let completed = allShifts.filter(\.isCompleted)
                            return try PayrollExportService.writeCSVFile(
                                jobs: allJobs,
                                shifts: completed,
                                splitOvernightAtMidnight: preferences.splitOvernightAtMidnight,
                                locale: locale
                            )
                        }
                    } label: {
                        Label(L10n.tr("Export All Shifts (CSV)", locale: locale), systemImage: "tablecells")
                    }

                    Button {
                        runProExport {
                            try PayrollExportService.writeJSONFile(jobs: allJobs, shifts: allShifts)
                        }
                    } label: {
                        Label(L10n.tr("Export Lossless JSON Backup", locale: locale), systemImage: "externaldrive.badge.icloud")
                    }

                    Button {
                        showBackupImporter = true
                    } label: {
                        Label(L10n.tr("Restore from JSON Backup", locale: locale), systemImage: "arrow.down.doc")
                    }

                    Button(L10n.tr("Reset All Saved Data", locale: locale), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                Section(L10n.tr("Privacy & Support", locale: locale)) {
                    Button {
                        showPrivacySheet = true
                    } label: {
                        Label(L10n.tr("On-Device Privacy Pledge", locale: locale), systemImage: "lock.shield.fill")
                    }

                    Button {
                        activeSafariURL = AppConstants.privacyPolicyURL
                    } label: {
                        Label(L10n.tr("Online Privacy Policy", locale: locale), systemImage: "safari")
                    }

                    Button {
                        activeSafariURL = AppConstants.appleStandardEULAURL
                    } label: {
                        Label(L10n.tr("Terms of Use (EULA)", locale: locale), systemImage: "doc.text")
                    }

                    Button {
                        activeSafariURL = AppConstants.supportURL
                    } label: {
                        Label(L10n.tr("Help & Support", locale: locale), systemImage: "questionmark.circle")
                    }

                    Button {
                        if let mailURL = URL(string: "mailto:\(AppConstants.supportEmail)") {
                            openURL(mailURL)
                        }
                    } label: {
                        Label(L10n.tr("Contact Support", locale: locale), systemImage: "envelope")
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
                LocalPrivacySheetView()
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
                Text(L10n.tr("This permanently deletes all job profiles, shifts, and break logs from this device.", locale: locale))
            }
            .alert(
                L10n.tr("ShiftLedger", locale: locale),
                isPresented: Binding(
                    get: { statusAlertMessage != nil },
                    set: { if !$0 { statusAlertMessage = nil } }
                )
            ) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(statusAlertMessage ?? "")
            }
        }
    }

    @MainActor
    private func runProExport(_ builder: () throws -> URL) {
        guard storeManager.canExportReports() else {
            router.presentPaywallSafely()
            return
        }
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
    private func handleJSONImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                let decoded = try PayrollExportService.decodeJSONBackup(data)
                let counts = PayrollExportService.restore(decoded, into: modelContext)
                SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                statusAlertMessage = L10n.tr(
                    "Restored %lld new jobs and %lld shifts (duplicates skipped automatically).",
                    locale: locale,
                    arguments: [counts.jobsInserted, counts.shiftsInserted]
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
        clockManager.discardActiveShift(in: modelContext)
        for shift in allShifts where !shift.isDeleted {
            modelContext.delete(shift)
        }
        for job in allJobs where !job.isDeleted {
            modelContext.delete(job)
        }
        try? modelContext.save()
        preferences.selectedJobID = nil
        geofenceService.syncMonitoredRegions(for: [], isPro: false, notificationsEnabled: false)
        SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }
}

struct LocalPrivacySheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("100% Local-First Payroll Ledger", locale: locale))
                        .font(AppTypography.screenTitle)

                    Text(L10n.tr("ShiftLedger stores every job profile, clock-in/out timestamp, break log, and earnings calculation locally on your iPhone using SwiftData. We operate zero servers, zero user accounts, zero ad networks, and zero analytics SDKs.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Optional Location Geofences", locale: locale))
                        .font(AppTypography.sectionHeader)

                    Text(L10n.tr("If you enable work-site arrival/departure reminders, iOS monitors only the circular region around your chosen workplace coordinates locally on your device. No GPS breadcrumbs or location history are ever recorded or transmitted.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .padding(20)
            }
            .navigationTitle(L10n.tr("Privacy", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Close", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }
}
