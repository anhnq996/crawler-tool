import Observation
import SwiftData
import SwiftUI

@MainActor
@Observable
public final class AppRouter {
    public enum Tab: Hashable {
        case dashboard
        case clean
        case swipe
        case settings
    }

    public var selectedTab: Tab
    public var selectedCleanCategory: CleanerCategory = .exactDuplicates
    public var showReviewBin: Bool = false
    public var showPaywall: Bool = false
    public var pendingPaywallAfterReviewBinDismiss: Bool = false
    public var pendingPaywallAfterDetailDismiss: Bool = false

    public init(initialTab: Tab = .dashboard) {
        self.selectedTab = initialTab
    }

    public func openSmartClean(category: CleanerCategory) {
        selectedCleanCategory = category
        selectedTab = .clean
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme else { return }
        let host = (url.host ?? "").lowercased()

        switch host {
        case "dashboard":
            selectedTab = .dashboard
        case "clean":
            selectedTab = .clean
        case "swipe":
            selectedTab = .swipe
        case "bin":
            showReviewBin = true
        case "paywall":
            if showReviewBin {
                pendingPaywallAfterReviewBinDismiss = true
                showReviewBin = false
            } else {
                showPaywall = true
            }
        case "settings":
            selectedTab = .settings
        default:
            selectedTab = .dashboard
        }
    }
}

@main
struct CleanRollApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = CleanerStoreManager.shared
    @State private var scanner = PhotoLibraryScanner.shared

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
        case "clean": initialTab = .clean
        case "swipe": initialTab = .swipe
        case "settings": initialTab = .settings
        default: initialTab = .dashboard
        }
        _router = State(initialValue: AppRouter(initialTab: initialTab))

        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        }
        if seedDemoData {
            AppPreferences.shared.useDemoLibrary = true
        }

        CleanerStoreManager.shared.startListeningForTransactions()
        if enablePro {
            CleanerStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            CleanerStoreManager.shared.applyUITestProOverride(false)
        }

        let schema = Schema([CleaningHistoryEntry.self, ScanSessionRecord.self])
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
            .environment(scanner)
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
    @Environment(CleanerStoreManager.self) private var storeManager
    @Environment(PhotoLibraryScanner.self) private var scanner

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
            scanner.refreshPermissionStatus()
            if preferences.useDemoLibrary || scanner.permissionState.isReadable {
                if scanner.lastScanDate == nil && !scanner.isScanning {
                    scanner.startScan(
                        preferences: preferences,
                        storeManager: storeManager,
                        modelContext: modelContext
                    )
                }
            } else {
                WidgetSyncService.syncAll(
                    scanner: scanner,
                    storeManager: storeManager,
                    modelContext: modelContext
                )
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                scanner.refreshPermissionStatus()
                storeManager.syncDailyQuotaBucket()
                WidgetSyncService.syncAll(
                    scanner: scanner,
                    storeManager: storeManager,
                    modelContext: modelContext
                )
            } else if newPhase == .background {
                WidgetSyncService.syncAll(
                    scanner: scanner,
                    storeManager: storeManager,
                    modelContext: modelContext
                )
            }
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            storeManager.refreshLocalizedCopy(locale: preferences.effectiveLocale)
            WidgetSyncService.syncAll(
                scanner: scanner,
                storeManager: storeManager,
                modelContext: modelContext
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
            preferences.useDemoLibrary = true
            DemoDataSeeder.seedIfNeeded(into: modelContext, forceReset: true, locale: preferences.effectiveLocale)
            scanner.startScan(
                preferences: preferences,
                storeManager: storeManager,
                modelContext: modelContext,
                forceDemo: true
            )
        }

        guard let screen = launchScreenArgument else { return }
        switch screen {
        case "bin":
            try? await Task.sleep(for: .milliseconds(450))
            router.showReviewBin = true
        case "paywall":
            try? await Task.sleep(for: .milliseconds(450))
            router.showPaywall = true
        default:
            break
        }
    }
}
