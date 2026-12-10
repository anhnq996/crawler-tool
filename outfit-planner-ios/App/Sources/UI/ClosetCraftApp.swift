import SwiftData
import SwiftUI
import UserNotifications

/// Presents local morning reminder banners while ClosetCraft is in the foreground
/// and routes tapped notifications (`closetcraft://...`) through `AppRouter`.
private final class ClosetNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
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
struct ClosetCraftApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = ClosetStoreManager.shared
    private let notificationDelegate: ClosetNotificationDelegate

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
        case "outfits", "studio": initialTab = .outfits
        case "calendar", "plan", "packing": initialTab = .plan
        case "insights", "settings": initialTab = .insights
        default: initialTab = .closet
        }

        let initialRouter = AppRouter(initialTab: initialTab)
        if parsedScreen == "packing" {
            initialRouter.planSegment = .packing
        } else if parsedScreen == "studio" {
            initialRouter.studioMode = .suggester
        }
        _router = State(initialValue: initialRouter)

        let delegate = ClosetNotificationDelegate()
        delegate.router = initialRouter
        self.notificationDelegate = delegate
        UNUserNotificationCenter.current().delegate = delegate

        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        }

        if enablePro {
            ClosetStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            ClosetStoreManager.shared.applyUITestProOverride(false)
        }

        let schema = Schema([
            ClothingItem.self,
            OutfitCombination.self,
            OutfitLogEntry.self,
            PackingList.self
        ])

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
            .environment(\.locale, preferences.effectiveLocale)
            .modelContainer(modelContainer)
            .onOpenURL { url in
                router.handleDeepLink(url)
            }
        }
    }
}

/// Coordinates initial StoreKit setup, launch arguments, live locale refresh, and foreground sync.
private struct RootContainerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(ClosetStoreManager.self) private var storeManager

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
        .tint(ThemeColors.accentPrimary)
        .task {
            storeManager.startListeningForTransactions()
            await applyLaunchConfigurationIfNeeded()
            await storeManager.loadProducts()
            ClosetSyncService.syncAll(
                modelContext: modelContext,
                preferences: preferences,
                isPro: storeManager.isPro
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task {
                    await storeManager.refreshEntitlements()
                    ClosetSyncService.syncAll(
                        modelContext: modelContext,
                        preferences: preferences,
                        isPro: storeManager.isPro
                    )
                }
            }
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            storeManager.refreshLocalizedCopy(locale: preferences.effectiveLocale)
            ClosetSyncService.syncAll(
                modelContext: modelContext,
                preferences: preferences,
                isPro: storeManager.isPro
            )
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
                in: modelContext,
                imageStorage: .shared,
                currencyCode: preferences.currencyCode,
                locale: preferences.effectiveLocale
            )
            try? modelContext.save()
        }

        guard let screen = launchScreenArgument else { return }
        switch screen {
        case "paywall":
            try? await Task.sleep(for: .milliseconds(500))
            router.activeSheet = .paywall
        case "settings":
            try? await Task.sleep(for: .milliseconds(500))
            router.activeSheet = .settings
        case "add":
            try? await Task.sleep(for: .milliseconds(500))
            router.activeSheet = .addGarment
        default:
            break
        }
    }
}
