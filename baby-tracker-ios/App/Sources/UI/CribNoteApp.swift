import Observation
import SwiftData
import SwiftUI
import UserNotifications
import UIKit

private final class CribNoteNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    weak var router: AppRouter?

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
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

@MainActor
@Observable
public final class AppRouter {
    public enum Tab: String, Hashable, CaseIterable {
        case dashboard
        case timeline
        case trends
        case settings
    }

    public var selectedTab: Tab
    public var showPaywall: Bool = false
    public var showAddBabySheet: Bool = false
    public var pendingPaywallAfterSheetDismiss: Bool = false
    public var pendingIncomingSyncData: Data? = nil
    public var pendingIncomingSyncAlert: String? = nil

    public init(initialTab: Tab = .dashboard) {
        self.selectedTab = initialTab
    }

    public func presentPaywallSafely() {
        if showAddBabySheet {
            pendingPaywallAfterSheetDismiss = true
            showAddBabySheet = false
        } else {
            showPaywall = true
        }
    }

    public func handleIncomingURL(
        _ url: URL,
        preferences: AppPreferences,
        storeManager: CNStoreManager,
        modelContext: ModelContext
    ) {
        if url.isFileURL {
            handleIncomingSyncFileURL(
                url,
                preferences: preferences,
                storeManager: storeManager,
                modelContext: modelContext
            )
            return
        }
        handleDeepLink(url, preferences: preferences)
    }

    public func handleDeepLink(_ url: URL, preferences: AppPreferences? = nil) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme.lowercased() else { return }
        let host = (url.host ?? "").lowercased()
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "dashboard", "feeding", "sleep":
            selectedTab = .dashboard
        case "timeline":
            selectedTab = .timeline
        case "trends":
            selectedTab = .trends
        case "settings":
            selectedTab = .settings
        case "paywall":
            presentPaywallSafely()
        case "baby":
            if let uuidString = pathComponents.first,
               let id = UUID(uuidString: uuidString) {
                preferences?.activeBabyID = id
            }
            selectedTab = .dashboard
        default:
            selectedTab = .dashboard
        }
    }

    private func handleIncomingSyncFileURL(
        _ url: URL,
        preferences: AppPreferences,
        storeManager: CNStoreManager,
        modelContext: ModelContext
    ) {
        guard storeManager.canUsePartnerSync() else {
            selectedTab = .settings
            presentPaywallSafely()
            return
        }

        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }

        do {
            let data = try Data(contentsOf: url)
            let archive = try BabyExportSyncService.decodeSyncArchive(data)
            let result = BabyExportSyncService.mergeArchive(archive, into: modelContext)
            CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
            selectedTab = .settings
            pendingIncomingSyncAlert = L10n.tr(
                "Partner Sync merged: %lld new log(s), %lld updated, %lld unchanged.",
                locale: preferences.effectiveLocale,
                arguments: [result.logsInserted, result.logsUpdated, result.logsSkipped]
            )
        } catch {
            selectedTab = .settings
            pendingIncomingSyncAlert = error.localizedDescription
        }
    }
}

@main
struct CribNoteApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = CNStoreManager.shared
    @State private var timerEngine = BabyTimerEngine.shared
    private let notificationDelegate: CribNoteNotificationDelegate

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
        case "timeline": initialTab = .timeline
        case "trends": initialTab = .trends
        case "settings": initialTab = .settings
        default: initialTab = .dashboard
        }

        let initialRouter = AppRouter(initialTab: initialTab)
        _router = State(initialValue: initialRouter)

        let delegate = CribNoteNotificationDelegate()
        delegate.router = initialRouter
        self.notificationDelegate = delegate
        UNUserNotificationCenter.current().delegate = delegate

        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        }

        CNStoreManager.shared.startListeningForTransactions()
        if enablePro {
            CNStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            CNStoreManager.shared.applyUITestProOverride(false)
        }

        let schema = Schema([
            BabyProfile.self,
            FeedingLog.self,
            SleepSession.self,
            DiaperLog.self,
            PumpingLog.self,
            GrowthMeasurement.self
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
            .environment(timerEngine)
            .environment(\.locale, preferences.effectiveLocale)
            .modelContainer(modelContainer)
        }
    }
}

private struct RootContainerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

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
        .onOpenURL { url in
            router.handleIncomingURL(
                url,
                preferences: preferences,
                storeManager: storeManager,
                modelContext: modelContext
            )
        }
        .task {
            await applyLaunchConfigurationIfNeeded()
            await storeManager.loadProducts()
            syncIdleTimer()
            CNSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext,
                timerEngine: timerEngine
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            syncIdleTimer(isActive: newPhase == .active)
            if newPhase == .active {
                Task { @MainActor in
                    await storeManager.refreshEntitlements()
                    CNSyncService.syncAll(
                        preferences: preferences,
                        isPro: storeManager.isPro,
                        modelContext: modelContext,
                        timerEngine: timerEngine
                    )
                }
            }
        }
        .onChange(of: preferences.keepScreenAwakeDuringTimer) { _, _ in
            syncIdleTimer()
        }
        .onChange(of: timerEngine.nursing.isRunning) { _, _ in
            syncIdleTimer()
            CNSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext,
                timerEngine: timerEngine
            )
        }
        .onChange(of: timerEngine.sleep.isRunning) { _, _ in
            syncIdleTimer()
            CNSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext,
                timerEngine: timerEngine
            )
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            storeManager.refreshLocalizedCopy(locale: preferences.effectiveLocale)
            CNSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext,
                timerEngine: timerEngine
            )
        }
        .onChange(of: preferences.activeBabyIDString) { _, _ in
            CNSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext,
                timerEngine: timerEngine
            )
        }
        .onChange(of: preferences.preferredVolumeUnit) { _, _ in
            CNSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext,
                timerEngine: timerEngine
            )
        }
        .onChange(of: storeManager.isPro) { _, newValue in
            CNSyncService.syncAll(
                preferences: preferences,
                isPro: newValue,
                modelContext: modelContext,
                timerEngine: timerEngine
            )
        }
        .alert(L10n.tr("CribNote", locale: preferences.effectiveLocale), isPresented: Binding(
            get: { router.pendingIncomingSyncAlert != nil },
            set: { if !$0 { router.pendingIncomingSyncAlert = nil } }
        )) {
            Button(L10n.tr("OK", locale: preferences.effectiveLocale), role: .cancel) {}
        } message: {
            Text(router.pendingIncomingSyncAlert ?? "")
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
        } else if preferences.hasCompletedOnboarding {
            let count = (try? modelContext.fetchCount(FetchDescriptor<BabyProfile>())) ?? 0
            if count == 0 {
                let defaultBaby = BabyProfile(name: L10n.tr("Baby", locale: preferences.effectiveLocale), isPrimary: true)
                modelContext.insert(defaultBaby)
                try? modelContext.save()
            }
        }

        guard let screen = launchScreenArgument else { return }
        if screen == "paywall" {
            try? await Task.sleep(for: .milliseconds(450))
            router.showPaywall = true
        }
    }

    @MainActor
    private func syncIdleTimer(isActive: Bool = true) {
        let shouldStayAwake = isActive && preferences.keepScreenAwakeDuringTimer && timerEngine.hasAnyRunningTimer
        UIApplication.shared.isIdleTimerDisabled = shouldStayAwake
    }
}
