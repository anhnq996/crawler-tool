import Observation
import SwiftData
import SwiftUI

@MainActor
@Observable
public final class AppRouter {
    public enum Tab: Hashable {
        case compress
        case batch
        case history
        case settings
    }

    public enum ModalSheet: Identifiable, Hashable {
        case privacyPolicy
        case presetGuide

        public var id: Self { self }
    }

    public var selectedTab: Tab
    public var activeSheet: ModalSheet? = nil
    public var showPaywall: Bool = false
    public var pendingPaywallAfterSheetDismiss: Bool = false
    public var pendingPresetDeepLink: CompressionPreset? = nil
    public var pendingAutoGenerateSample: Bool = false

    public init(initialTab: Tab = .compress) {
        self.selectedTab = initialTab
    }

    public func presentPaywall() {
        if activeSheet != nil {
            pendingPaywallAfterSheetDismiss = true
            activeSheet = nil
        } else {
            showPaywall = true
        }
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme else { return }
        let host = (url.host ?? "").lowercased()
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "compress":
            selectedTab = .compress
        case "batch":
            selectedTab = .batch
        case "history":
            selectedTab = .history
        case "settings":
            selectedTab = .settings
        case "paywall":
            presentPaywall()
        case "preset":
            if let raw = pathComponents.first,
               let preset = CompressionPreset(rawValue: raw) {
                pendingPresetDeepLink = preset
            }
            selectedTab = .compress
        default:
            selectedTab = .compress
        }
    }
}

@main
struct ClipSlimApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = VCStoreManager.shared
    @State private var compressionEngine = VideoCompressionEngine()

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
        case "batch": initialTab = .batch
        case "history": initialTab = .history
        case "settings": initialTab = .settings
        default: initialTab = .compress
        }
        _router = State(initialValue: AppRouter(initialTab: initialTab))

        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        } else if parsedScreen == "onboarding" {
            AppPreferences.shared.hasCompletedOnboarding = false
        }

        VCStoreManager.shared.startListeningForTransactions()
        if enablePro {
            VCStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            VCStoreManager.shared.applyUITestProOverride(false)
        }

        let schema = Schema([CompressionJobRecord.self])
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
            .environment(compressionEngine)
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
    @Environment(VCStoreManager.self) private var storeManager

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
            VCSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                VCSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    modelContext: modelContext
                )
            }
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            storeManager.refreshLocalizedCopy(locale: preferences.effectiveLocale)
            VCSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: storeManager.isPro) { _, newValue in
            VCSyncService.syncAll(
                preferences: preferences,
                isPro: newValue,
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
            DemoDataSeeder.seedIfNeeded(
                into: modelContext,
                locale: preferences.effectiveLocale,
                forceReset: true
            )
        }

        guard let screen = launchScreenArgument else { return }
        if screen == "paywall" {
            try? await Task.sleep(for: .milliseconds(500))
            router.presentPaywall()
        }
    }
}
