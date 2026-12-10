import Observation
import SwiftData
import SwiftUI

@MainActor
@Observable
public final class AppRouter {
    public enum Tab: String, Hashable, CaseIterable {
        case vault
        case albums
        case security
        case settings
    }

    public var selectedTab: Tab
    public var showPaywall: Bool = false
    public var pendingBackupSheet: Bool = false

    public init(initialTab: Tab = .vault) {
        self.selectedTab = initialTab
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme.lowercased() else { return }
        let host = (url.host ?? "").lowercased()

        switch host {
        case "vault":
            selectedTab = .vault
        case "albums":
            selectedTab = .albums
        case "security":
            selectedTab = .security
        case "backup":
            selectedTab = .security
            pendingBackupSheet = true
        case "settings":
            selectedTab = .settings
        case "paywall":
            showPaywall = true
        default:
            selectedTab = .vault
        }
    }
}

@main
struct AegisVaultApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = PVStoreManager.shared
    @State private var authService = VaultAuthService.shared

    let modelContainer: ModelContainer

    private let launchScreenArgument: String?
    private let shouldSeedDemoData: Bool
    private let shouldSkipOnboarding: Bool

    init() {
        VaultCryptoService.shared.deleteAllTemporaryPlaybackFiles()
        VaultCryptoService.shared.deleteAllTemporaryExportFiles()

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
        case "albums": initialTab = .albums
        case "security": initialTab = .security
        case "settings": initialTab = .settings
        default: initialTab = .vault
        }
        _router = State(initialValue: AppRouter(initialTab: initialTab))

        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        }

        PVStoreManager.shared.startListeningForTransactions()
        if enablePro {
            PVStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            PVStoreManager.shared.applyUITestProOverride(false)
        }

        let schema = Schema([VaultAlbum.self, VaultItem.self, FailedAccessAttempt.self])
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
            .environment(authService)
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
    @Environment(PVStoreManager.self) private var storeManager
    @Environment(VaultAuthService.self) private var authService

    let shouldSkipOnboarding: Bool
    let shouldSeedDemoData: Bool
    let launchScreenArgument: String?

    @State private var didApplyLaunchSetup = false
    @State private var showPrivacyCurtain = false

    var body: some View {
        ZStack {
            Group {
                if !(preferences.hasCompletedOnboarding || shouldSkipOnboarding) || !authService.isPinConfigured {
                    OnboardingFlowView()
                } else if !authService.isUnlocked {
                    VaultLockScreenView()
                } else {
                    MainTabView()
                }
            }

            if showPrivacyCurtain {
                PrivacyCurtainView()
                    .zIndex(999)
            }
        }
        .tint(ThemeColors.brandPrimary)
        .task {
            await applyLaunchConfigurationIfNeeded()
            await storeManager.loadProducts()
            VaultSyncService.syncWidgetStatus(
                preferences: preferences,
                authService: authService,
                isPro: storeManager.isPro
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            handleScenePhaseChange(newPhase)
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            storeManager.refreshLocalizedCopy()
            VaultSyncService.syncWidgetStatus(
                preferences: preferences,
                authService: authService,
                isPro: storeManager.isPro
            )
        }
        .onChange(of: storeManager.isPro) { _, newValue in
            VaultSyncService.syncWidgetStatus(
                preferences: preferences,
                authService: authService,
                isPro: newValue
            )
        }
        .onChange(of: authService.isUnlocked) { _, _ in
            VaultSyncService.syncWidgetStatus(
                preferences: preferences,
                authService: authService,
                isPro: storeManager.isPro
            )
        }
    }

    @MainActor
    private func applyLaunchConfigurationIfNeeded() async {
        guard !didApplyLaunchSetup else { return }
        didApplyLaunchSetup = true

        if shouldSkipOnboarding {
            try? authService.provisionDemoVaultIfNeeded(defaultPIN: "2580")
            preferences.hasCompletedOnboarding = true
        }

        if shouldSeedDemoData {
            try? authService.provisionDemoVaultIfNeeded(defaultPIN: "2580")
            if let key = authService.activeEncryptionKey {
                DemoVaultSeeder.seedPrimaryDemoIfNeeded(
                    into: modelContext,
                    key: key,
                    locale: preferences.effectiveLocale,
                    forceReset: true
                )
            }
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
    private func handleScenePhaseChange(_ newPhase: ScenePhase) {
        if newPhase != .active {
            // Always clean temporary decrypted video files on inactive/background transition.
            VaultCryptoService.shared.deleteAllTemporaryPlaybackFiles()

            if preferences.privacyCurtainEnabled {
                showPrivacyCurtain = true
                PrivacyCurtainWindowController.shared.setVisible(true, locale: preferences.effectiveLocale)
            }

            if newPhase == .background {
                authService.noteDidEnterBackground()
                if preferences.autoLockTimeout == .immediate {
                    authService.lockVault()
                }
                VaultSyncService.syncWidgetStatus(
                    preferences: preferences,
                    authService: authService,
                    isPro: storeManager.isPro
                )
            }
        } else {
            showPrivacyCurtain = false
            PrivacyCurtainWindowController.shared.setVisible(false, locale: preferences.effectiveLocale)

            authService.applyAutoLockIfNeeded(timeout: preferences.autoLockTimeout)

            Task { @MainActor in
                await storeManager.refreshEntitlements()
                VaultSyncService.syncWidgetStatus(
                    preferences: preferences,
                    authService: authService,
                    isPro: storeManager.isPro
                )
            }
        }
    }
}
