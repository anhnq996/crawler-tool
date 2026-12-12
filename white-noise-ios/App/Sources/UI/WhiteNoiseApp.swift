import Observation
import SwiftData
import SwiftUI
import UIKit

public struct MixEditorRequest: Identifiable {
    public enum Mode {
        case createFromMixer
        case createNew
        case edit(SavedSoundMix)
        case duplicate(SavedSoundMix)
    }

    public let id = UUID()
    public let mode: Mode

    public init(mode: Mode) {
        self.mode = mode
    }
}

@MainActor
@Observable
public final class AppRouter {
    public enum Tab: String, Hashable, CaseIterable {
        case mixer
        case presets
        case timer
        case settings
    }

    public var selectedTab: Tab
    public var mixEditorRequest: MixEditorRequest? = nil
    public var showPaywall: Bool = false
    public var pendingPaywallAfterSheetDismiss: Bool = false
    public var pendingSoundType: ProceduralSoundType? = nil
    public var pendingPresetID: UUID? = nil

    public init(initialTab: Tab = .mixer) {
        self.selectedTab = initialTab
    }

    public func presentSaveCurrentMixSheet() {
        mixEditorRequest = MixEditorRequest(mode: .createFromMixer)
    }

    public func presentNewMixSheet() {
        mixEditorRequest = MixEditorRequest(mode: .createNew)
    }

    public func presentEditMixSheet(_ mix: SavedSoundMix) {
        mixEditorRequest = MixEditorRequest(mode: .edit(mix))
    }

    public func presentDuplicateMixSheet(_ mix: SavedSoundMix) {
        mixEditorRequest = MixEditorRequest(mode: .duplicate(mix))
    }

    public func presentPaywallSafely() {
        if mixEditorRequest != nil {
            pendingPaywallAfterSheetDismiss = true
            mixEditorRequest = nil
        } else {
            showPaywall = true
        }
    }

    public func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme.lowercased() else { return }
        let host = (url.host ?? "").lowercased()
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "mixer":
            selectedTab = .mixer
        case "presets":
            selectedTab = .presets
        case "timer":
            selectedTab = .timer
        case "settings":
            selectedTab = .settings
        case "paywall":
            presentPaywallSafely()
        case "play":
            if let raw = pathComponents.first,
               let sound = ProceduralSoundType(rawValue: raw) {
                pendingSoundType = sound
            }
            selectedTab = .mixer
        case "preset":
            if let uuidString = pathComponents.first,
               let id = UUID(uuidString: uuidString) {
                pendingPresetID = id
            }
            selectedTab = .presets
        default:
            selectedTab = .mixer
        }
    }
}

@main
struct WhiteNoiseApp: App {
    @State private var preferences = AppPreferences.shared
    @State private var router: AppRouter
    @State private var storeManager = HDStoreManager.shared
    @State private var audioEngine = SleepAudioEngine.shared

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
        case "presets": initialTab = .presets
        case "timer": initialTab = .timer
        case "settings": initialTab = .settings
        default: initialTab = .mixer
        }
        _router = State(initialValue: AppRouter(initialTab: initialTab))

        #if DEBUG
        if skipOnboarding {
            AppPreferences.shared.hasCompletedOnboarding = true
        }
        #endif

        HDStoreManager.shared.configureIfNeeded()
        HDStoreManager.shared.startListeningForTransactions()
        #if DEBUG
        if enablePro {
            HDStoreManager.shared.applyUITestProOverride(true)
        } else if forceFree || parsedScreen == "paywall" {
            HDStoreManager.shared.applyUITestProOverride(false)
        }
        #endif

        let schema = Schema([SavedSoundMix.self, SleepTimerSession.self])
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
            .environment(audioEngine)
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
    @Environment(HDStoreManager.self) private var storeManager
    @Environment(SleepAudioEngine.self) private var audioEngine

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
        .tint(ThemeColors.brandTint)
        .task {
            wireEngineSessionLogging()
            await applyLaunchConfigurationIfNeeded()
            await storeManager.loadProducts()
            audioEngine.syncFromPreferences(preferences)
            audioEngine.enforceEntitlementTierLimits()
            syncIdleTimer()
            processPendingDeepLinkActions()
            HDSyncService.syncAll(
                engine: audioEngine,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: scenePhase) { _, newPhase in
            syncIdleTimer(isActive: newPhase == .active)
            if newPhase == .active {
                Task { @MainActor in
                    await storeManager.refreshEntitlements()
                    audioEngine.enforceEntitlementTierLimits()
                    HDSyncService.syncAll(
                        engine: audioEngine,
                        isPro: storeManager.isPro,
                        modelContext: modelContext
                    )
                }
            } else if newPhase == .background {
                HDSyncService.syncAll(
                    engine: audioEngine,
                    isPro: storeManager.isPro,
                    modelContext: modelContext
                )
            }
        }
        .onChange(of: preferences.keepScreenAwake) { _, _ in
            syncIdleTimer()
        }
        .onChange(of: preferences.selectedLanguageCode) { _, _ in
            let updatedLocale = preferences.effectiveLocale
            storeManager.refreshLocalizedCopy(locale: updatedLocale)
            PresetCatalogSeeder.refreshBuiltInPresetLocalizations(into: modelContext, locale: updatedLocale)
            audioEngine.refreshLocalizedActiveMixTitleIfNeeded(locale: updatedLocale, modelContext: modelContext)
            HDSyncService.syncAll(
                engine: audioEngine,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: preferences.defaultFadeInSeconds) { _, _ in
            audioEngine.syncFromPreferences(preferences)
        }
        .onChange(of: preferences.defaultFadeOutSeconds) { _, _ in
            audioEngine.syncFromPreferences(preferences)
        }
        .onChange(of: preferences.fadeCurve) { _, _ in
            audioEngine.syncFromPreferences(preferences)
        }
        .onChange(of: preferences.mixWithOtherAudio) { _, _ in
            audioEngine.reapplyAudioSessionIfNeeded()
        }
        .onChange(of: storeManager.isPro) { _, newValue in
            audioEngine.enforceEntitlementTierLimits()
            HDSyncService.syncAll(
                engine: audioEngine,
                isPro: newValue,
                modelContext: modelContext
            )
        }
        .onChange(of: router.pendingSoundType) { _, _ in
            processPendingDeepLinkActions()
        }
        .onChange(of: router.pendingPresetID) { _, _ in
            processPendingDeepLinkActions()
        }
        .onChange(of: audioEngine.isPlaying) { _, _ in
            HDSyncService.syncAll(
                engine: audioEngine,
                isPro: storeManager.isPro,
                modelContext: modelContext
            )
        }
    }

    @MainActor
    private func wireEngineSessionLogging() {
        let context = modelContext
        let engine = audioEngine
        let store = storeManager
        audioEngine.onSessionCompleted = { session in
            context.insert(session)
            try? context.save()
            HDSyncService.syncAll(
                engine: engine,
                isPro: store.isPro,
                modelContext: context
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

        PresetCatalogSeeder.seedBuiltInPresetsIfNeeded(
            into: modelContext,
            locale: preferences.effectiveLocale
        )

        if shouldSeedDemoData {
            PresetCatalogSeeder.seedSampleSleepSessionsIfNeeded(
                into: modelContext,
                locale: preferences.effectiveLocale,
                forceReset: true
            )
        }

        guard let screen = launchScreenArgument else { return }
        if screen == "paywall" {
            try? await Task.sleep(for: .milliseconds(450))
            router.showPaywall = true
        }
    }

    @MainActor
    private func processPendingDeepLinkActions() {
        if let sound = router.pendingSoundType {
            router.pendingSoundType = nil
            if !audioEngine.toggleSound(sound, allowStacking: false) {
                router.presentPaywallSafely()
            }
            HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
        }

        if let presetID = router.pendingPresetID {
            router.pendingPresetID = nil
            let mixes = (try? modelContext.fetch(FetchDescriptor<SavedSoundMix>())) ?? []
            if let match = mixes.first(where: { $0.id == presetID }) {
                if !audioEngine.loadMix(match, startPlayback: true) {
                    router.presentPaywallSafely()
                } else {
                    try? modelContext.save()
                    HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                }
            }
        }
    }

    @MainActor
    private func syncIdleTimer(isActive: Bool = true) {
        UIApplication.shared.isIdleTimerDisabled = isActive && preferences.keepScreenAwake
    }
}
