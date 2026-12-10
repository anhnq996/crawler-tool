import Observation
import SwiftData
import SwiftUI

@MainActor
@Observable
public final class AppRouter {
    public enum Tab: String, Hashable, CaseIterable {
        case clock
        case timesheets
        case payroll
        case settings
    }

    public var selectedTab: Tab
    public var showClockOutSheet: Bool = false
    public var showNewShiftSheet: Bool = false
    public var showPaywall: Bool = false
    public var pendingPaywallAfterSheetDismiss: Bool = false
    public var pendingShiftID: UUID? = nil

    public init(initialTab: Tab = .clock) {
        self.selectedTab = initialTab
    }

    public func presentPaywallSafely() {
        if showClockOutSheet || showNewShiftSheet {
            pendingPaywallAfterSheetDismiss = true
            showClockOutSheet = false
            showNewShiftSheet = false
        } else {
            showPaywall = true
        }
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme.lowercased() else { return }
        let host = (url.host ?? "").lowercased()
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "clock":
            selectedTab = .clock
        case "timesheets":
            selectedTab = .timesheets
        case "payroll", "jobs":
            selectedTab = .payroll
        case "settings":
            selectedTab = .settings
        case "paywall":
            presentPaywallSafely()
        case "shift":
            if let uuidString = pathComponents.first,
               let id = UUID(uuidString: uuidString) {
                pendingShiftID = id
            }
            selectedTab = .timesheets
        default:
            selectedTab = .clock
        }
    }
}

@main
struct ShiftLedgerApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = SLStoreManager.shared
    @State private var clockManager = TimeClockManager.shared
    @State private var geofenceService = GeofenceReminderService.shared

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
        case "timesheets": initialTab = .timesheets
        case "payroll", "jobs": initialTab = .payroll
        case "settings": initialTab = .settings
        default: initialTab = .clock
        }
        _router = State(initialValue: AppRouter(initialTab: initialTab))

        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        }

        SLStoreManager.shared.startListeningForTransactions()
        if enablePro {
            SLStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            SLStoreManager.shared.applyUITestProOverride(false)
        }

        let schema = Schema([JobProfile.self, WorkShift.self, BreakInterval.self])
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
            .environment(clockManager)
            .environment(geofenceService)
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
    @Environment(SLStoreManager.self) private var storeManager
    @Environment(TimeClockManager.self) private var clockManager
    @Environment(GeofenceReminderService.self) private var geofenceService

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
            clockManager.restoreActiveShift(from: modelContext)
            geofenceService.refreshPermissionStatus()
            await storeManager.loadProducts()
            SLSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                clockManager.restoreActiveShift(from: modelContext)
                geofenceService.refreshPermissionStatus()
                Task { @MainActor in
                    await storeManager.refreshEntitlements()
                    SLSyncService.syncAll(
                        preferences: preferences,
                        isPro: storeManager.isPro,
                        modelContext: modelContext
                    )
                }
            } else if newPhase == .background {
                SLSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    modelContext: modelContext
                )
            }
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            storeManager.refreshLocalizedCopy(locale: preferences.effectiveLocale)
            SLSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: geofenceService.authorizationStatus) { _, _ in
            SLSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: preferences.selectedJobIDString) { _, _ in
            SLSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: preferences.splitOvernightAtMidnight) { _, _ in
            SLSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: storeManager.isPro) { _, newValue in
            SLSyncService.syncAll(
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
}
