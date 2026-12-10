import Observation
import SwiftData
import SwiftUI

@MainActor
@Observable
public final class AppRouter {
    public enum Tab: Hashable {
        case library
        case folders
        case search
        case settings
    }

    public var selectedTab: Tab
    public var showPaywall: Bool = false
    public var pendingPaywallAfterSheetDismiss: Bool = false
    public var pendingScanTrigger: Bool = false
    public var pendingDocumentID: UUID? = nil
    public var pendingPageIndex: Int? = nil

    public init(initialTab: Tab = .library) {
        self.selectedTab = initialTab
    }

    public func openDocument(_ id: UUID, pageIndex: Int? = nil) {
        selectedTab = .library
        pendingPageIndex = pageIndex
        pendingDocumentID = id
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme else { return }
        let host = (url.host ?? "").lowercased()
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "library":
            selectedTab = .library
        case "scan":
            selectedTab = .library
            pendingScanTrigger = true
        case "folders":
            selectedTab = .folders
        case "search":
            selectedTab = .search
        case "paywall":
            showPaywall = true
        case "doc":
            if let uuidString = pathComponents.first,
               let id = UUID(uuidString: uuidString) {
                openDocument(id)
            } else {
                selectedTab = .library
            }
        default:
            selectedTab = .library
        }
    }
}

@main
struct VaultScanApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = VaultStoreManager.shared
    @State private var lockService = BiometricLockService.shared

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
        case "folders": initialTab = .folders
        case "search": initialTab = .search
        case "settings": initialTab = .settings
        default: initialTab = .library
        }
        _router = State(initialValue: AppRouter(initialTab: initialTab))

        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        }

        VaultStoreManager.shared.startListeningForTransactions()
        if enablePro {
            VaultStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            VaultStoreManager.shared.applyUITestProOverride(false)
        }

        let schema = Schema([ScannedDocument.self, ScannedPage.self, ScanFolder.self])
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
            .environment(lockService)
            .environment(\.locale, preferences.effectiveLocale)
            .modelContainer(modelContainer)
            .onOpenURL { url in
                router.handleDeepLink(url)
            }
        }
    }
}

private struct RootContainerView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VaultStoreManager.self) private var storeManager
    @Environment(BiometricLockService.self) private var lockService

    let shouldSkipOnboarding: Bool
    let shouldSeedDemoData: Bool
    let launchScreenArgument: String?

    @State private var didApplyLaunchSetup = false
    @State private var showPrivacyCurtain = false
    @State private var returnedFromBackground = false

    var body: some View {
        ZStack {
            Group {
                if preferences.hasCompletedOnboarding || shouldSkipOnboarding {
                    MainTabView()
                } else {
                    OnboardingFlowView()
                }
            }

            if lockService.isLocked && preferences.biometricLockEnabled && storeManager.isPro {
                VaultLockOverlayView()
                    .transition(reduceMotion ? .identity : .opacity)
            }

            if showPrivacyCurtain && preferences.biometricLockEnabled && storeManager.isPro {
                PrivacyCurtainView()
                    .transition(reduceMotion ? .identity : .opacity)
            }
        }
        .tint(ThemeColors.brandPrimary)
        .task {
            await applyLaunchConfigurationIfNeeded()
            if preferences.biometricLockEnabled && storeManager.isPro && !shouldSkipOnboarding {
                lockService.lockIfNeeded(enabled: true, isPro: true)
            }
            await storeManager.loadProducts(locale: preferences.effectiveLocale)
            lockService.lockIfNeeded(
                enabled: preferences.biometricLockEnabled && !shouldSkipOnboarding,
                isPro: storeManager.isPro
            )
            if lockService.isLocked {
                await lockService.authenticate()
            }
            VaultSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                isLocked: lockService.isLocked,
                modelContext: modelContext
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            handleScenePhaseChange(newPhase)
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            storeManager.refreshLocalizedCopy(locale: preferences.effectiveLocale)
            VaultSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                isLocked: lockService.isLocked,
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
        switch screen {
        case "scan":
            try? await Task.sleep(for: .milliseconds(350))
            router.pendingScanTrigger = true
        case "paywall":
            try? await Task.sleep(for: .milliseconds(450))
            router.showPaywall = true
        default:
            break
        }
    }

    private func handleScenePhaseChange(_ newPhase: ScenePhase) {
        switch newPhase {
        case .inactive:
            if preferences.biometricLockEnabled && storeManager.isPro {
                showPrivacyCurtain = true
            }
        case .background:
            if preferences.biometricLockEnabled && storeManager.isPro {
                showPrivacyCurtain = true
                returnedFromBackground = true
                lockService.lockIfNeeded(enabled: true, isPro: true)
                VaultSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    isLocked: true,
                    modelContext: modelContext
                )
            }
        case .active:
            showPrivacyCurtain = false
            let shouldPromptUnlock = returnedFromBackground
            returnedFromBackground = false
            if shouldPromptUnlock && lockService.isLocked && preferences.biometricLockEnabled && storeManager.isPro {
                Task {
                    await lockService.authenticate()
                    VaultSyncService.syncAll(
                        preferences: preferences,
                        isPro: storeManager.isPro,
                        isLocked: lockService.isLocked,
                        modelContext: modelContext
                    )
                }
            } else {
                VaultSyncService.syncAll(
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    isLocked: lockService.isLocked && preferences.biometricLockEnabled && storeManager.isPro,
                    modelContext: modelContext
                )
            }
        @unknown default:
            break
        }
    }
}

private struct PrivacyCurtainView: View {
    var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "lock.doc.fill")
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)
                Text(AppConstants.appName)
                    .font(AppTypography.screenTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
            }
        }
    }
}

private struct VaultLockOverlayView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(VaultStoreManager.self) private var storeManager
    @Environment(BiometricLockService.self) private var lockService

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThickMaterial)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(ThemeColors.brandPrimary.opacity(0.14))
                        .frame(width: 96, height: 96)
                    Image(systemName: lockService.biometrySymbolName)
                        .font(.largeTitle.weight(.semibold))
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .accessibilityHidden(true)
                }

                VStack(spacing: 8) {
                    Text(L10n.tr("VaultScan Locked", locale: locale))
                        .font(AppTypography.screenTitle)
                        .foregroundStyle(ThemeColors.textPrimary)

                    Text(L10n.tr("Authenticate with %@ to view your offline documents.", locale: locale, arguments: [lockService.biometryDisplayName(locale: locale)]))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }

                if let error = lockService.errorMessage {
                    Text(error)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.crimsonAlert)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }

                Button {
                    HapticEngine.impact(.medium)
                    Task {
                        let unlocked = await lockService.authenticate()
                        if unlocked {
                            VaultSyncService.syncAll(
                                preferences: preferences,
                                isPro: storeManager.isPro,
                                isLocked: false,
                                modelContext: modelContext
                            )
                        }
                    }
                } label: {
                    Label(
                        L10n.tr("Unlock with %@", locale: locale, arguments: [lockService.biometryDisplayName(locale: locale)]),
                        systemImage: lockService.biometrySymbolName
                    )
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 14)
                    .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .disabled(lockService.isAuthenticating)
            }
            .padding(24)
        }
    }
}
