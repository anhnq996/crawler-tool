import Observation
import SwiftData
import SwiftUI
import UIKit

@MainActor
private final class BackgroundTaskBox {
    var id: UIBackgroundTaskIdentifier = .invalid

    func endIfNeeded() {
        guard id != .invalid else { return }
        let taskID = id
        id = .invalid
        UIApplication.shared.endBackgroundTask(taskID)
    }
}

@MainActor
@Observable
public final class AppRouter {
    public enum Tab: String, Hashable, CaseIterable {
        case scripts
        case studio
        case takes
        case settings
    }

    public var selectedTab: Tab
    public var selectedScriptID: UUID? = nil
    public var showPaywall: Bool = false
    public var showScriptEditorSheet: Bool = false
    public var pendingPaywallAfterSheetDismiss: Bool = false
    public var pendingTakeID: UUID? = nil

    public init(initialTab: Tab = .scripts) {
        self.selectedTab = initialTab
    }

    public func presentPaywallSafely() {
        if showScriptEditorSheet {
            pendingPaywallAfterSheetDismiss = true
            showScriptEditorSheet = false
        } else {
            showPaywall = true
        }
    }

    public func launchStudio(for scriptID: UUID?) {
        if let scriptID {
            selectedScriptID = scriptID
            AppPreferences.shared.activeScriptID = scriptID
        }
        selectedTab = .studio
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme.lowercased() else { return }
        let host = (url.host ?? "").lowercased()
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "scripts":
            selectedTab = .scripts
        case "studio":
            selectedTab = .studio
        case "takes":
            selectedTab = .takes
        case "settings":
            selectedTab = .settings
        case "paywall":
            presentPaywallSafely()
        case "script":
            if let uuidString = pathComponents.first,
               let id = UUID(uuidString: uuidString) {
                launchStudio(for: id)
            } else {
                selectedTab = .studio
            }
        default:
            selectedTab = .scripts
        }
    }
}

@main
struct CueLensApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = CLStoreManager.shared
    @State private var cameraEngine = CameraRecorderEngine.shared
    @State private var voiceEngine = VoiceTrackingEngine.shared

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
        case "studio": initialTab = .studio
        case "takes": initialTab = .takes
        case "settings": initialTab = .settings
        default: initialTab = .scripts
        }
        _router = State(initialValue: AppRouter(initialTab: initialTab))

        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        }

        CLStoreManager.shared.startListeningForTransactions()
        if enablePro {
            CLStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            CLStoreManager.shared.applyUITestProOverride(false)
        }

        let schema = Schema([TeleprompterScript.self, RecordingTake.self])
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
            .environment(cameraEngine)
            .environment(voiceEngine)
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
    @Environment(CLStoreManager.self) private var storeManager
    @Environment(CameraRecorderEngine.self) private var cameraEngine
    @Environment(VoiceTrackingEngine.self) private var voiceEngine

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
            syncIdleTimer()
            CLSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            syncIdleTimer(isActive: newPhase == .active)
            if newPhase == .active {
                cameraEngine.refreshAuthorizationStatuses()
                voiceEngine.refreshAuthorizationStatus()
                Task { @MainActor in
                    await storeManager.refreshEntitlements()
                    CLSyncService.syncAll(
                        preferences: preferences,
                        isPro: storeManager.isPro,
                        modelContext: modelContext
                    )
                }
            } else if newPhase == .background {
                voiceEngine.stop()
                if cameraEngine.isRecording {
                    let context = modelContext
                    let prefs = preferences
                    let isPro = storeManager.isPro
                    let engine = cameraEngine
                    let fallbackTitle = L10n.tr("Studio Take", locale: prefs.effectiveLocale)
                    let bgBox = BackgroundTaskBox()
                    bgBox.id = UIApplication.shared.beginBackgroundTask(withName: "CueLensSaveTake") {
                        MainActor.assumeIsolated {
                            bgBox.endIfNeeded()
                        }
                    }
                    Task { @MainActor in
                        _ = await engine.finalizeAndSaveTake(into: context, fallbackTitle: fallbackTitle)
                        engine.stopPreviewSession()
                        CLSyncService.syncAll(preferences: prefs, isPro: isPro, modelContext: context)
                        bgBox.endIfNeeded()
                    }
                } else {
                    cameraEngine.stopPreviewSession()
                }
            }
        }
        .onChange(of: preferences.keepScreenAwake) { _, _ in
            syncIdleTimer()
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            storeManager.refreshLocalizedCopy(locale: preferences.effectiveLocale)
            CLSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: storeManager.isPro) { _, newValue in
            CLSyncService.syncAll(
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
            DemoScriptSeeder.seedIfNeeded(
                into: modelContext,
                locale: preferences.effectiveLocale,
                forceReset: true
            )
            preferences.isDemoCameraEnabled = true
        } else {
            let existingScripts = (try? modelContext.fetch(FetchDescriptor<TeleprompterScript>())) ?? []
            if existingScripts.isEmpty && (preferences.hasCompletedOnboarding || shouldSkipOnboarding) {
                DemoScriptSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
            }
        }

        if router.selectedScriptID == nil {
            router.selectedScriptID = preferences.activeScriptID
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
    private func syncIdleTimer(isActive: Bool = true) {
        UIApplication.shared.isIdleTimerDisabled = isActive && preferences.keepScreenAwake
    }
}
