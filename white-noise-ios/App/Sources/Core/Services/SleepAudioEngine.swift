import AVFoundation
import Foundation
import MediaPlayer
import Observation
import SwiftData

@MainActor
@Observable
public final class SleepAudioEngine {
    public static let shared = SleepAudioEngine()

    public var layers: [SoundLayerConfig] = [SoundLayerConfig(soundType: .pinkNoise)]
    public var masterVolume: Double = 0.72
    public var isPlaying: Bool = false
    public var isFadingOut: Bool = false
    public var activeMixID: UUID? = nil
    public var activeMixTitle: String = ProceduralSoundType.pinkNoise.localizedTitle()
    public var activeCategory: PresetCategory = .sleep

    public var timerTotalSeconds: TimeInterval? = TimeInterval(AppConstants.defaultTimerMinutes * 60)
    public var timerRemainingSeconds: TimeInterval? = TimeInterval(AppConstants.defaultTimerMinutes * 60)
    public var timerEndDate: Date? = nil
    public var fadeInSeconds: TimeInterval = AppConstants.defaultFadeInSeconds
    public var fadeOutSeconds: TimeInterval = AppConstants.defaultFadeOutSeconds
    public var fadeCurve: SleepFadeCurve = .smoothCosine

    public var liveLevelNormalized: Double = 0.0
    public var currentEnvelopeGain: Double = 0.0
    public var lastErrorMessage: String? = nil

    /// Hook wired by `WhiteNoiseApp` to persist completed/ended `SleepTimerSession` entries in SwiftData.
    public var onSessionCompleted: ((SleepTimerSession) -> Void)?

    public let renderController: AudioRenderController

    private let storeManager: HDStoreManager
    private let preferences: AppPreferences

    private var audioEngine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var tickTask: Task<Void, Never>?
    private var pendingFadeStopEpoch: UInt64 = 0
    private var fadeStopIsNaturalCompletion = false
    private var fadeStopFallbackDeadline: Date? = nil
    private var activeSessionStartDate: Date? = nil
    private var observersInstalled = false
    private var interruptionObserver: NSObjectProtocol?
    private var routeChangeObserver: NSObjectProtocol?
    private var configChangeObserver: NSObjectProtocol?
    private var remoteCommandsConfigured = false
    private var wasPlayingBeforeInterruption = false

    public init(
        renderController: AudioRenderController = AudioRenderController(),
        storeManager: HDStoreManager? = nil,
        preferences: AppPreferences? = nil
    ) {
        self.renderController = renderController
        let resolvedStore = storeManager ?? .shared
        let resolvedPrefs = preferences ?? .shared
        self.storeManager = resolvedStore
        self.preferences = resolvedPrefs
        syncFromPreferences(resolvedPrefs)
        syncRenderConfiguration()
    }

    public func syncFromPreferences(_ prefs: AppPreferences) {
        fadeInSeconds = prefs.defaultFadeInSeconds
        fadeOutSeconds = prefs.defaultFadeOutSeconds
        fadeCurve = prefs.fadeCurve
        if !isPlaying && timerEndDate == nil {
            if prefs.defaultSleepTimerMinutes > 0 {
                let secs = TimeInterval(prefs.defaultSleepTimerMinutes * 60)
                timerTotalSeconds = secs
                timerRemainingSeconds = secs
            } else {
                timerTotalSeconds = nil
                timerRemainingSeconds = nil
            }
        }
    }

    public var activeLayerCount: Int {
        layers.filter { !$0.isMuted }.count
    }

    public var maxAllowedLayers: Int {
        storeManager.maxActiveLayers
    }

    public func isSoundActive(_ soundType: ProceduralSoundType) -> Bool {
        layers.contains { $0.soundType == soundType }
    }

    // MARK: - Layer & EQ Management

    /// Selects or toggles a procedural generator.
    /// Free tier supports 1 active procedural generator; tapping a new sound switches cleanly or returns `false` if caller requests multi-layer stacking without Pro.
    @discardableResult
    public func toggleSound(_ soundType: ProceduralSoundType, allowStacking: Bool = true) -> Bool {
        if let existingIndex = layers.firstIndex(where: { $0.soundType == soundType }) {
            if layers.count == 1 {
                // Keep at least 1 active channel; toggle playback instead of leaving an empty mixer.
                togglePlayPause()
                return true
            }
            layers.remove(at: existingIndex)
            activeMixID = nil
            activeMixTitle = buildMixTitle()
            syncRenderConfiguration()
            updateNowPlayingInfo()
            return true
        }

        guard storeManager.canUseSound(soundType) else {
            return false
        }

        if !allowStacking || maxAllowedLayers <= 1 {
            // Free tier or single-sound swap: replace the 1 active channel seamlessly.
            layers = [SoundLayerConfig(soundType: soundType)]
            activeMixID = nil
            activeMixTitle = soundType.localizedTitle()
            activeCategory = .sleep
            syncRenderConfiguration()
            if !isPlaying {
                play()
            } else {
                updateNowPlayingInfo()
            }
            return true
        }

        guard layers.count < maxAllowedLayers else {
            return false
        }

        layers.append(SoundLayerConfig(soundType: soundType))
        activeMixID = nil
        activeMixTitle = buildMixTitle()
        syncRenderConfiguration()
        if !isPlaying {
            play()
        } else {
            updateNowPlayingInfo()
        }
        return true
    }

    @discardableResult
    public func addLayer(_ soundType: ProceduralSoundType) -> Bool {
        guard storeManager.canUseSound(soundType) else { return false }
        guard !layers.contains(where: { $0.soundType == soundType }) else { return true }
        guard layers.count < maxAllowedLayers else { return false }
        layers.append(SoundLayerConfig(soundType: soundType))
        activeMixID = nil
        activeMixTitle = buildMixTitle()
        syncRenderConfiguration()
        updateNowPlayingInfo()
        return true
    }

    public func removeLayer(id: UUID) {
        guard layers.count > 1 else { return }
        layers.removeAll { $0.id == id }
        activeMixID = nil
        activeMixTitle = buildMixTitle()
        syncRenderConfiguration()
        updateNowPlayingInfo()
    }

    public func setLayerVolume(id: UUID, volume: Double) {
        guard let idx = layers.firstIndex(where: { $0.id == id }) else { return }
        layers[idx].volume = min(1.0, max(0.0, volume))
        syncRenderConfiguration()
    }

    public func toggleLayerMute(id: UUID) {
        guard let idx = layers.firstIndex(where: { $0.id == id }) else { return }
        layers[idx].isMuted.toggle()
        syncRenderConfiguration()
    }

    public func updateLayerEQ(id: UUID, lowGainDB: Double, midGainDB: Double, highGainDB: Double) {
        guard storeManager.canUseToneEQ(),
              let idx = layers.firstIndex(where: { $0.id == id }) else { return }
        layers[idx].lowGainDB = min(AppConstants.maxEQGainDB, max(AppConstants.minEQGainDB, lowGainDB))
        layers[idx].midGainDB = min(AppConstants.maxEQGainDB, max(AppConstants.minEQGainDB, midGainDB))
        layers[idx].highGainDB = min(AppConstants.maxEQGainDB, max(AppConstants.minEQGainDB, highGainDB))
        syncRenderConfiguration()
    }

    public func applyEQPreset(id: UUID, preset: ToneEQPreset) {
        guard storeManager.canUseToneEQ(),
              let idx = layers.firstIndex(where: { $0.id == id }) else { return }
        layers[idx].applyEQPreset(preset)
        syncRenderConfiguration()
    }

    public func setMasterVolume(_ volume: Double) {
        masterVolume = min(1.0, max(0.0, volume))
        syncRenderConfiguration()
    }

    public func loadMix(_ mix: SavedSoundMix, startPlayback: Bool = true) -> Bool {
        let containsProOnlySound = mix.layers.contains { !storeManager.canUseSound($0.soundType) }
        guard storeManager.canUsePreset(
            category: mix.category,
            layerCount: mix.layerCount,
            isProOnly: mix.isProOnly || containsProOnlySound
        ) else {
            return false
        }
        let limitedLayers = Array(mix.layers.prefix(maxAllowedLayers))
        layers = limitedLayers.isEmpty ? [SoundLayerConfig(soundType: .pinkNoise)] : limitedLayers
        masterVolume = min(1.0, max(0.0, mix.masterVolume))
        activeMixID = mix.id
        activeMixTitle = mix.title
        activeCategory = mix.category
        fadeOutSeconds = mix.fadeOutSeconds

        if mix.defaultTimerMinutes > 0 {
            let secs = TimeInterval(mix.defaultTimerMinutes * 60)
            setSleepTimer(seconds: secs)
        } else {
            setSleepTimer(seconds: nil)
        }

        mix.lastPlayedAt = Date()
        syncRenderConfiguration()
        if startPlayback {
            play()
        } else {
            updateNowPlayingInfo()
        }
        return true
    }

    /// Enforces tier layer caps cleanly if Pro status changes (e.g. test toggle or expired subscription).
    public func enforceEntitlementTierLimits() {
        let cap = maxAllowedLayers
        if layers.count > cap {
            layers = Array(layers.prefix(cap))
        }
        if !storeManager.isPro {
            let allowed = layers.filter { storeManager.canUseSound($0.soundType) }
            if allowed.isEmpty {
                layers = [SoundLayerConfig(soundType: .pinkNoise)]
            } else if allowed.count != layers.count {
                layers = allowed
            }
        }
        if !storeManager.canUseToneEQ() {
            for idx in layers.indices {
                layers[idx].lowGainDB = 0.0
                layers[idx].midGainDB = 0.0
                layers[idx].highGainDB = 0.0
            }
        }
        activeMixTitle = buildMixTitle()
        syncRenderConfiguration()
    }

    // MARK: - Playback & Smooth Fade Controls

    public func togglePlayPause() {
        if isPlaying {
            pauseWithFade(duration: min(1.5, fadeOutSeconds), recordSession: false)
        } else {
            play()
        }
    }

    public func play() {
        let wasIdle = !isPlaying && !isFadingOut
        lastErrorMessage = nil
        wasPlayingBeforeInterruption = false
        installLifecycleObserversIfNeeded()
        configureRemoteCommandsIfNeeded()
        configureAudioSession()

        if layers.isEmpty {
            layers = [SoundLayerConfig(soundType: .pinkNoise)]
        }

        isFadingOut = false
        pendingFadeStopEpoch = 0
        fadeStopIsNaturalCompletion = false
        fadeStopFallbackDeadline = nil
        syncRenderConfiguration()

        do {
            try startAudioEngineIfNeeded()
        } catch {
            lastErrorMessage = error.localizedDescription
        }

        isPlaying = true
        if activeSessionStartDate == nil {
            activeSessionStartDate = Date()
        }
        if let remaining = timerRemainingSeconds, remaining > 0 {
            timerEndDate = Date().addingTimeInterval(remaining)
        }

        _ = renderController.scheduleFade(
            from: wasIdle ? 0.0 : nil,
            to: 1.0,
            durationSeconds: fadeInSeconds,
            curve: fadeCurve,
            stopPlaybackAtEnd: false
        )

        startTickLoopIfNeeded()
        updateNowPlayingInfo()
    }

    public func pauseWithFade(duration: TimeInterval? = nil, recordSession: Bool = false) {
        guard isPlaying || isFadingOut else { return }
        let fadeDuration = max(0.05, duration ?? min(2.0, fadeOutSeconds))
        let preserveNaturalFlag = isFadingOut && fadeStopIsNaturalCompletion && !recordSession
        isFadingOut = true
        if !preserveNaturalFlag {
            fadeStopIsNaturalCompletion = false
        }
        fadeStopFallbackDeadline = Date().addingTimeInterval(fadeDuration + 0.5)
        pendingFadeStopEpoch = renderController.scheduleFade(
            from: nil,
            to: 0.0,
            durationSeconds: fadeDuration,
            curve: fadeCurve,
            stopPlaybackAtEnd: true
        )

        if recordSession {
            finalizeSessionIfNeeded(completedNaturally: false)
        }
        startTickLoopIfNeeded()
        updateNowPlayingInfo()
    }

    public func stopImmediately(recordSession: Bool = false) {
        if recordSession {
            finalizeSessionIfNeeded(completedNaturally: false)
        } else {
            activeSessionStartDate = nil
        }

        if let endDate = timerEndDate {
            timerRemainingSeconds = max(0.0, endDate.timeIntervalSinceNow)
        }
        isPlaying = false
        isFadingOut = false
        pendingFadeStopEpoch = 0
        fadeStopIsNaturalCompletion = false
        fadeStopFallbackDeadline = nil
        liveLevelNormalized = 0.0
        currentEnvelopeGain = 0.0
        timerEndDate = nil

        renderController.stopImmediate()
        audioEngine?.pause()
        stopTickLoop()
        updateNowPlayingInfo()
    }

    // MARK: - Sleep Timer Controls

    public func setSleepTimer(preset: SleepTimerPreset) {
        setSleepTimer(seconds: preset.durationSeconds)
    }

    public func setSleepTimer(seconds: TimeInterval?) {
        let wasFadingOut = isFadingOut
        if let seconds, seconds > 0 {
            timerTotalSeconds = seconds
            timerRemainingSeconds = seconds
            timerEndDate = isPlaying ? Date().addingTimeInterval(seconds) : nil
        } else {
            timerTotalSeconds = nil
            timerRemainingSeconds = nil
            timerEndDate = nil
        }
        isFadingOut = false
        pendingFadeStopEpoch = 0
        fadeStopIsNaturalCompletion = false
        fadeStopFallbackDeadline = nil
        if wasFadingOut && isPlaying {
            _ = renderController.scheduleFade(
                from: nil,
                to: 1.0,
                durationSeconds: 1.5,
                curve: fadeCurve,
                stopPlaybackAtEnd: false
            )
        }
        updateNowPlayingInfo()
    }

    public func addMinutesToTimer(_ minutes: Int) {
        let delta = TimeInterval(minutes * 60)
        let baseRemaining = timerRemainingSeconds ?? 0
        let updated = max(60, baseRemaining + delta)
        timerRemainingSeconds = updated
        timerTotalSeconds = max(timerTotalSeconds ?? updated, updated)
        if isPlaying {
            timerEndDate = Date().addingTimeInterval(updated)
        }
        if isFadingOut {
            // Cancel an active fade-out smoothly back to 1.0 when user adds time.
            isFadingOut = false
            pendingFadeStopEpoch = 0
            fadeStopIsNaturalCompletion = false
            fadeStopFallbackDeadline = nil
            _ = renderController.scheduleFade(
                from: nil,
                to: 1.0,
                durationSeconds: 1.5,
                curve: fadeCurve,
                stopPlaybackAtEnd: false
            )
        }
        updateNowPlayingInfo()
    }

    /// Advances timer state deterministically (also callable from unit tests).
    public func advanceTimerTick(now: Date = Date()) {
        let telemetry = renderController.readTelemetry()
        liveLevelNormalized = min(1.0, max(0.0, telemetry.rmsLevel * 2.4))
        currentEnvelopeGain = telemetry.currentEnvelopeGain

        if pendingFadeStopEpoch > 0 {
            if telemetry.completedFadeStopEpoch >= pendingFadeStopEpoch {
                let endedNaturally = fadeStopIsNaturalCompletion
                completeFadeStop(completedNaturally: endedNaturally)
                return
            }
            if let deadline = fadeStopFallbackDeadline, now >= deadline {
                let endedNaturally = fadeStopIsNaturalCompletion
                completeFadeStop(completedNaturally: endedNaturally)
                return
            }
        }

        guard isPlaying else { return }

        if let endDate = timerEndDate {
            let remaining = max(0.0, endDate.timeIntervalSince(now))
            timerRemainingSeconds = remaining

            if !isFadingOut && remaining <= fadeOutSeconds {
                isFadingOut = true
                fadeStopIsNaturalCompletion = true
                let rampDuration = max(0.25, min(fadeOutSeconds, remaining))
                fadeStopFallbackDeadline = now.addingTimeInterval(rampDuration + 0.5)
                pendingFadeStopEpoch = renderController.scheduleFade(
                    from: nil,
                    to: 0.0,
                    durationSeconds: rampDuration,
                    curve: fadeCurve,
                    stopPlaybackAtEnd: true
                )
            }

            if remaining <= 0.0 && !isFadingOut {
                completeFadeStop(completedNaturally: true)
            }
        }
    }

    // MARK: - Internal Engine & Lifecycle

    private func completeFadeStop(completedNaturally: Bool) {
        if completedNaturally {
            finalizeSessionIfNeeded(completedNaturally: true)
        } else {
            activeSessionStartDate = nil
        }

        if let endDate = timerEndDate {
            timerRemainingSeconds = max(0.0, endDate.timeIntervalSinceNow)
        }
        isPlaying = false
        isFadingOut = false
        pendingFadeStopEpoch = 0
        fadeStopIsNaturalCompletion = false
        fadeStopFallbackDeadline = nil
        liveLevelNormalized = 0.0
        currentEnvelopeGain = 0.0
        timerEndDate = nil

        if completedNaturally, let total = timerTotalSeconds {
            timerRemainingSeconds = total
        }

        renderController.stopImmediate()
        audioEngine?.pause()
        stopTickLoop()
        updateNowPlayingInfo()
    }

    private func finalizeSessionIfNeeded(completedNaturally: Bool) {
        guard let start = activeSessionStartDate else { return }
        activeSessionStartDate = nil

        let end = Date()
        let actual = max(0, end.timeIntervalSince(start))
        guard actual >= 5.0 || completedNaturally else { return }

        let summary = layers
            .filter { !$0.isMuted }
            .map { $0.soundType.localizedTitle() }
            .joined(separator: " + ")

        let session = SleepTimerSession(
            mixID: activeMixID,
            mixTitle: activeMixTitle,
            category: activeCategory,
            layerCount: max(1, activeLayerCount),
            layerSummary: summary.isEmpty ? ProceduralSoundType.pinkNoise.localizedTitle() : summary,
            startedAt: start,
            endedAt: end,
            plannedDurationSeconds: timerTotalSeconds ?? actual,
            actualDurationSeconds: max(1.0, actual),
            fadeOutSeconds: fadeOutSeconds,
            completedNaturally: completedNaturally,
            isDemo: false
        )
        onSessionCompleted?(session)
    }

    private func syncRenderConfiguration() {
        renderController.updateMixer(
            layers: layers,
            masterVolume: masterVolume,
            isPlaying: isPlaying || isFadingOut
        )
    }

    private func buildMixTitle(locale: Locale = L10n.activeLocale) -> String {
        let active = layers.filter { !$0.isMuted }
        let source = active.isEmpty ? layers : active
        if source.count == 1, let first = source.first {
            return first.soundType.localizedTitle(locale: locale)
        }
        let names = source.prefix(2).map { $0.soundType.localizedTitle(locale: locale) }
        if source.count > 2 {
            return "\(names.joined(separator: " + ")) +\(source.count - 2)"
        }
        return names.joined(separator: " + ")
    }

    public func refreshLocalizedActiveMixTitleIfNeeded(
        locale: Locale = L10n.activeLocale,
        modelContext: ModelContext? = nil
    ) {
        if let activeMixID, let modelContext {
            let mixes = (try? modelContext.fetch(FetchDescriptor<SavedSoundMix>())) ?? []
            if let match = mixes.first(where: { $0.id == activeMixID && $0.isBuiltInPreset }) {
                activeMixTitle = match.title
            }
        } else if activeMixID == nil {
            activeMixTitle = buildMixTitle(locale: locale)
        }
        updateNowPlayingInfo()
    }

    public func reapplyAudioSessionIfNeeded() {
        guard isPlaying || isFadingOut else { return }
        configureAudioSession()
    }

    private func configureAudioSession() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        let options: AVAudioSession.CategoryOptions = preferences.mixWithOtherAudio ? [.mixWithOthers] : []
        do {
            try session.setCategory(.playback, mode: .default, options: options)
            try session.setActive(true)
        } catch {
            lastErrorMessage = error.localizedDescription
        }
        #endif
    }

    private func startAudioEngineIfNeeded() throws {
        if let engine = audioEngine, engine.isRunning {
            return
        }

        let engine = audioEngine ?? AVAudioEngine()
        let mainMixer = engine.mainMixerNode
        let mixerFormat = mainMixer.outputFormat(forBus: 0)
        let renderFormat: AVAudioFormat
        if mixerFormat.sampleRate > 0 && mixerFormat.channelCount >= 1 {
            renderFormat = AVAudioFormat(
                standardFormatWithSampleRate: mixerFormat.sampleRate,
                channels: min(2, max(1, mixerFormat.channelCount))
            ) ?? mixerFormat
        } else {
            renderFormat = AVAudioFormat(
                standardFormatWithSampleRate: AppConstants.defaultSampleRate,
                channels: 2
            )!
        }

        if let existingNode = sourceNode {
            engine.detach(existingNode)
            self.sourceNode = nil
        }

        let node = renderController.makeAudioSourceNode(format: renderFormat)
        engine.attach(node)
        engine.connect(node, to: mainMixer, format: renderFormat)
        do {
            engine.prepare()
            try engine.start()
        } catch {
            engine.detach(node)
            throw error
        }

        self.audioEngine = engine
        self.sourceNode = node
    }

    private func rebuildAudioEngineAfterConfigChange() {
        let wasActive = isPlaying || isFadingOut
        if let existingNode = sourceNode, let engine = audioEngine {
            engine.stop()
            engine.detach(existingNode)
        } else {
            audioEngine?.stop()
        }
        sourceNode = nil
        audioEngine = nil

        guard wasActive else { return }
        configureAudioSession()
        do {
            try startAudioEngineIfNeeded()
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    private func startTickLoopIfNeeded() {
        guard tickTask == nil else { return }
        tickTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(120))
                guard let self, !Task.isCancelled else { break }
                self.advanceTimerTick(now: Date())
                if !self.isPlaying && !self.isFadingOut {
                    break
                }
            }
            self?.tickTask = nil
        }
    }

    private func stopTickLoop() {
        tickTask?.cancel()
        tickTask = nil
    }

    // MARK: - Interruption, Route Change & Remote Commands

    private func installLifecycleObserversIfNeeded() {
        guard !observersInstalled else { return }
        observersInstalled = true

        #if os(iOS)
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            let typeRaw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsRaw = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            Task { @MainActor [weak self] in
                self?.handleAudioInterruption(typeRaw: typeRaw, optionsRaw: optionsRaw)
            }
        }

        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            let reasonRaw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            Task { @MainActor [weak self] in
                self?.handleRouteChange(reasonRaw: reasonRaw)
            }
        }
        #endif

        configChangeObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.rebuildAudioEngineAfterConfigChange()
            }
        }
    }

    private func handleAudioInterruption(typeRaw: UInt?, optionsRaw: UInt) {
        #if os(iOS)
        guard let typeRaw, let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else { return }
        switch type {
        case .began:
            wasPlayingBeforeInterruption = isPlaying
            if isPlaying {
                stopImmediately(recordSession: false)
            }
        case .ended:
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw)
            let shouldResume = wasPlayingBeforeInterruption && options.contains(.shouldResume)
            wasPlayingBeforeInterruption = false
            if shouldResume {
                play()
            }
        @unknown default:
            break
        }
        #endif
    }

    private func handleRouteChange(reasonRaw: UInt?) {
        #if os(iOS)
        guard let reasonRaw, let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw) else { return }
        if reason == .oldDeviceUnavailable && isPlaying {
            // Pause gently if headphones or Bluetooth output disconnects at night.
            pauseWithFade(duration: 0.25, recordSession: false)
        }
        #endif
    }

    private func configureRemoteCommandsIfNeeded() {
        guard !remoteCommandsConfigured else { return }
        remoteCommandsConfigured = true

        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.togglePlayPauseCommand.isEnabled = true
        center.stopCommand.isEnabled = true

        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.play()
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.pauseWithFade(duration: 1.0, recordSession: false)
            }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.togglePlayPause()
            }
            return .success
        }
        center.stopCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stopImmediately(recordSession: true)
            }
            return .success
        }
    }

    public func updateNowPlayingInfo() {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: activeMixTitle,
            MPMediaItemPropertyArtist: AppConstants.appName,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
            MPNowPlayingInfoPropertyIsLiveStream: timerTotalSeconds == nil
        ]
        let liveRemaining: TimeInterval? = if isPlaying, let endDate = timerEndDate {
            max(0.0, endDate.timeIntervalSinceNow)
        } else {
            timerRemainingSeconds
        }
        if let total = timerTotalSeconds, let remaining = liveRemaining {
            info[MPMediaItemPropertyPlaybackDuration] = total
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = max(0, total - remaining)
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
