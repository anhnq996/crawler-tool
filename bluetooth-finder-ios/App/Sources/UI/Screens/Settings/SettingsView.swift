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
    @Environment(BLEStoreManager.self) private var storeManager
    @Environment(BLEScannerService.self) private var bleScanner
    @Environment(SimulatedBLEScanner.self) private var simulatedScanner

    @Query(sort: [SortDescriptor(\SavedBLEDevice.sortOrder), SortDescriptor(\SavedBLEDevice.createdAt)])
    private var devices: [SavedBLEDevice]

    @Query(sort: [SortDescriptor(\SightingRecord.recordedAt, order: .reverse)])
    private var sightings: [SightingRecord]

    @State private var shareFileURL: URL? = nil
    @State private var activeSafariURL: URL? = nil
    @State private var showBackupImporter = false
    @State private var showPrivacySheet = false
    @State private var showResetConfirm = false
    @State private var statusAlertMessage: String? = nil

    public init() {}

    private var activeNearbyCount: Int {
        preferences.isDemoModeEnabled
            ? simulatedScanner.discoveredDevices.count
            : bleScanner.discoveredDevices.count
    }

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
                                    ? L10n.tr("SignalPing Pro Active", locale: locale)
                                    : L10n.tr("Free Plan (Unlimited Radar · %d Devices)", locale: locale, arguments: [AppConstants.freeDeviceLimit])
                            )
                            .font(AppTypography.sectionHeader)
                            Text(
                                storeManager.isPro
                                    ? L10n.tr("All Pro features unlocked via Apple StoreKit 2.", locale: locale)
                                    : L10n.tr("Live scanning & distance meter stay free forever. Upgrade once for unlimited devices, full pin history & widgets.", locale: locale)
                            )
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
                        Task { @MainActor in
                            let restored = await storeManager.restorePurchases()
                            SignalPingSyncService.syncAll(
                                preferences: preferences,
                                isPro: storeManager.isPro,
                                nearbyCount: activeNearbyCount,
                                modelContext: modelContext
                            )
                            if restored {
                                HapticEngine.success()
                                statusAlertMessage = L10n.tr("Pro purchase restored successfully.", locale: locale)
                            } else {
                                statusAlertMessage = L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                            }
                        }
                    }

                    Button(L10n.tr("Manage Apple Subscriptions", locale: locale)) {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    }
                }

                Section(L10n.tr("Scanner & Feedback", locale: locale)) {
                    Picker(L10n.tr("Distance Units", locale: locale), selection: $bindablePrefs.distanceUnit) {
                        ForEach(DistanceUnit.allCases) { unit in
                            Text(unit.localizedTitle(locale: locale)).tag(unit)
                        }
                    }

                    Toggle(L10n.tr("Geiger Sonar Audio", locale: locale), isOn: $bindablePrefs.geigerAudioEnabled)
                    Toggle(L10n.tr("Haptic Feedback", locale: locale), isOn: $bindablePrefs.hapticsEnabled)
                    Toggle(L10n.tr("Keep Screen Awake While Finding", locale: locale), isOn: $bindablePrefs.keepScreenAwake)
                    Toggle(L10n.tr("Interactive Demo Radar Mode", locale: locale), isOn: $bindablePrefs.isDemoModeEnabled)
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

                Section(L10n.tr("Devices & Backup", locale: locale)) {
                    Button(L10n.tr("Load Demo Saved Devices & Pins", locale: locale)) {
                        HapticEngine.impact(.light)
                        let inserted = DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                        SignalPingSyncService.syncAll(
                            preferences: preferences,
                            isPro: storeManager.isPro,
                            nearbyCount: activeNearbyCount,
                            modelContext: modelContext
                        )
                        statusAlertMessage = inserted > 0
                            ? L10n.tr("Demo devices and Last-Seen map pins loaded.", locale: locale)
                            : L10n.tr("Demo devices are already present.", locale: locale)
                    }

                    Button(L10n.tr("Export Saved Devices (CSV)", locale: locale)) {
                        HapticEngine.impact(.light)
                        runExport {
                            try BLEBackupService.writeTemporaryCSV(devices: devices)
                        }
                    }

                    Button(L10n.tr("Export JSON Backup", locale: locale)) {
                        HapticEngine.impact(.light)
                        runExport {
                            try BLEBackupService.writeTemporaryJSON(devices: devices, sightings: sightings)
                        }
                    }

                    Button(L10n.tr("Import JSON Backup", locale: locale)) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Reset All Saved Data", locale: locale), role: .destructive) {
                        HapticEngine.warning()
                        showResetConfirm = true
                    }
                }

                Section(L10n.tr("Privacy & Support", locale: locale)) {
                    Button(L10n.tr("Local-Only Privacy Policy", locale: locale)) {
                        showPrivacySheet = true
                    }

                    Button(L10n.tr("Privacy Policy", locale: locale)) {
                        activeSafariURL = AppConstants.privacyPolicyURL
                    }

                    Button(L10n.tr("Terms of Use (EULA)", locale: locale)) {
                        activeSafariURL = AppConstants.appleStandardEULAURL
                    }

                    Button(L10n.tr("Support", locale: locale)) {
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
                            .foregroundStyle(ThemeColors.textSecondary)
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
            .alert(L10n.tr("Reset All Saved Data?", locale: locale), isPresented: $showResetConfirm) {
                Button(L10n.tr("Reset", locale: locale), role: .destructive) {
                    deleteAllSavedData()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This removes all saved devices, map pins, and sighting history from this device.", locale: locale))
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
        if let mailURL = URL(string: "mailto:\(AppConstants.supportEmail)?subject=SignalPing%20Support") {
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

    private func handleJSONImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                let decoded = try BLEBackupService.decodeJSONBackup(data)
                let counts = BLEBackupService.restore(decoded, into: modelContext)
                SignalPingSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    nearbyCount: activeNearbyCount,
                    modelContext: modelContext
                )
                HapticEngine.success()
                statusAlertMessage = L10n.tr(
                    "Imported %d device(s) and %d sighting(s).",
                    locale: locale,
                    arguments: [counts.devicesInserted, counts.sightingsInserted]
                )
            } catch {
                statusAlertMessage = error.localizedDescription
            }
        case .failure(let error):
            statusAlertMessage = error.localizedDescription
        }
    }

    private func deleteAllSavedData() {
        let freshDevices = (try? modelContext.fetch(FetchDescriptor<SavedBLEDevice>())) ?? []
        let freshSightings = (try? modelContext.fetch(FetchDescriptor<SightingRecord>())) ?? []
        for device in freshDevices {
            modelContext.delete(device)
        }
        for sighting in freshSightings {
            modelContext.delete(sighting)
        }
        try? modelContext.save()
        preferences.pinnedDeviceID = nil
        SignalPingSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            nearbyCount: activeNearbyCount,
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
                    Text(L10n.tr("Zero-Server Offline BLE Architecture", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("SignalPing scans nearby Bluetooth Low Energy devices directly on your iPhone. All saved devices, TX power calibrations, sighting records, and optional Last-Seen Map Pins remain stored exclusively in SwiftData on your device.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Bluetooth Without Location Permission", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("CoreBluetooth scanning never requests or uses your GPS location. Location permission is requested only if you explicitly tap Drop Pin to save a map coordinate for a lost device.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Zero Ads & Zero Tracking", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("SignalPing contains no advertising SDKs, no analytics trackers, and never uploads Bluetooth scan data or location coordinates.", locale: locale))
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
