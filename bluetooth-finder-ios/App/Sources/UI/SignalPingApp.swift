import Observation
import SwiftData
import SwiftUI
import UIKit

public struct FinderSheetTarget: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let peripheralUUID: UUID
    public let fallbackName: String
    public let fallbackCategory: BLEDeviceCategory
    public let fallbackManufacturer: String
    public let txPowerCalibration: Int
    public let isSimulated: Bool

    public init(
        peripheralUUID: UUID,
        fallbackName: String,
        fallbackCategory: BLEDeviceCategory = .generic,
        fallbackManufacturer: String = "",
        txPowerCalibration: Int = AppConstants.defaultTxPowerDBM,
        isSimulated: Bool = false
    ) {
        self.id = peripheralUUID
        self.peripheralUUID = peripheralUUID
        self.fallbackName = fallbackName
        self.fallbackCategory = fallbackCategory
        self.fallbackManufacturer = fallbackManufacturer
        self.txPowerCalibration = txPowerCalibration
        self.isSimulated = isSimulated
    }
}

@MainActor
@Observable
public final class AppRouter {
    public enum Tab: Hashable {
        case radar
        case saved
        case inspector
        case settings
    }

    public var selectedTab: Tab
    public var presentedFinderTarget: FinderSheetTarget? = nil
    public var showPaywall: Bool = false
    public var pendingPaywallAfterSheetDismiss: Bool = false
    public var pendingTargetDeviceID: UUID? = nil

    public init(initialTab: Tab = .radar) {
        self.selectedTab = initialTab
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme else { return }
        let host = (url.host ?? "").lowercased()
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "radar":
            selectedTab = .radar
        case "saved":
            selectedTab = .saved
        case "inspector":
            selectedTab = .inspector
        case "paywall":
            showPaywall = true
        case "device":
            if let uuidString = pathComponents.first,
               let id = UUID(uuidString: uuidString) {
                pendingTargetDeviceID = id
            }
            selectedTab = .saved
        default:
            selectedTab = .radar
        }
    }
}

@main
struct SignalPingApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = BLEStoreManager.shared
    @State private var bleScanner = BLEScannerService.shared
    @State private var simulatedScanner = SimulatedBLEScanner.shared
    @State private var feedbackEngine = ProximityFeedbackEngine.shared
    @State private var locationPinService = LocationPinService.shared

    let modelContainer: ModelContainer

    private let launchScreenArgument: String?
    private let shouldSeedDemoData: Bool
    private let shouldSkipOnboarding: Bool

    init() {
        let args = ProcessInfo.processInfo.arguments
        let skipOnboarding = args.contains("-uitest-skip-onboarding")
        let seedDemoData = args.contains("-uitest-demo-data")
        let enablePro = args.contains("-uitest-pro")
        let forceFree = args.contains("-uitest-free")

        let parsedScreen: String?
        if let idx = args.firstIndex(of: "-uitest-screen"), idx + 1 < args.count {
            parsedScreen = args[idx + 1].lowercased()
        } else {
            parsedScreen = nil
        }

        self.shouldSkipOnboarding = skipOnboarding
        self.shouldSeedDemoData = seedDemoData
        self.launchScreenArgument = parsedScreen

        let initialTab: AppRouter.Tab
        switch parsedScreen {
        case "saved": initialTab = .saved
        case "inspector": initialTab = .inspector
        case "settings": initialTab = .settings
        default: initialTab = .radar
        }
        _router = State(initialValue: AppRouter(initialTab: initialTab))

        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        }
        if seedDemoData {
            AppPreferences.shared.isDemoModeEnabled = true
        }

        BLEStoreManager.shared.startListeningForTransactions()
        if enablePro {
            BLEStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            BLEStoreManager.shared.applyUITestProOverride(false)
        }

        let schema = Schema([SavedBLEDevice.self, SightingRecord.self])
        do {
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            self.modelContainer = try ModelContainer(for: schema, configurations: [config])
        } catch {
            let fallbackConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            self.modelContainer = try! ModelContainer(for: schema, configurations: [fallbackConfig])
        }
    }

    var body: some Scene {
        WindowGroup {
            RootContainerView(
                shouldSkipOnboarding: shouldSkipOnboarding,
                shouldSeedDemoData: shouldSeedDemoData,
                launchScreenArgument: launchScreenArgument
            )
            .environment(preferences)
            .environment(router)
            .environment(storeManager)
            .environment(bleScanner)
            .environment(simulatedScanner)
            .environment(feedbackEngine)
            .environment(locationPinService)
            .environment(\.locale, preferences.effectiveLocale)
            .modelContainer(modelContainer)
            .onOpenURL { url in
                router.handleDeepLink(url)
            }
        }
    }
}

private struct RootContainerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(BLEStoreManager.self) private var storeManager
    @Environment(BLEScannerService.self) private var bleScanner
    @Environment(SimulatedBLEScanner.self) private var simulatedScanner
    @Environment(ProximityFeedbackEngine.self) private var feedbackEngine

    let shouldSkipOnboarding: Bool
    let shouldSeedDemoData: Bool
    let launchScreenArgument: String?

    @State private var didApplyLaunchSetup = false

    private var activeNearbyCount: Int {
        preferences.isDemoModeEnabled
            ? simulatedScanner.discoveredDevices.count
            : bleScanner.discoveredDevices.count
    }

    var body: some View {
        Group {
            if preferences.hasCompletedOnboarding || shouldSkipOnboarding {
                MainTabView()
            } else {
                OnboardingFlowView()
            }
        }
        .tint(ThemeColors.brandPrimary)
        .task {
            await applyLaunchConfigurationIfNeeded()
            await storeManager.loadProducts()
            syncIdleTimer()
            if preferences.isDemoModeEnabled {
                simulatedScanner.start()
            }
            SignalPingSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                nearbyCount: activeNearbyCount,
                modelContext: modelContext
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            syncIdleTimer(isActive: newPhase == .active)
            if newPhase == .active {
                if preferences.isDemoModeEnabled {
                    simulatedScanner.start()
                }
                SignalPingSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    nearbyCount: activeNearbyCount,
                    modelContext: modelContext
                )
            } else {
                feedbackEngine.stop()
            }
        }
        .onChange(of: preferences.keepScreenAwake) { _, _ in
            syncIdleTimer()
        }
        .onChange(of: preferences.isDemoModeEnabled) { _, demoOn in
            if demoOn {
                bleScanner.stopScanning()
                simulatedScanner.start()
            } else {
                simulatedScanner.stop()
            }
            SignalPingSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                nearbyCount: activeNearbyCount,
                modelContext: modelContext
            )
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            storeManager.refreshLocalizedCopy(locale: preferences.effectiveLocale)
            bleScanner.refreshLocalizedMessages(locale: preferences.effectiveLocale)
            SignalPingSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                nearbyCount: activeNearbyCount,
                modelContext: modelContext
            )
        }
        .onChange(of: preferences.useMetricUnits) { _, _ in
            SignalPingSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                nearbyCount: activeNearbyCount,
                modelContext: modelContext
            )
        }
        .onChange(of: preferences.pinnedDeviceIDString) { _, _ in
            SignalPingSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                nearbyCount: activeNearbyCount,
                modelContext: modelContext
            )
        }
        .onChange(of: router.pendingTargetDeviceID) { _, newID in
            guard let newID else { return }
            router.pendingTargetDeviceID = nil
            openDeviceFinder(forSavedDeviceID: newID)
        }
    }

    private func applyLaunchConfigurationIfNeeded() async {
        guard !didApplyLaunchSetup else { return }
        didApplyLaunchSetup = true

        if shouldSkipOnboarding {
            preferences.hasCompletedOnboarding = true
        }

        if shouldSeedDemoData {
            DemoDataSeeder.seedIfNeeded(
                into: modelContext,
                locale: preferences.effectiveLocale,
                forceReset: true
            )
            preferences.isDemoModeEnabled = true
            simulatedScanner.start()
        }

        guard let screen = launchScreenArgument else { return }
        if screen == "paywall" {
            try? await Task.sleep(for: .milliseconds(500))
            router.showPaywall = true
        }
    }

    private func openDeviceFinder(forSavedDeviceID id: UUID) {
        let descriptor = FetchDescriptor<SavedBLEDevice>()
        let devices = (try? modelContext.fetch(descriptor)) ?? []
        guard let saved = devices.first(where: { $0.id == id }) else { return }

        preferences.pinnedDeviceID = saved.id
        if saved.isSimulated {
            preferences.isDemoModeEnabled = true
            simulatedScanner.start()
        }

        let targetUUID = saved.peripheralUUID ?? saved.id
        router.presentedFinderTarget = FinderSheetTarget(
            peripheralUUID: targetUUID,
            fallbackName: saved.name,
            fallbackCategory: saved.category,
            fallbackManufacturer: saved.manufacturerName,
            txPowerCalibration: saved.txPowerCalibration,
            isSimulated: saved.isSimulated
        )
    }

    private func syncIdleTimer(isActive: Bool = true) {
        UIApplication.shared.isIdleTimerDisabled = isActive && preferences.keepScreenAwake
    }
}
