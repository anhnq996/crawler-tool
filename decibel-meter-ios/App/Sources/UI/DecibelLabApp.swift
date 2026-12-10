import Observation
import SwiftData
import SwiftUI
import UIKit

@MainActor
@Observable
public final class AppRouter {
    public enum Tab: String, Hashable, CaseIterable {
        case meter
        case monitor
        case history
        case settings
    }

    public var selectedTab: Tab
    public var showSaveSessionSheet: Bool = false
    public var showPaywall: Bool = false
    public var pendingPaywallAfterSheetDismiss: Bool = false
    public var pendingSessionID: UUID? = nil

    public init(initialTab: Tab = .meter) {
        self.selectedTab = initialTab
    }

    public func presentPaywallSafely() {
        if showSaveSessionSheet {
            pendingPaywallAfterSheetDismiss = true
            showSaveSessionSheet = false
        } else {
            showPaywall = true
        }
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme.lowercased() else { return }
        let host = (url.host ?? "").lowercased()
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "meter":
            selectedTab = .meter
        case "monitor":
            selectedTab = .monitor
        case "history":
            selectedTab = .history
        case "settings":
            selectedTab = .settings
        case "paywall":
            presentPaywallSafely()
        case "session":
            if let uuidString = pathComponents.first,
               let id = UUID(uuidString: uuidString) {
                pendingSessionID = id
            }
            selectedTab = .history
        default:
            selectedTab = .meter
        }
    }
}

@main
struct DecibelLabApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = DMStoreManager.shared
    @State private var meterEngine = AudioMeterEngine.shared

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
        case "monitor": initialTab = .monitor
        case "history": initialTab = .history
        case "settings": initialTab = .settings
        default: initialTab = .meter
        }
        _router = State(initialValue: AppRouter(initialTab: initialTab))

        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        }

        DMStoreManager.shared.startListeningForTransactions()
        if enablePro {
            DMStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            DMStoreManager.shared.applyUITestProOverride(false)
        }

        let schema = Schema([NoiseSession.self, NoiseSamplePoint.self])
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
            .environment(meterEngine)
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
    @Environment(DMStoreManager.self) private var storeManager
    @Environment(AudioMeterEngine.self) private var meterEngine

    let shouldSkipOnboarding: Bool
    let shouldSeedDemoData: Bool
    let launchScreenArgument: String?

    @State private var didApplyLaunchSetup = false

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
            syncMeterFromPreferences()
            await startInitialMeterIfReady()
            syncIdleTimer()
            DMSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            syncIdleTimer(isActive: newPhase == .active)
            if newPhase == .active {
                Task { @MainActor in
                    await meterEngine.handleAppBecameActive()
                    await storeManager.refreshEntitlements()
                    DMSyncService.syncAll(
                        preferences: preferences,
                        isPro: storeManager.isPro,
                        modelContext: modelContext
                    )
                }
            }
        }
        .onChange(of: preferences.keepScreenAwake) { _, _ in
            syncIdleTimer()
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            storeManager.refreshLocalizedCopy(locale: preferences.effectiveLocale)
            DMSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: preferences.preferredWeighting) { _, _ in
            syncMeterFromPreferences()
            DMSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: preferences.preferredResponseSpeed) { _, _ in
            syncMeterFromPreferences()
        }
        .onChange(of: preferences.calibrationOffsetDB) { _, _ in
            syncMeterFromPreferences()
        }
        .onChange(of: preferences.monitorThresholdDB) { _, _ in
            syncMeterFromPreferences()
        }
        .onChange(of: preferences.demoScenario) { _, _ in
            syncMeterFromPreferences()
        }
        .onChange(of: storeManager.isPro) { _, newValue in
            meterEngine.monitorAlertsEnabled = newValue
            DMSyncService.syncAll(
                preferences: preferences,
                isPro: newValue,
                modelContext: modelContext
            )
        }
    }

    @MainActor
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
            preferences.isDemoSignalEnabled = true
        }

        guard let screen = launchScreenArgument else { return }
        switch screen {
        case "paywall":
            try? await Task.sleep(for: .milliseconds(450))
            router.showPaywall = true
        default:
            break
        }
    }

    @MainActor
    private func syncMeterFromPreferences() {
        meterEngine.syncFromPreferences(preferences)
        meterEngine.monitorAlertsEnabled = storeManager.canUseRoomMonitorAlerts()
    }

    @MainActor
    private func startInitialMeterIfReady() async {
        guard preferences.hasCompletedOnboarding || shouldSkipOnboarding else { return }
        guard !meterEngine.isRunning else { return }

        if preferences.isDemoSignalEnabled {
            meterEngine.startDemoMode(scenario: preferences.demoScenario)
        } else if meterEngine.authorizationStatus == .authorized {
            await meterEngine.startLiveMeter(preferDemoIfDenied: false)
        }
    }

    @MainActor
    private func syncIdleTimer(isActive: Bool = true) {
        UIApplication.shared.isIdleTimerDisabled = isActive && preferences.keepScreenAwake
    }
}
