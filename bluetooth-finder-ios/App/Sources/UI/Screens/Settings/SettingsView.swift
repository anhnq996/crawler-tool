import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct SettingsView: View {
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

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack {
            Form {
                Section(L10n.tr("Membership")) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(storeManager.isPro ? L10n.tr("SignalPing Pro Active") : L10n.tr("Free Plan (Unlimited Radar · %d Devices)", AppConstants.freeDeviceLimit))
                                .font(AppTypography.sectionHeader)
                            Text(storeManager.isPro
                                 ? L10n.tr("All Pro features unlocked via Apple StoreKit 2.")
                                 : L10n.tr("Live scanning & distance meter stay free forever. Upgrade once for unlimited devices, full pin history & widgets."))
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
                            SignalPingSyncService.syncAll(
                                preferences: preferences,
                                isPro: storeManager.isPro,
                                nearbyCount: activeNearbyCount,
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

                Section(L10n.tr("Scanner & Feedback")) {
                    Picker(L10n.tr("Distance Units"), selection: $bindablePrefs.distanceUnit) {
                        ForEach(DistanceUnit.allCases) { unit in
                            Text(unit.localizedTitle).tag(unit)
                        }
                    }

                    Toggle(L10n.tr("Geiger Sonar Audio"), isOn: $bindablePrefs.geigerAudioEnabled)
                    Toggle(L10n.tr("Haptic Feedback"), isOn: $bindablePrefs.hapticsEnabled)
                    Toggle(L10n.tr("Keep Screen Awake While Finding"), isOn: $bindablePrefs.keepScreenAwake)
                    Toggle(L10n.tr("Interactive Demo Radar Mode"), isOn: $bindablePrefs.isDemoModeEnabled)
                }

                Section(L10n.tr("Language")) {
                    Picker(L10n.tr("App Language"), selection: $bindablePrefs.selectedLanguageCode) {
                        ForEach(AppLanguages.all) { option in
                            Text("\(option.flag) \(option.nativeName)").tag(option.code)
                        }
                    }
                }

                Section(L10n.tr("Devices & Backup")) {
                    Button(L10n.tr("Load Demo Saved Devices & Pins")) {
                        let inserted = DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                        SignalPingSyncService.syncAll(
                            preferences: preferences,
                            isPro: storeManager.isPro,
                            nearbyCount: activeNearbyCount,
                            modelContext: modelContext
                        )
                        statusAlertMessage = inserted > 0
                            ? L10n.tr("Demo devices and Last-Seen map pins loaded.")
                            : L10n.tr("Demo devices are already present.")
                    }

                    Button(L10n.tr("Export Saved Devices (CSV)")) {
                        do {
                            shareFileURL = try BLEBackupService.writeTemporaryCSV(devices: devices)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Export JSON Backup")) {
                        do {
                            shareFileURL = try BLEBackupService.writeTemporaryJSON(devices: devices, sightings: sightings)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Import JSON Backup")) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Reset All Saved Data"), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                Section(L10n.tr("Privacy & Support")) {
                    Button(L10n.tr("Local-Only Privacy Policy")) {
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
            .alert(L10n.tr("Reset All Saved Data?"), isPresented: $showResetConfirm) {
                Button(L10n.tr("Reset"), role: .destructive) {
                    deleteAllSavedData()
                }
                Button(L10n.tr("Cancel"), role: .cancel) {}
            } message: {
                Text(L10n.tr("This removes all saved devices, map pins, and sighting history from this device."))
            }
            .alert(L10n.tr("SignalPing"), isPresented: Binding(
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
                let decoded = try BLEBackupService.decodeJSONBackup(data)
                let counts = BLEBackupService.restore(decoded, into: modelContext)
                SignalPingSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    nearbyCount: activeNearbyCount,
                    modelContext: modelContext
                )
                statusAlertMessage = L10n.tr(
                    "Imported %d device(s) and %d sighting(s).",
                    counts.devicesInserted,
                    counts.sightingsInserted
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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("Zero-Server Offline BLE Architecture"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("SignalPing scans nearby Bluetooth Low Energy devices directly on your iPhone. All saved devices, TX power calibrations, sighting records, and optional Last-Seen Map Pins remain stored exclusively in SwiftData on your device."))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Bluetooth Without Location Permission"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("CoreBluetooth scanning never requests or uses your GPS location. Location permission is requested only if you explicitly tap Drop Pin to save a map coordinate for a lost device."))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Zero Ads & Zero Tracking"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("SignalPing contains no advertising SDKs, no analytics trackers, and never uploads Bluetooth scan data or location coordinates."))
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
