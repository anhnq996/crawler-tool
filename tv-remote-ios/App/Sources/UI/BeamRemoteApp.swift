import Observation
import SwiftData
import SwiftUI
import UIKit

@MainActor
@Observable
public final class AppRouter {
    public enum Tab: Hashable {
        case remote
        case apps
        case devices
        case settings
    }

    public var selectedTab: Tab
    public var showKeyboardSheet: Bool = false
    public var showPaywall: Bool = false
    public var pendingPaywallAfterKeyboardDismiss: Bool = false
    public var pendingTargetDeviceID: UUID? = nil

    public init(initialTab: Tab = .remote) {
        self.selectedTab = initialTab
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme else { return }
        let host = (url.host ?? "").lowercased()
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "remote":
            selectedTab = .remote
        case "keyboard":
            selectedTab = .remote
            showKeyboardSheet = true
        case "apps", "macros":
            selectedTab = .apps
        case "devices", "scan":
            selectedTab = .devices
        case "paywall":
            showPaywall = true
        case "tv":
            if let uuidString = pathComponents.first,
               let id = UUID(uuidString: uuidString) {
                pendingTargetDeviceID = id
            }
            selectedTab = .remote
        default:
            selectedTab = .remote
        }
    }
}

@main
struct BeamRemoteApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = TVStoreManager.shared
    @State private var connectionManager = TVConnectionManager.shared
    @State private var discoveryService = TVDiscoveryService.shared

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
        case "apps": initialTab = .apps
        case "devices": initialTab = .devices
        case "settings": initialTab = .settings
        default: initialTab = .remote
        }
        _router = State(initialValue: AppRouter(initialTab: initialTab))

        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        }

        TVStoreManager.shared.startListeningForTransactions()
        if enablePro {
            TVStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            TVStoreManager.shared.applyUITestProOverride(false)
        }

        let schema = Schema([TVDevice.self, TVMacro.self])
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
            .environment(connectionManager)
            .environment(discoveryService)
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
    @Environment(TVStoreManager.self) private var storeManager
    @Environment(TVConnectionManager.self) private var connectionManager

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
            await storeManager.loadProducts(locale: preferences.effectiveLocale)
            await connectInitialDeviceIfNeeded()
            syncIdleTimer()
            TVSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            syncIdleTimer(isActive: newPhase == .active)
            if newPhase == .active {
                TVSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    modelContext: modelContext
                )
            }
        }
        .onChange(of: preferences.keepScreenAwake) { _, _ in
            syncIdleTimer()
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            storeManager.refreshLocalizedCopy(locale: preferences.effectiveLocale)
            TVSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: preferences.activeDeviceIDString) { _, _ in
            TVSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: router.pendingTargetDeviceID) { _, newDeviceID in
            guard let newDeviceID else { return }
            router.pendingTargetDeviceID = nil
            Task {
                await switchAndConnect(toDeviceID: newDeviceID)
            }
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
        switch screen {
        case "keyboard":
            try? await Task.sleep(for: .milliseconds(500))
            router.showKeyboardSheet = true
        case "paywall":
            try? await Task.sleep(for: .milliseconds(500))
            router.showPaywall = true
        default:
            break
        }
    }

    private func connectInitialDeviceIfNeeded() async {
        let descriptor = FetchDescriptor<TVDevice>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]
        )
        let devices = (try? modelContext.fetch(descriptor)) ?? []
        guard !devices.isEmpty else { return }

        let target: TVDevice?
        if let activeID = preferences.activeDeviceID,
           let matched = devices.first(where: { $0.id == activeID }) {
            target = matched
        } else {
            target = devices.first(where: \.isFavorite) ?? devices.first
        }

        if let target {
            preferences.activeDeviceID = target.id
            await connectionManager.connect(to: target, modelContext: modelContext)
        }
    }

    private func switchAndConnect(toDeviceID id: UUID) async {
        let descriptor = FetchDescriptor<TVDevice>()
        let devices = (try? modelContext.fetch(descriptor)) ?? []
        guard let target = devices.first(where: { $0.id == id }) else { return }
        preferences.activeDeviceID = target.id
        await connectionManager.connect(to: target, modelContext: modelContext)
    }

    private func syncIdleTimer(isActive: Bool = true) {
        UIApplication.shared.isIdleTimerDisabled = isActive && preferences.keepScreenAwake
    }
}
