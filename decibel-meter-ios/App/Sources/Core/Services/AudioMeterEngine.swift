import AVFoundation
import Foundation
import Observation
import SwiftData

public enum MicrophoneAuthorizationStatus: String, Sendable {
    case notDetermined
    case authorized
    case denied
}

public struct LiveMeterPoint: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let elapsedSeconds: Double
    public let timestamp: Date
    public let decibels: Double
    public let weighting: FrequencyWeighting

    public init(
        id: UUID = UUID(),
        elapsedSeconds: Double,
        timestamp: Date = Date(),
        decibels: Double,
        weighting: FrequencyWeighting
    ) {
        self.id = id
        self.elapsedSeconds = elapsedSeconds
        self.timestamp = timestamp
        self.decibels = decibels
        self.weighting = weighting
    }
}

public struct NoiseExceedanceEvent: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let elapsedSeconds: Double
    public let peakDB: Double
    public let thresholdDB: Double
    public let weighting: FrequencyWeighting

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        elapsedSeconds: Double,
        peakDB: Double,
        thresholdDB: Double,
        weighting: FrequencyWeighting
    ) {
        self.id = id
        self.timestamp = timestamp
        self.elapsedSeconds = elapsedSeconds
        self.peakDB = peakDB
        self.thresholdDB = thresholdDB
        self.weighting = weighting
    }
}

private enum AudioMeterEngineError: Error {
    case unavailableAudioInput
}

/// Non-MainActor bridge isolating `AVAudioEngine` real-time I/O tap execution from `@MainActor`.
private final class AudioTapBridge: @unchecked Sendable {
    private let lock = NSLock()
    private var engine: AVAudioEngine?
    private var hasInstalledTap = false

    deinit {
        stop()
    }

    func start(onSamples: @escaping @Sendable ([Float], Double) -> Void) throws {
        stop()

        let audioEngine = AVAudioEngine()
        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw AudioMeterEngineError.unavailableAudioInput
        }

        inputNode.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
            guard let (samples, sampleRate) = Self.copySamples(from: buffer) else { return }
            onSamples(samples, sampleRate)
        }

        do {
            audioEngine.prepare()
            try audioEngine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            throw error
        }

        lock.lock()
        self.engine = audioEngine
        self.hasInstalledTap = true
        lock.unlock()
    }

    func stop() {
        lock.lock()
        let activeEngine = self.engine
        let tapActive = self.hasInstalledTap
        self.engine = nil
        self.hasInstalledTap = false
        lock.unlock()

        guard let activeEngine else { return }
        if tapActive {
            activeEngine.inputNode.removeTap(onBus: 0)
        }
        if activeEngine.isRunning {
            activeEngine.stop()
        }
    }

    private static func copySamples(from buffer: AVAudioPCMBuffer) -> ([Float], Double)? {
        guard let channelData = buffer.floatChannelData else { return nil }
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return nil }
        let pointer = channelData[0]
        let samples = Array(UnsafeBufferPointer(start: pointer, count: frameCount))
        return (samples, buffer.format.sampleRate)
    }
}

@MainActor
@Observable
public final class AudioMeterEngine {
    public static let shared = AudioMeterEngine()

    public var authorizationStatus: MicrophoneAuthorizationStatus = .notDetermined
    public var isRunning: Bool = false
    public var isDemoMode: Bool = false
    public var isRecordingSession: Bool = false
    public var demoScenario: DemoSignalScenario = .officeConversation
    public var weighting: FrequencyWeighting = .aWeighted
    public var responseSpeed: MeterResponseSpeed = .fast
    public var calibrationOffsetDB: Double = 0.0
    public var monitorThresholdDB: Double = AppConstants.defaultMonitorThresholdDB
    public var monitorAlertsEnabled: Bool = false

    public var currentDB: Double = AppConstants.minDisplayDB
    public var minDB: Double = 0.0
    public var avgDB: Double = 0.0
    public var maxDB: Double = 0.0
    public var laeqDB: Double = 0.0
    public var currentZone: NoiseExposureZone = .quiet
    public var bandLevels: [AcousticBandLevel] = AcousticDSP.placeholderBands()
    public var waveformBars: [Double] = Array(repeating: 0.06, count: 28)
    public var liveHistoryPoints: [LiveMeterPoint] = []
    public var exceedanceEvents: [NoiseExceedanceEvent] = []
    public var recordedDurationSeconds: TimeInterval = 0
    public var recordedSamplesCount: Int = 0
    public var lastErrorMessage: String? = nil

    public var recordingLAeqDB: Double {
        let samples = sessionSamples.map(\.db) + sessionBucketValues
        guard !samples.isEmpty else { return currentDB }
        return AcousticDSP.laeq(fromSamples: samples)
    }

    public var recordingMaxDB: Double {
        var peak = sessionSamples.map(\.peakDB).max() ?? 0.0
        if currentSecondPeakDB > peak {
            peak = currentSecondPeakDB
        }
        return peak > 0 ? peak : currentDB
    }

    private let tapBridge = AudioTapBridge()
    private var demoTask: Task<Void, Never>?
    private var lastFrameDate: Date?
    private var meterStartDate: Date?
    private var lastSampleBucketSecond: Int = -1
    private var lastExceedanceAt: Date?
    private var wasInterruptedWhileRunningLive: Bool = false
    private var isRestartingAfterRouteChange: Bool = false
    nonisolated(unsafe) private var audioSessionObservers: [NSObjectProtocol] = []

    // Live statistics accumulators
    private var allLiveDBValues: [Double] = []
    private var liveSumDB: Double = 0.0

    // Recording session accumulators
    private var sessionStartDate: Date?
    private var sessionSamples: [(elapsed: Double, timestamp: Date, db: Double, peakDB: Double, isExceedance: Bool)] = []
    private var sessionLastBucketSecond: Int = -1
    private var sessionBucketValues: [Double] = []
    private var sessionExceedanceCount: Int = 0
    private var currentSecondPeakDB: Double = 0.0

    public init() {
        refreshPermissionStatus()
        registerAudioSessionObservers()
    }

    deinit {
        for observer in audioSessionObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    public func syncFromPreferences(_ preferences: AppPreferences) {
        weighting = preferences.preferredWeighting
        responseSpeed = preferences.preferredResponseSpeed
        calibrationOffsetDB = preferences.calibrationOffsetDB
        monitorThresholdDB = preferences.monitorThresholdDB
        demoScenario = preferences.demoScenario
    }

    public func refreshPermissionStatus() {
        #if os(iOS)
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            authorizationStatus = .authorized
        case .denied:
            authorizationStatus = .denied
        case .undetermined:
            authorizationStatus = .notDetermined
        @unknown default:
            authorizationStatus = .notDetermined
        }
        #else
        authorizationStatus = .denied
        #endif
    }

    public func requestMicrophonePermission() async -> Bool {
        #if os(iOS)
        let granted = await AVAudioApplication.requestRecordPermission()
        refreshPermissionStatus()
        return granted
        #else
        refreshPermissionStatus()
        return false
        #endif
    }

    public func startLiveMeter(preferDemoIfDenied: Bool = false) async {
        lastErrorMessage = nil
        refreshPermissionStatus()

        if authorizationStatus == .notDetermined {
            _ = await requestMicrophonePermission()
        }

        guard authorizationStatus == .authorized else {
            if preferDemoIfDenied {
                startDemoMode(scenario: demoScenario)
            } else {
                tapBridge.stop()
                stopDemoTaskOnly()
                isDemoMode = false
                isRunning = false
                lastErrorMessage = L10n.tr("Microphone access is required for live sound measurement. Enable permission in Settings or launch Demo Audio Signal.")
            }
            return
        }

        stopDemoTaskOnly()
        isDemoMode = false
        wasInterruptedWhileRunningLive = false
        lastErrorMessage = nil

        do {
            #if os(iOS)
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: [])
            try session.setActive(true)
            #endif

            if meterStartDate == nil {
                meterStartDate = Date()
            }
            lastFrameDate = nil

            try tapBridge.start { [weak self] samples, sampleRate in
                Task { @MainActor [weak self] in
                    self?.processCapturedSamples(samples, sampleRate: sampleRate)
                }
            }
            isRunning = true
        } catch {
            tapBridge.stop()
            if preferDemoIfDenied {
                startDemoMode(scenario: demoScenario)
            } else {
                isRunning = false
                lastErrorMessage = L10n.tr("Could not start live microphone input. Using Demo Audio Signal works offline in Simulator.")
            }
        }
    }

    public func handleAppBecameActive() async {
        refreshPermissionStatus()
        guard authorizationStatus == .authorized, !isDemoMode else { return }
        if lastErrorMessage != nil || (wasInterruptedWhileRunningLive && !isRunning) {
            lastErrorMessage = nil
            wasInterruptedWhileRunningLive = false
            await startLiveMeter(preferDemoIfDenied: false)
        }
    }

    public func startDemoMode(scenario: DemoSignalScenario? = nil) {
        if let scenario {
            demoScenario = scenario
        }
        lastErrorMessage = nil
        tapBridge.stop()
        stopDemoTaskOnly()

        isDemoMode = true
        isRunning = true
        if meterStartDate == nil {
            meterStartDate = Date()
        }
        lastFrameDate = nil

        demoTask = Task { [weak self] in
            var phase = 0.0
            let frameCount = 2048
            let sampleRate = 48_000.0
            while !Task.isCancelled {
                guard let self, self.isRunning, self.isDemoMode else { break }
                let samples = Self.synthesizeDemoPCMFrame(
                    scenario: self.demoScenario,
                    phase: phase,
                    frameCount: frameCount,
                    sampleRate: sampleRate
                )
                phase += Double(frameCount) / sampleRate
                self.processCapturedSamples(samples, sampleRate: sampleRate)
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    public func stopMeter() {
        tapBridge.stop()
        stopDemoTaskOnly()
        isRunning = false
        isDemoMode = false
        wasInterruptedWhileRunningLive = false
        lastFrameDate = nil

        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        #endif
    }

    public func resetLiveStats() {
        allLiveDBValues.removeAll()
        liveSumDB = 0.0
        minDB = 0.0
        avgDB = 0.0
        maxDB = 0.0
        laeqDB = 0.0
        liveHistoryPoints.removeAll()
        exceedanceEvents.removeAll()
        meterStartDate = isRunning ? Date() : nil
        lastSampleBucketSecond = -1
        lastExceedanceAt = nil
    }

    public func startRecordingSession() {
        if !isRunning {
            if authorizationStatus == .authorized || authorizationStatus == .notDetermined {
                Task { @MainActor [weak self] in
                    await self?.startLiveMeter(preferDemoIfDenied: true)
                }
            } else {
                startDemoMode(scenario: demoScenario)
            }
        }
        sessionStartDate = Date()
        sessionSamples.removeAll()
        sessionBucketValues.removeAll()
        sessionLastBucketSecond = -1
        sessionExceedanceCount = 0
        currentSecondPeakDB = 0.0
        recordedDurationSeconds = 0
        recordedSamplesCount = 0
        isRecordingSession = true
    }

    public func cancelRecordingSession() {
        isRecordingSession = false
        sessionStartDate = nil
        sessionSamples.removeAll()
        sessionBucketValues.removeAll()
        sessionLastBucketSecond = -1
        sessionExceedanceCount = 0
        recordedDurationSeconds = 0
        recordedSamplesCount = 0
    }

    @discardableResult
    public func finishAndSaveSession(
        title: String,
        locationLabel: String = "",
        preset: AcousticEnvironmentPreset = .custom,
        notes: String = "",
        into context: ModelContext
    ) -> NoiseSession? {
        guard isRecordingSession else { return nil }
        flushCurrentRecordingBucket(forceAt: Date())

        let start = sessionStartDate ?? Date()
        let end = Date()
        let duration = max(1.0, end.timeIntervalSince(start))

        let dbs = sessionSamples.map(\.db)
        let resolvedMin = dbs.min() ?? currentDB
        let resolvedMax = sessionSamples.map(\.peakDB).max() ?? currentDB
        let resolvedAvg = dbs.isEmpty ? currentDB : (dbs.reduce(0, +) / Double(dbs.count))
        let resolvedLAeq = dbs.isEmpty ? currentDB : AcousticDSP.laeq(fromSamples: dbs)

        let doseSlices: [(decibels: Double, durationSeconds: TimeInterval)]
        if sessionSamples.isEmpty {
            doseSlices = [(decibels: resolvedLAeq, durationSeconds: duration)]
        } else {
            let sliceDuration = duration / Double(sessionSamples.count)
            doseSlices = sessionSamples.map { (decibels: $0.db, durationSeconds: sliceDuration) }
        }

        let nioshResult = AcousticDSP.calculateNoiseDose(samples: doseSlices, standard: .niosh)
        let oshaResult = AcousticDSP.calculateNoiseDose(samples: doseSlices, standard: .osha)

        let session = NoiseSession(
            title: title,
            locationLabel: locationLabel,
            preset: preset,
            weighting: weighting,
            responseSpeed: responseSpeed,
            startedAt: start,
            endedAt: end,
            durationSeconds: duration,
            minDB: resolvedMin,
            avgDB: resolvedAvg,
            maxDB: resolvedMax,
            laeqDB: resolvedLAeq,
            calibrationOffsetDB: calibrationOffsetDB,
            thresholdDB: monitorThresholdDB,
            exceedanceCount: sessionExceedanceCount,
            nioshDosePercent: nioshResult.dosePercent,
            oshaDosePercent: oshaResult.dosePercent,
            isDemo: false,
            notes: notes
        )

        context.insert(session)
        var createdPoints: [NoiseSamplePoint] = []
        createdPoints.reserveCapacity(sessionSamples.count)
        for item in sessionSamples {
            let point = NoiseSamplePoint(
                sessionID: session.id,
                timestamp: item.timestamp,
                elapsedSeconds: item.elapsed,
                decibelValue: item.db,
                peakDecibelValue: item.peakDB,
                weighting: weighting,
                isExceedance: item.isExceedance,
                session: session
            )
            createdPoints.append(point)
            context.insert(point)
        }
        session.samplePoints = createdPoints
        try? context.save()

        cancelRecordingSession()
        return session
    }

    // MARK: - Internal Frame Processing & Audio Interruption Recovery

    private func registerAudioSessionObservers() {
        #if os(iOS)
        let center = NotificationCenter.default

        let interruptionObserver = center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let typeRaw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsRaw = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
            Task { @MainActor [weak self] in
                self?.handleAudioInterruption(typeRaw: typeRaw, optionsRaw: optionsRaw)
            }
        }

        let routeObserver = center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let reasonRaw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            Task { @MainActor [weak self] in
                self?.handleAudioRouteChange(reasonRaw: reasonRaw)
            }
        }

        let configObserver = center.addObserver(
            forName: Notification.Name.AVAudioEngineConfigurationChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.scheduleTapRestartForRouteOrConfigChange()
            }
        }

        audioSessionObservers = [interruptionObserver, routeObserver, configObserver]
        #endif
    }

    #if os(iOS)
    private func handleAudioInterruption(typeRaw: UInt?, optionsRaw: UInt?) {
        guard let typeRaw, let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else { return }
        switch type {
        case .began:
            if isRunning && !isDemoMode {
                wasInterruptedWhileRunningLive = true
                tapBridge.stop()
                isRunning = false
                lastFrameDate = nil
            }
        case .ended:
            let shouldResume = optionsRaw
                .map { AVAudioSession.InterruptionOptions(rawValue: $0).contains(.shouldResume) } ?? false
            if wasInterruptedWhileRunningLive {
                wasInterruptedWhileRunningLive = false
                if shouldResume && !isDemoMode && authorizationStatus == .authorized {
                    Task { @MainActor [weak self] in
                        await self?.startLiveMeter(preferDemoIfDenied: false)
                    }
                }
            }
        @unknown default:
            break
        }
    }

    private func handleAudioRouteChange(reasonRaw: UInt?) {
        guard let reasonRaw, let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw) else { return }
        switch reason {
        case .newDeviceAvailable, .oldDeviceUnavailable, .categoryChange, .override:
            scheduleTapRestartForRouteOrConfigChange()
        default:
            break
        }
    }

    private func scheduleTapRestartForRouteOrConfigChange() {
        guard isRunning, !isDemoMode, !isRestartingAfterRouteChange, authorizationStatus == .authorized else { return }
        isRestartingAfterRouteChange = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.isRestartingAfterRouteChange = false }
            await self.startLiveMeter(preferDemoIfDenied: false)
        }
    }
    #endif

    private func stopDemoTaskOnly() {
        demoTask?.cancel()
        demoTask = nil
    }

    private func processCapturedSamples(_ samples: [Float], sampleRate: Double) {
        let now = Date()
        let dt = lastFrameDate.map { now.timeIntervalSince($0) } ?? responseSpeed.timeConstantSeconds
        lastFrameDate = now

        let frame = AcousticDSP.analyzeFrame(
            samples: samples,
            sampleRate: sampleRate,
            weighting: weighting,
            userOffsetDB: calibrationOffsetDB,
            waveformBarCount: 28
        )

        let previousDB = allLiveDBValues.isEmpty ? frame.instantaneousDB : currentDB
        let smoothed = AcousticDSP.smoothedDecibel(
            previous: previousDB,
            target: frame.instantaneousDB,
            deltaTimeSeconds: dt,
            speed: responseSpeed
        )

        currentDB = smoothed
        currentZone = NoiseExposureZone.from(decibels: smoothed)
        bandLevels = frame.bandLevels
        waveformBars = frame.waveformBars

        allLiveDBValues.append(smoothed)
        if allLiveDBValues.count > 3600 {
            let removed = allLiveDBValues.removeFirst()
            liveSumDB -= removed
        }
        liveSumDB += smoothed

        minDB = minDB == 0 ? smoothed : min(minDB, smoothed)
        maxDB = max(maxDB, frame.instantaneousDB, smoothed)
        avgDB = liveSumDB / Double(allLiveDBValues.count)
        laeqDB = AcousticDSP.laeq(fromSamples: allLiveDBValues)

        let startAnchor = meterStartDate ?? now
        let liveElapsed = max(0, now.timeIntervalSince(startAnchor))
        let bucketSecond = Int(floor(liveElapsed * 2.0)) // 0.5s chart point resolution
        if bucketSecond != lastSampleBucketSecond {
            lastSampleBucketSecond = bucketSecond
            liveHistoryPoints.append(
                LiveMeterPoint(
                    elapsedSeconds: liveElapsed,
                    timestamp: now,
                    decibels: smoothed,
                    weighting: weighting
                )
            )
            if liveHistoryPoints.count > 120 {
                liveHistoryPoints.removeFirst(liveHistoryPoints.count - 120)
            }
        }

        let isExceeded = monitorAlertsEnabled && frame.instantaneousDB >= monitorThresholdDB
        if isExceeded {
            let cooldownElapsed = lastExceedanceAt.map { now.timeIntervalSince($0) >= 2.5 } ?? true
            if cooldownElapsed {
                lastExceedanceAt = now
                exceedanceEvents.insert(
                    NoiseExceedanceEvent(
                        timestamp: now,
                        elapsedSeconds: liveElapsed,
                        peakDB: frame.instantaneousDB,
                        thresholdDB: monitorThresholdDB,
                        weighting: weighting
                    ),
                    at: 0
                )
                if exceedanceEvents.count > 100 {
                    exceedanceEvents.removeLast(exceedanceEvents.count - 100)
                }
            }
        }

        if isRecordingSession, let recStart = sessionStartDate {
            let recElapsed = max(0, now.timeIntervalSince(recStart))
            recordedDurationSeconds = recElapsed
            let secBucket = Int(floor(recElapsed))
            if sessionLastBucketSecond < 0 {
                sessionLastBucketSecond = secBucket
            }
            if secBucket != sessionLastBucketSecond {
                flushCurrentRecordingBucket(forceAt: now)
                sessionLastBucketSecond = secBucket
            }
            sessionBucketValues.append(smoothed)
            currentSecondPeakDB = max(currentSecondPeakDB, frame.instantaneousDB, smoothed)
            recordedSamplesCount = sessionSamples.count + 1
        }
    }

    private func flushCurrentRecordingBucket(forceAt timestamp: Date) {
        guard !sessionBucketValues.isEmpty, let recStart = sessionStartDate else { return }
        let meanDB = sessionBucketValues.reduce(0, +) / Double(sessionBucketValues.count)
        let peakDB = max(meanDB, currentSecondPeakDB)
        let exceeded = peakDB >= monitorThresholdDB
        if exceeded {
            sessionExceedanceCount += 1
        }
        let elapsed = max(0, timestamp.timeIntervalSince(recStart))
        sessionSamples.append((elapsed: elapsed, timestamp: timestamp, db: meanDB, peakDB: peakDB, isExceedance: exceeded))
        sessionBucketValues.removeAll()
        currentSecondPeakDB = 0.0
    }

    /// Generates realistic multi-harmonic PCM frames routed through the real `AcousticDSP` FFT pipeline.
    private static func synthesizeDemoPCMFrame(
        scenario: DemoSignalScenario,
        phase: Double,
        frameCount: Int,
        sampleRate: Double
    ) -> [Float] {
        let baseSPL: Double
        let bassWeight: Double
        let midWeight: Double
        let highWeight: Double

        switch scenario {
        case .quietNursery:
            baseSPL = 42.0 + 2.2 * sin(phase * 0.9)
            bassWeight = 0.45
            midWeight = 0.35
            highWeight = 0.25
        case .officeConversation:
            baseSPL = 61.0 + 4.5 * sin(phase * 1.4) + 2.0 * cos(phase * 3.1)
            bassWeight = 0.25
            midWeight = 0.85
            highWeight = 0.45
        case .cityTraffic:
            baseSPL = 77.0 + 5.5 * sin(phase * 0.8) + 3.0 * sin(phase * 2.7)
            bassWeight = 1.0
            midWeight = 0.55
            highWeight = 0.25
        case .concertPeak:
            baseSPL = 95.0 + 7.5 * sin(phase * 2.2) + 4.0 * cos(phase * 5.0)
            bassWeight = 0.95
            midWeight = 0.85
            highWeight = 0.70
        case .dynamicSweep:
            baseSPL = 68.0 + 27.0 * sin(phase * 0.45)
            bassWeight = 0.70
            midWeight = 0.75
            highWeight = 0.50
        }

        // Inverse of calibratedSPL: targetDBFS = targetSPL - 100
        let targetDBFS = baseSPL - AppConstants.defaultReferenceOffsetDB
        let targetRMS = pow(10.0, targetDBFS / 20.0)

        var raw = [Double](repeating: 0.0, count: frameCount)
        var energySum = 0.0

        for idx in 0..<frameCount {
            let t = phase + Double(idx) / sampleRate
            let bass = bassWeight * sin(2.0 * .pi * 90.0 * t)
            let mid = midWeight * (0.65 * sin(2.0 * .pi * 520.0 * t) + 0.55 * sin(2.0 * .pi * 1_150.0 * t))
            let high = highWeight * (0.45 * sin(2.0 * .pi * 3_400.0 * t) + 0.30 * sin(2.0 * .pi * 6_800.0 * t))
            let deterministicNoise = 0.18 * sin(2.0 * .pi * 2_137.0 * t) * cos(2.0 * .pi * 871.0 * t)
            let val = bass + mid + high + deterministicNoise
            raw[idx] = val
            energySum += val * val
        }

        let currentRMS = sqrt(max(1e-12, energySum / Double(frameCount)))
        let gain = targetRMS / currentRMS
        return raw.map { Float(max(-0.99, min(0.99, $0 * gain))) }
    }
}
