import SwiftData
import SwiftUI
import UserNotifications

/// Handles foreground notification presentation (so local renewal and trial alerts
/// appear as banners while SubWard is open) and routes tapped notifications via AppRouter.
private final class SubWardNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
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
struct SubscriptionTrackerApp: App {
    @Environment(\.scenePhase) private var scenePhase

    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var revenueCat = RevenueCatManager.shared
    private let notificationDelegate: SubWardNotificationDelegate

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
        let parsedScreen: String? = nil
        #endif

        self.shouldSkipOnboarding = skipOnboarding
        self.shouldSeedDemoData = seedDemoData
        self.launchScreenArgument = parsedScreen

        // Set initial Tab synchronously before MainTabView mounts (required on iOS 26 TabView)
        let initialTab: AppRouter.Tab
        #if DEBUG
        switch parsedScreen {
        case "calendar": initialTab = .calendar
        case "insights": initialTab = .insights
        case "settings": initialTab = .settings
        default: initialTab = .radar
        }
        #else
        initialTab = .radar
        #endif
        let initialRouter = AppRouter(initialTab: initialTab)
        _router = State(initialValue: initialRouter)

        let delegate = SubWardNotificationDelegate()
        delegate.router = initialRouter
        self.notificationDelegate = delegate
        UNUserNotificationCenter.current().delegate = delegate

        #if DEBUG
        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        }
        if seedDemoData,
           let localeCurrency = Locale.current.currency?.identifier.uppercased(),
           CurrencyConverter.currencyInfo(for: localeCurrency) != nil {
            AppPreferences.shared.baseCurrencyCode = localeCurrency
        }
        #endif

        // Configure RevenueCat safely (strict placeholder guard lives inside RevenueCatManager)
        RevenueCatManager.shared.configureIfNeeded()
        #if DEBUG
        if enablePro {
            RevenueCatManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            RevenueCatManager.shared.applyUITestProOverride(false)
        }
        #endif

        do {
            let schema = Schema([SubscriptionItem.self])
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            self.modelContainer = try ModelContainer(for: schema, configurations: [config])
        } catch {
            // Safe in-memory fallback so the app never crashes on corrupted local store
            let schema = Schema([SubscriptionItem.self])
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
            .environment(revenueCat)
            .environment(\.locale, preferences.effectiveLocale)
            .modelContainer(modelContainer)
            .onOpenURL { url in
                router.handleDeepLink(url)
            }
        }
    }
}

/// Bridges SwiftData ModelContext with launch arguments, onboarding state, and foreground sync.
private struct RootContainerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(RevenueCatManager.self) private var revenueCat

    @Query(sort: \SubscriptionItem.nextRenewalDate) private var items: [SubscriptionItem]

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
            await revenueCat.loadOfferings()
            let currentItems = (try? modelContext.fetch(FetchDescriptor<SubscriptionItem>())) ?? items
            SubWardSyncService.syncAll(
                items: currentItems,
                preferences: preferences,
                isPro: revenueCat.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                SubWardSyncService.syncAll(
                    items: items,
                    preferences: preferences,
                    isPro: revenueCat.isPro,
                    modelContext: modelContext
                )
            }
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            revenueCat.refreshLocalizedCopy()
            SubWardSyncService.syncAll(
                items: items,
                preferences: preferences,
                isPro: revenueCat.isPro,
                modelContext: modelContext
            )
        }
    }

    private func applyLaunchConfigurationIfNeeded() async {
        #if DEBUG
        guard !didApplyLaunchSetup else { return }
        didApplyLaunchSetup = true

        if shouldSkipOnboarding {
            preferences.hasCompletedOnboarding = true
        }

        if shouldSeedDemoData {
            DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale, forceReset: true)
            try? modelContext.save()
        }

        guard let screen = launchScreenArgument else { return }
        switch screen {
        case "scanner":
            try? await Task.sleep(for: .milliseconds(800))
            router.quickAddInitialMode = .scanner
            router.activeSheet = .quickAdd(.scanner)
        case "cancel":
            try? await Task.sleep(for: .milliseconds(800))
            let descriptor = FetchDescriptor<SubscriptionItem>(
                sortBy: [SortDescriptor(\.nextRenewalDate)]
            )
            if let fetched = try? modelContext.fetch(descriptor) {
                let target = fetched.first(where: { $0.status == .trial }) ?? fetched.first
                if let id = target?.id {
                    router.activeSheet = .cancel(id)
                }
            }
        case "paywall":
            try? await Task.sleep(for: .milliseconds(800))
            router.activeSheet = .paywall
        default:
            break
        }
        #endif
    }
}
