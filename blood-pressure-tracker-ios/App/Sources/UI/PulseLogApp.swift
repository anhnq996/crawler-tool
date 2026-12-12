import SwiftData
import SwiftUI
import UserNotifications

/// Displays foreground reminder banners while PulseLog is open and routes tapped notifications
/// via `AppRouter` using `userInfo["deepLink"]`.
private final class PulseLogNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    weak var router: AppRouter?

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .badge]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        if let deepLinkString = userInfo["deepLink"] as? String,
           let url = URL(string: deepLinkString) {
            await MainActor.run {
                router?.handleDeepLink(url)
            }
        }
    }
}

@main
struct PulseLogApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = BPStoreManager.shared
    @State private var healthKit = HealthKitSyncService.shared
    private let notificationDelegate: PulseLogNotificationDelegate

    let modelContainer: ModelContainer

    private let launchScreenArgument: String?
    private let shouldSeedDemoData: Bool
    private let shouldSkipOnboarding: Bool

    init() {
        #if DEBUG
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
        #else
        let skipOnboarding = false
        let seedDemoData = false
        let enablePro = false
        let forceFree = false
        let parsedScreen: String? = nil
        #endif

        self.shouldSkipOnboarding = skipOnboarding
        self.shouldSeedDemoData = seedDemoData
        self.launchScreenArgument = parsedScreen

        let initialTab: AppRouter.Tab
        switch parsedScreen {
        case "trends": initialTab = .trends
        case "history": initialTab = .history
        case "settings": initialTab = .settings
        default: initialTab = .dashboard
        }
        let initialRouter = AppRouter(initialTab: initialTab)
        _router = State(initialValue: initialRouter)

        let delegate = PulseLogNotificationDelegate()
        delegate.router = initialRouter
        self.notificationDelegate = delegate
        UNUserNotificationCenter.current().delegate = delegate

        #if DEBUG
        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
            AppPreferences.shared.hasAcknowledgedMedicalDisclaimer = true
        }
        #endif

        BPStoreManager.shared.configureIfNeeded()
        BPStoreManager.shared.startListeningForTransactions()
        #if DEBUG
        if enablePro {
            BPStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            BPStoreManager.shared.applyUITestProOverride(false)
        }
        #endif

        let schema = Schema([BPProfile.self, BPReading.self])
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
            .environment(healthKit)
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
    @Environment(BPStoreManager.self) private var storeManager
    @Environment(HealthKitSyncService.self) private var healthKit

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
            let primary = DemoDataSeeder.ensurePrimaryProfile(
                in: modelContext,
                locale: preferences.effectiveLocale
            )
            if preferences.selectedProfileID == nil {
                preferences.selectedProfileID = primary.id
            }
            await storeManager.loadProducts()
            healthKit.refreshAuthorizationState()
            BPSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                healthKit.refreshAuthorizationState()
                BPSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    modelContext: modelContext
                )
            }
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            storeManager.refreshLocalizedCopy(locale: preferences.effectiveLocale)
            BPSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: preferences.selectedProfileIDString) { _, _ in
            BPSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
    }

    private func applyLaunchConfigurationIfNeeded() async {
        guard !didApplyLaunchSetup else { return }
        didApplyLaunchSetup = true

        if shouldSkipOnboarding {
            preferences.hasCompletedOnboarding = true
            preferences.hasAcknowledgedMedicalDisclaimer = true
        }

        if shouldSeedDemoData {
            DemoDataSeeder.seedIfNeeded(
                into: modelContext,
                locale: preferences.effectiveLocale,
                forceReset: true
            )
            try? modelContext.save()
        }

        guard let screen = launchScreenArgument else { return }
        switch screen {
        case "log":
            try? await Task.sleep(for: .milliseconds(600))
            router.presentLog(mode: .manual)
        case "scan", "scanner":
            try? await Task.sleep(for: .milliseconds(600))
            router.presentLog(mode: .scanner)
        case "paywall":
            try? await Task.sleep(for: .milliseconds(600))
            router.showPaywall = true
        default:
            break
        }
    }
}
