import AVFoundation
import Foundation
import MediaPlayer
import Observation
import SwiftData
#if os(iOS)
import UIKit
#endif

public enum AuditionTarget: Equatable, Sendable {
    case singleSound(ProceduralSoundType)
    case draftMix
}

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

    // 15-Second Live Preview State for Locked Pro Sounds
    public var previewingProSound: ProceduralSoundType? = nil
    public var previewRemainingSeconds: TimeInterval = 0.0
    public var lastPreviewedProSound: ProceduralSoundType? = nil
    public var showProPreviewEndedBanner: Bool = false

    // Picker / Save-Mix Sheet Audition State
    public var activeAudition: AuditionTarget? = nil
    public var auditionRemainingSeconds: TimeInterval? = nil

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
    private var memoryWarningObserver: NSObjectProtocol?
    private var remoteCommandsConfigured = false
    private var wasPlayingBeforeInterruption = false

    // Preview restore state
    private var previewEndDate: Date? = nil
    private var prePreviewLayers: [SoundLayerConfig]? = nil
    private var prePreviewMixID: UUID? = nil
    private var prePreviewMixTitle: String? = nil
    private var prePreviewCategory: PresetCategory? = nil

    // Audition restore state
    private struct PreAuditionSnapshot {
        let layers: [SoundLayerConfig]
        let masterVolume: Double
        let activeMixID: UUID?
        let activeMixTitle: String
        let activeCategory: PresetCategory
        let wasPlaying: Bool
        let timerRemainingSeconds: TimeInterval?
    }
    private var auditionEndDate: Date? = nil
    private var preAuditionSnapshot: PreAuditionSnapshot? = nil

    // Bundled .m4a decode LRU cache (max 8 active/recent stereo buffers)
    private var sampleBufferCache: [ProceduralSoundType: StereoLoopBuffer] = [:]
    private var sampleCacheOrder: [ProceduralSoundType] = []
    private var loadingTasks: [ProceduralSoundType: Task<Void, Never>] = [:]
    private let maxCachedSampleBuffers = 8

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
        if !isPlaying && timerEndDate == nil && previewingProSound == nil {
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

    // MARK: - Layer, Preview & EQ Management

    public func isAuditioning(sound: ProceduralSoundType) -> Bool {
        activeAudition == .singleSound(sound) && isPlaying && !isFadingOut
    }

    public var isAuditioningDraftMix: Bool {
        activeAudition == .draftMix && isPlaying && !isFadingOut
    }

    public func startAudition(sound: ProceduralSoundType, now: Date = Date()) {
        if activeAudition == .singleSound(sound) && (isPlaying || isFadingOut) {
            stopAudition(restorePrevious: true)
            return
        }

        captureAuditionSnapshotIfNeeded(now: now)
        activeAudition = .singleSound(sound)

        if !storeManager.canUseSound(sound) {
            auditionRemainingSeconds = AppConstants.proPreviewDurationSeconds
            auditionEndDate = now.addingTimeInterval(AppConstants.proPreviewDurationSeconds)
        } else {
            auditionRemainingSeconds = nil
            auditionEndDate = nil
        }

        layers = [SoundLayerConfig(soundType: sound, volume: 0.85)]
        activeMixID = nil
        activeMixTitle = sound.localizedTitle()
        play()
    }

    public func startAudition(draftLayers: [SoundLayerConfig], masterVolume: Double, now: Date = Date()) {
        guard !draftLayers.isEmpty else { return }

        if activeAudition == .draftMix && (isPlaying || isFadingOut) {
            stopAudition(restorePrevious: true)
            return
        }

        captureAuditionSnapshotIfNeeded(now: now)
        activeAudition = .draftMix

        if !storeManager.isPro && (draftLayers.count > 1 || draftLayers.contains(where: { !storeManager.canUseSound($0.soundType) })) {
            auditionRemainingSeconds = AppConstants.proPreviewDurationSeconds
            auditionEndDate = now.addingTimeInterval(AppConstants.proPreviewDurationSeconds)
        } else {
            auditionRemainingSeconds = nil
            auditionEndDate = nil
        }

        layers = draftLayers
        self.masterVolume = min(1.0, max(0.0, masterVolume))
        activeMixID = nil
        play()
    }

    public func updateDraftMixAudition(layers updatedLayers: [SoundLayerConfig], masterVolume updatedVolume: Double) {
        guard activeAudition == .draftMix, isPlaying, !updatedLayers.isEmpty else { return }
        layers = updatedLayers
        masterVolume = min(1.0, max(0.0, updatedVolume))
        syncRenderConfiguration()
    }

    public func stopAudition(restorePrevious: Bool = true) {
        guard activeAudition != nil || preAuditionSnapshot != nil else { return }

        let snapshot = preAuditionSnapshot
        clearAuditionState()

        if restorePrevious, let snapshot {
            layers = snapshot.layers
            masterVolume = snapshot.masterVolume
            activeMixID = snapshot.activeMixID
            activeMixTitle = snapshot.activeMixTitle
            activeCategory = snapshot.activeCategory
            timerRemainingSeconds = snapshot.timerRemainingSeconds
            if snapshot.wasPlaying {
                play()
            } else {
                stopImmediately(recordSession: false)
                syncRenderConfiguration()
            }
        } else {
            stopImmediately(recordSession: false)
        }
    }

    private func captureAuditionSnapshotIfNeeded(now: Date) {
        guard preAuditionSnapshot == nil else { return }
        if previewingProSound != nil {
            cancelProPreview(restorePreviousFreeLayer: true)
        }
        let preservedRemaining = timerEndDate.map { max(0.0, $0.timeIntervalSince(now)) } ?? timerRemainingSeconds
        preAuditionSnapshot = PreAuditionSnapshot(
            layers: layers,
            masterVolume: masterVolume,
            activeMixID: activeMixID,
            activeMixTitle: activeMixTitle,
            activeCategory: activeCategory,
            wasPlaying: isPlaying && !isFadingOut,
            timerRemainingSeconds: preservedRemaining
        )
        timerRemainingSeconds = preservedRemaining
        timerEndDate = nil
    }

    private func clearAuditionState() {
        activeAudition = nil
        auditionEndDate = nil
        auditionRemainingSeconds = nil
        preAuditionSnapshot = nil
    }

    /// Selects or toggles a sound.
    /// Free users tapping a Pro sound start a live 15-second Mixer preview; tapping an active preview stops cleanly.
    @discardableResult
    public func toggleSound(_ soundType: ProceduralSoundType, allowStacking: Bool = true) -> Bool {
        clearAuditionState()
        if !storeManager.canUseSound(soundType) {
            if previewingProSound == soundType && (isPlaying || isFadingOut) {
                stopImmediately(recordSession: false)
                cancelProPreview(restorePreviousFreeLayer: true)
            } else {
                startProSoundPreview(soundType)
            }
            return true
        }

        if previewingProSound != nil {
            cancelProPreview(restorePreviousFreeLayer: false)
        } else {
            showProPreviewEndedBanner = false
        }

        if let existingIndex = layers.firstIndex(where: { $0.soundType == soundType }) {
            if layers.count == 1 {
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

        if !allowStacking || maxAllowedLayers <= 1 {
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

    public func startProSoundPreview(_ soundType: ProceduralSoundType, now: Date = Date()) {
        clearAuditionState()
        guard !storeManager.canUseSound(soundType) else {
            _ = toggleSound(soundType, allowStacking: false)
            return
        }

        if previewingProSound == nil {
            let safeFreeLayers = layers.filter { storeManager.canUseSound($0.soundType) }
            prePreviewLayers = safeFreeLayers.isEmpty
                ? [SoundLayerConfig(soundType: .pinkNoise)]
                : Array(safeFreeLayers.prefix(1))
            prePreviewMixID = activeMixID
            prePreviewMixTitle = activeMixTitle
            prePreviewCategory = activeCategory
        }

        // Pause main sleep timer countdown while previewing so user's configured timer isn't consumed.
        if activeAudition != nil {
            if let aEnd = auditionEndDate {
                let rem = max(0.0, aEnd.timeIntervalSince(now))
                auditionRemainingSeconds = rem

                if !isFadingOut && rem <= 1.0 {
                    isFadingOut = true
                    fadeStopIsNaturalCompletion = false
                    let rampDuration = max(0.25, min(1.0, rem))
                    fadeStopFallbackDeadline = now.addingTimeInterval(rampDuration + 0.5)
                    pendingFadeStopEpoch = renderController.scheduleFade(
                        from: nil,
                        to: 0.0,
                        durationSeconds: rampDuration,
                        curve: fadeCurve,
                        stopPlaybackAtEnd: true
                    )
                } else if rem <= 0.0 && !isFadingOut {
                    completeFadeStop(completedNaturally: false)
                }
            }
            return
        }

        if let endDate = timerEndDate {
            timerRemainingSeconds = max(0.0, endDate.timeIntervalSince(now))
            timerEndDate = nil
        }

        layers = [SoundLayerConfig(soundType: soundType)]
        activeMixID = nil
        activeMixTitle = soundType.localizedTitle()
        activeCategory = .sleep
        previewingProSound = soundType
        previewRemainingSeconds = AppConstants.proPreviewDurationSeconds
        previewEndDate = now.addingTimeInterval(AppConstants.proPreviewDurationSeconds)
        showProPreviewEndedBanner = false
        lastPreviewedProSound = nil

        play()
    }

    public func cancelProPreview(restorePreviousFreeLayer: Bool) {
        let fallbackLayers = prePreviewLayers ?? [SoundLayerConfig(soundType: .pinkNoise)]
        let fallbackMixID = prePreviewMixID
        let fallbackTitle = prePreviewMixTitle
        let fallbackCategory = prePreviewCategory ?? .sleep

        previewingProSound = nil
        previewEndDate = nil
        previewRemainingSeconds = 0.0
        showProPreviewEndedBanner = false
        prePreviewLayers = nil
        prePreviewMixID = nil
        prePreviewMixTitle = nil
        prePreviewCategory = nil

        if restorePreviousFreeLayer {
            layers = fallbackLayers
            activeMixID = fallbackMixID
            activeCategory = fallbackCategory
            activeMixTitle = fallbackTitle ?? buildMixTitle()
            syncRenderConfiguration()
            updateNowPlayingInfo()
        }
    }

    public func dismissProPreviewEndedBanner() {
        showProPreviewEndedBanner = false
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
        clearAuditionState()
        let mixSounds = mix.layers.map(\.soundType)
        guard storeManager.canUsePreset(
            category: mix.category,
            layerCount: mix.layerCount,
            isProOnly: mix.isProOnly,
            sounds: mixSounds
        ) else {
            return false
        }

        if previewingProSound != nil {
            cancelProPreview(restorePreviousFreeLayer: false)
        } else {
            showProPreviewEndedBanner = false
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

    /// Enforces tier limits cleanly if Pro status changes (e.g. upgrading mid-preview or subscription expiration).
    public func enforceEntitlementTierLimits() {
        if storeManager.isPro {
            auditionEndDate = nil
            auditionRemainingSeconds = nil
            if previewingProSound != nil {
                previewingProSound = nil
                previewEndDate = nil
                previewRemainingSeconds = 0.0
                showProPreviewEndedBanner = false
                lastPreviewedProSound = nil
                prePreviewLayers = nil
                prePreviewMixID = nil
                prePreviewMixTitle = nil
                prePreviewCategory = nil

                if isFadingOut {
                    isFadingOut = false
                    pendingFadeStopEpoch = 0
                    fadeStopIsNaturalCompletion = false
                    fadeStopFallbackDeadline = nil
                    _ = renderController.scheduleFade(
                        from: nil,
                        to: 1.0,
                        durationSeconds: 0.75,
                        curve: fadeCurve,
                        stopPlaybackAtEnd: false
                    )
                }
                if isPlaying {
                    if activeSessionStartDate == nil {
                        activeSessionStartDate = Date()
                    }
                    if let remaining = timerRemainingSeconds, remaining > 0, timerEndDate == nil {
                        timerEndDate = Date().addingTimeInterval(remaining)
                    }
                }
                syncRenderConfiguration()
                updateNowPlayingInfo()
            }
            return
        }

        // Free tier enforcement (do not disrupt an explicitly active 15s preview or audition)
        if previewingProSound == nil && activeAudition == nil {
            let filtered = layers.filter { storeManager.canUseSound($0.soundType) }
            let cap = maxAllowedLayers
            if filtered.isEmpty {
                layers = [SoundLayerConfig(soundType: .pinkNoise)]
            } else {
                layers = Array(filtered.prefix(cap))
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
        if previewingProSound == nil && activeAudition == nil {
            if activeSessionStartDate == nil {
                activeSessionStartDate = Date()
            }
            if let remaining = timerRemainingSeconds, remaining > 0 {
                timerEndDate = Date().addingTimeInterval(remaining)
            }
        }

        let targetFadeIn = activeAudition != nil
            ? min(0.25, fadeInSeconds)
            : (previewingProSound != nil ? min(0.6, fadeInSeconds) : fadeInSeconds)
        _ = renderController.scheduleFade(
            from: wasIdle ? 0.0 : nil,
            to: 1.0,
            durationSeconds: targetFadeIn,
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

        if recordSession && previewingProSound == nil && activeAudition == nil {
            finalizeSessionIfNeeded(completedNaturally: false)
        }
        startTickLoopIfNeeded()
        updateNowPlayingInfo()
    }

    public func stopImmediately(recordSession: Bool = false) {
        if recordSession && previewingProSound == nil && activeAudition == nil {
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
            timerEndDate = (isPlaying && previewingProSound == nil) ? Date().addingTimeInterval(seconds) : nil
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
        if isPlaying && previewingProSound == nil {
            timerEndDate = Date().addingTimeInterval(updated)
        }
        if isFadingOut && previewingProSound == nil {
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

    /// Advances timer and preview state deterministically (also callable from unit tests).
    public func advanceTimerTick(now: Date = Date()) {
        renderController.drainRetiredBuffers(now: now)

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

        if previewingProSound != nil, let pEnd = previewEndDate {
            let rem = max(0.0, pEnd.timeIntervalSince(now))
            previewRemainingSeconds = rem

            if !isFadingOut && rem <= 1.5 {
                isFadingOut = true
                fadeStopIsNaturalCompletion = false
                let rampDuration = max(0.25, min(1.5, rem))
                fadeStopFallbackDeadline = now.addingTimeInterval(rampDuration + 0.5)
                pendingFadeStopEpoch = renderController.scheduleFade(
                    from: nil,
                    to: 0.0,
                    durationSeconds: rampDuration,
                    curve: fadeCurve,
                    stopPlaybackAtEnd: true
                )
            } else if rem <= 0.0 && !isFadingOut {
                completeFadeStop(completedNaturally: false)
            }
            return
        }

        if activeAudition != nil {
            if let aEnd = auditionEndDate {
                let rem = max(0.0, aEnd.timeIntervalSince(now))
                auditionRemainingSeconds = rem

                if !isFadingOut && rem <= 1.0 {
                    isFadingOut = true
                    fadeStopIsNaturalCompletion = false
                    let rampDuration = max(0.25, min(1.0, rem))
                    fadeStopFallbackDeadline = now.addingTimeInterval(rampDuration + 0.5)
                    pendingFadeStopEpoch = renderController.scheduleFade(
                        from: nil,
                        to: 0.0,
                        durationSeconds: rampDuration,
                        curve: fadeCurve,
                        stopPlaybackAtEnd: true
                    )
                } else if rem <= 0.0 && !isFadingOut {
                    completeFadeStop(completedNaturally: false)
                }
            }
            return
        }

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

    // MARK: - Internal Engine & Sample Buffer Cache

    private func completeFadeStop(completedNaturally: Bool) {
        if activeAudition != nil {
            let snapshot = preAuditionSnapshot
            clearAuditionState()
            activeSessionStartDate = nil

            if let snapshot {
                layers = snapshot.layers
                masterVolume = snapshot.masterVolume
                activeMixID = snapshot.activeMixID
                activeMixTitle = snapshot.activeMixTitle
                activeCategory = snapshot.activeCategory
                timerRemainingSeconds = snapshot.timerRemainingSeconds
                if snapshot.wasPlaying {
                    play()
                    return
                }
            }
        } else if let finishedPreview = previewingProSound {
            activeSessionStartDate = nil
            lastPreviewedProSound = finishedPreview
            showProPreviewEndedBanner = true

            layers = prePreviewLayers ?? [SoundLayerConfig(soundType: .pinkNoise)]
            activeMixID = prePreviewMixID
            activeCategory = prePreviewCategory ?? .sleep
            activeMixTitle = prePreviewMixTitle ?? buildMixTitle()

            previewingProSound = nil
            previewEndDate = nil
            previewRemainingSeconds = 0.0
            prePreviewLayers = nil
            prePreviewMixID = nil
            prePreviewMixTitle = nil
            prePreviewCategory = nil
        } else {
            if completedNaturally {
                finalizeSessionIfNeeded(completedNaturally: true)
            } else {
                activeSessionStartDate = nil
            }

            if let endDate = timerEndDate {
                timerRemainingSeconds = max(0.0, endDate.timeIntervalSinceNow)
            }
            if completedNaturally, let total = timerTotalSeconds {
                timerRemainingSeconds = total
            }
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
        syncRenderConfiguration()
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
        pushCurrentSampleBuffers()
        ensureSampleBuffersLoadedForCurrentLayers()
    }

    private func pushCurrentSampleBuffers() {
        var fixed = FixedSixLayers<SampleBufferSlot>(repeating: .empty, count: min(AppConstants.proMaxActiveLayers, layers.count))
        for (idx, layer) in layers.prefix(AppConstants.proMaxActiveLayers).enumerated() {
            let sound = layer.soundType
            if sound.isFieldRecording {
                let buf = sampleBufferCache[sound]
                fixed[idx] = SampleBufferSlot(soundType: sound, buffer: buf)
                if buf != nil {
                    touchCacheLRU(sound)
                }
            } else {
                fixed[idx] = SampleBufferSlot(soundType: sound, buffer: nil)
            }
        }
        renderController.updateSampleBuffers(fixed)
    }

    private func ensureSampleBuffersLoadedForCurrentLayers() {
        for layer in layers.prefix(AppConstants.proMaxActiveLayers) {
            let sound = layer.soundType
            guard let resourceName = sound.audioResourceName,
                  sampleBufferCache[sound] == nil,
                  loadingTasks[sound] == nil else {
                continue
            }

            let task = Task.detached(priority: .userInitiated) { [weak self] in
                let decoded = StereoLoopBuffer.loadFromBundle(resourceName: resourceName, bundle: .main)
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    self.loadingTasks[sound] = nil
                    if let decoded {
                        self.storeInSampleCache(decoded, for: sound)
                        self.pushCurrentSampleBuffers()
                    }
                }
            }
            loadingTasks[sound] = task
        }
    }

    private func touchCacheLRU(_ sound: ProceduralSoundType) {
        sampleCacheOrder.removeAll { $0 == sound }
        sampleCacheOrder.append(sound)
    }

    private func storeInSampleCache(_ buffer: StereoLoopBuffer, for sound: ProceduralSoundType) {
        sampleBufferCache[sound] = buffer
        touchCacheLRU(sound)

        let activeSounds = Set(layers.map(\.soundType))
        while sampleCacheOrder.count > maxCachedSampleBuffers {
            if let victimIndex = sampleCacheOrder.firstIndex(where: { !activeSounds.contains($0) }) {
                let victim = sampleCacheOrder.remove(at: victimIndex)
                sampleBufferCache.removeValue(forKey: victim)
            } else {
                break
            }
        }
    }

    private func handleMemoryWarning() {
        let activeSounds = Set(layers.map(\.soundType))
        sampleBufferCache = sampleBufferCache.filter { activeSounds.contains($0.key) }
        sampleCacheOrder.removeAll { !activeSounds.contains($0) }
        pushCurrentSampleBuffers()
        renderController.drainRetiredBuffers(now: Date().addingTimeInterval(1.0))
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

        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleMemoryWarning()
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
            MPNowPlayingInfoPropertyIsLiveStream: timerTotalSeconds == nil && previewingProSound == nil
        ]
        let liveRemaining: TimeInterval? = if previewingProSound != nil {
            previewRemainingSeconds
        } else if isPlaying, let endDate = timerEndDate {
            max(0.0, endDate.timeIntervalSinceNow)
        } else {
            timerRemainingSeconds
        }
        if let total = (previewingProSound != nil ? AppConstants.proPreviewDurationSeconds : timerTotalSeconds),
           let remaining = liveRemaining {
            info[MPMediaItemPropertyPlaybackDuration] = total
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = max(0, total - remaining)
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
