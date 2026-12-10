import AVFoundation
import CoreGraphics
import Foundation
import Observation
import Photos
import SwiftData

public struct RecordedVideoOutput: Sendable {
    public let fileURL: URL
    public let fileName: String
    public let durationSeconds: TimeInterval
    public let fileSizeBytes: Int64
    public let isSimulated: Bool
}

public protocol CameraAudioSampleConsumer: AnyObject {
    func receiveAudioSampleBuffer(_ sampleBuffer: CMSampleBuffer)
}

private final class CaptureSessionBridge: NSObject, AVCaptureFileOutputRecordingDelegate, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    let sessionQueue = DispatchQueue(label: "com.helpfulbench.teleprompter.capture")
    let audioQueue = DispatchQueue(label: "com.helpfulbench.teleprompter.audio")

    private let movieOutput = AVCaptureMovieFileOutput()
    private let audioDataOutput = AVCaptureAudioDataOutput()

    private let lock = NSLock()
    private weak var audioConsumer: CameraAudioSampleConsumer?
    private var activeVideoInput: AVCaptureDeviceInput?
    private var activeAudioInput: AVCaptureDeviceInput?
    private var recordingCompletion: (@Sendable (Result<URL, Error>) -> Void)?
    private var unexpectedFinishHandler: (@Sendable (Result<URL, Error>) -> Void)?
    private var lastFinishedResult: Result<URL, Error>?
    private var isConfigured = false

    func setAudioConsumer(_ consumer: CameraAudioSampleConsumer?) {
        lock.lock()
        audioConsumer = consumer
        lock.unlock()
    }

    func configureAndStart(
        position: CameraLensPosition,
        resolution: VideoResolutionPreset,
        rotationAngle: CGFloat,
        includeAudio: Bool,
        completion: @escaping @Sendable (Result<Void, Error>) -> Void
    ) {
        sessionQueue.async { [weak self] in
            guard let self else {
                completion(.failure(NSError(domain: AppConstants.bundleIdentifier, code: 1004, userInfo: nil)))
                return
            }
            do {
                try self.configureSessionSync(
                    position: position,
                    resolution: resolution,
                    rotationAngle: rotationAngle,
                    includeAudio: includeAudio
                )
                if !self.session.isRunning {
                    self.session.startRunning()
                }
                completion(.success(()))
            } catch {
                completion(.failure(error))
            }
        }
    }

    func reconfigure(
        position: CameraLensPosition,
        resolution: VideoResolutionPreset,
        rotationAngle: CGFloat,
        includeAudio: Bool,
        completion: @escaping @Sendable (Result<Void, Error>) -> Void
    ) {
        configureAndStart(
            position: position,
            resolution: resolution,
            rotationAngle: rotationAngle,
            includeAudio: includeAudio,
            completion: completion
        )
    }

    func updateRotationAngle(_ angle: CGFloat, isFrontCamera: Bool) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if let connection = self.movieOutput.connection(with: .video) {
                if connection.isVideoRotationAngleSupported(angle) {
                    connection.videoRotationAngle = angle
                }
                if connection.isVideoMirroringSupported {
                    connection.automaticallyAdjustsVideoMirroring = false
                    connection.isVideoMirrored = isFrontCamera
                }
            }
        }
    }

    func startMovieRecording(
        to outputURL: URL,
        rotationAngle: CGFloat,
        isFrontCamera: Bool,
        onUnexpectedFinish: @escaping @Sendable (Result<URL, Error>) -> Void
    ) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            guard !self.movieOutput.isRecording else { return }

            if let connection = self.movieOutput.connection(with: .video) {
                if connection.isVideoRotationAngleSupported(rotationAngle) {
                    connection.videoRotationAngle = rotationAngle
                }
                if connection.isVideoMirroringSupported {
                    connection.automaticallyAdjustsVideoMirroring = false
                    connection.isVideoMirrored = isFrontCamera
                }
            }

            self.lock.lock()
            self.recordingCompletion = nil
            self.unexpectedFinishHandler = onUnexpectedFinish
            self.lastFinishedResult = nil
            self.lock.unlock()

            self.movieOutput.startRecording(to: outputURL, recordingDelegate: self)
        }
    }

    func stopMovieRecording(onFinish: @escaping @Sendable (Result<URL, Error>) -> Void) {
        sessionQueue.async { [weak self] in
            guard let self else {
                onFinish(.failure(NSError(domain: AppConstants.bundleIdentifier, code: 1002, userInfo: nil)))
                return
            }

            self.lock.lock()
            self.unexpectedFinishHandler = nil
            if let alreadyFinished = self.lastFinishedResult {
                self.lastFinishedResult = nil
                self.lock.unlock()
                onFinish(alreadyFinished)
                return
            }
            if !self.movieOutput.isRecording {
                self.lock.unlock()
                onFinish(.failure(NSError(
                    domain: AppConstants.bundleIdentifier,
                    code: 1003,
                    userInfo: [NSLocalizedDescriptionKey: L10n.tr("Recording stopped before any video frame was captured.")]
                )))
                return
            }
            self.recordingCompletion = onFinish
            self.lock.unlock()

            self.movieOutput.stopRecording()
        }
    }

    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            self.unexpectedFinishHandler = nil
            self.lock.unlock()
            if self.movieOutput.isRecording {
                self.movieOutput.stopRecording()
            }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    private func configureSessionSync(
        position: CameraLensPosition,
        resolution: VideoResolutionPreset,
        rotationAngle: CGFloat,
        includeAudio: Bool
    ) throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.automaticallyConfiguresApplicationAudioSession = false

        let desiredPosition: AVCaptureDevice.Position = position == .front ? .front : .back
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera],
            mediaType: .video,
            position: desiredPosition
        )
        guard let videoDevice = discovery.devices.first ?? AVCaptureDevice.default(for: .video) else {
            throw NSError(
                domain: AppConstants.bundleIdentifier,
                code: 1001,
                userInfo: [NSLocalizedDescriptionKey: L10n.tr("No hardware camera device is available on this device.")]
            )
        }

        // Reset preset safely before swapping front/back camera inputs so a prior 4K back-camera
        // preset never blocks attaching a 1080p-only front camera input.
        if let currentVideo = activeVideoInput {
            session.removeInput(currentVideo)
            activeVideoInput = nil
        }
        if session.canSetSessionPreset(.high) {
            session.sessionPreset = .high
        }

        let newVideoInput = try AVCaptureDeviceInput(device: videoDevice)
        if session.canAddInput(newVideoInput) {
            session.addInput(newVideoInput)
            activeVideoInput = newVideoInput
        }

        // Negotiate target preset AFTER the desired camera input is attached.
        let targetPreset: AVCaptureSession.Preset = resolution == .uhd4k ? .hd4K3840x2160 : .hd1920x1080
        if session.canSetSessionPreset(targetPreset) {
            session.sessionPreset = targetPreset
        } else if session.canSetSessionPreset(.hd1920x1080) {
            session.sessionPreset = .hd1920x1080
        } else if session.canSetSessionPreset(.high) {
            session.sessionPreset = .high
        }

        if includeAudio {
            if activeAudioInput == nil, let audioDevice = AVCaptureDevice.default(for: .audio) {
                if let audioInput = try? AVCaptureDeviceInput(device: audioDevice),
                   session.canAddInput(audioInput) {
                    session.addInput(audioInput)
                    activeAudioInput = audioInput
                }
            }
        } else if let currentAudio = activeAudioInput {
            session.removeInput(currentAudio)
            activeAudioInput = nil
        }

        if !isConfigured {
            if session.canAddOutput(movieOutput) {
                session.addOutput(movieOutput)
            }
            if session.canAddOutput(audioDataOutput) {
                audioDataOutput.setSampleBufferDelegate(self, queue: audioQueue)
                session.addOutput(audioDataOutput)
            }
            isConfigured = true
        }

        if let connection = movieOutput.connection(with: .video) {
            if connection.isVideoRotationAngleSupported(rotationAngle) {
                connection.videoRotationAngle = rotationAngle
            }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = (position == .front)
            }
        }
    }

    func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        let resolvedResult: Result<URL, Error>
        if let error {
            // AVFoundation may still write a playable file on interruption when AVErrorRecordingSuccessfullyFinishedKey is true
            let userInfo = (error as NSError).userInfo
            let finishedCleanly = (userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool) ?? false
            resolvedResult = finishedCleanly ? .success(outputFileURL) : .failure(error)
        } else {
            resolvedResult = .success(outputFileURL)
        }

        lock.lock()
        let completion = recordingCompletion
        let unexpected = unexpectedFinishHandler
        recordingCompletion = nil
        unexpectedFinishHandler = nil
        if completion == nil {
            lastFinishedResult = resolvedResult
        }
        lock.unlock()

        if let completion {
            completion(resolvedResult)
        } else {
            unexpected?(resolvedResult)
        }
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        lock.lock()
        let consumer = audioConsumer
        lock.unlock()
        consumer?.receiveAudioSampleBuffer(sampleBuffer)
    }
}

private enum SimulatorTakeVideoGenerator {
    static func writeDemoVideo(
        to url: URL,
        durationSeconds: TimeInterval,
        resolution: VideoResolutionPreset,
        scriptTitle: String
    ) async throws {
        if FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.removeItem(at: url)
        }

        let width = resolution == .uhd4k ? 1280 : 960
        let height = resolution == .uhd4k ? 720 : 540
        let frameCount = max(2, min(16, Int(durationSeconds.rounded())))
        let fps: Int32 = 2

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            DispatchQueue.global(qos: .utility).async {
                do {
                    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
                    let settings: [String: Any] = [
                        AVVideoCodecKey: AVVideoCodecType.h264,
                        AVVideoWidthKey: width,
                        AVVideoHeightKey: height
                    ]
                    let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
                    input.expectsMediaDataInRealTime = false

                    let attrs: [String: Any] = [
                        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                        kCVPixelBufferWidthKey as String: width,
                        kCVPixelBufferHeightKey as String: height
                    ]
                    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                        assetWriterInput: input,
                        sourcePixelBufferAttributes: attrs
                    )

                    guard writer.canAdd(input) else {
                        throw NSError(domain: AppConstants.bundleIdentifier, code: 2001, userInfo: nil)
                    }
                    writer.add(input)
                    writer.startWriting()
                    writer.startSession(atSourceTime: .zero)

                    for index in 0..<frameCount {
                        while !input.isReadyForMoreMediaData {
                            Thread.sleep(forTimeInterval: 0.01)
                        }
                        if let buffer = makeFrameBuffer(width: width, height: height, frameIndex: index, title: scriptTitle) {
                            let time = CMTime(value: CMTimeValue(index), timescale: fps)
                            adaptor.append(buffer, withPresentationTime: time)
                        }
                    }

                    input.markAsFinished()
                    writer.finishWriting {
                        if let error = writer.error {
                            continuation.resume(throwing: error)
                        } else {
                            continuation.resume()
                        }
                    }
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func makeFrameBuffer(width: Int, height: Int, frameIndex: Int, title: String) -> CVPixelBuffer? {
        var pixelBuffer: CVPixelBuffer?
        let options: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32ARGB,
            options as CFDictionary,
            &pixelBuffer
        )
        guard status == kCVReturnSuccess, let buffer = pixelBuffer else {
            return nil
        }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        ) else {
            return nil
        }

        ctx.setFillColor(red: 0.05, green: 0.08, blue: 0.14, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

        let pulse = CGFloat((frameIndex % 2 == 0) ? 0.9 : 0.45)
        ctx.setFillColor(red: 0.94, green: 0.27, blue: 0.27, alpha: pulse)
        ctx.fillEllipse(in: CGRect(x: 36, y: height - 64, width: 22, height: 22))

        ctx.setStrokeColor(red: 0.31, green: 0.27, blue: 0.90, alpha: 0.7)
        ctx.setLineWidth(3.0)
        ctx.stroke(CGRect(x: 24, y: 24, width: width - 48, height: height - 48))

        let _ = title
        return buffer
    }
}

private final class SessionObserverBag: @unchecked Sendable {
    private var tokens: [NSObjectProtocol] = []

    func add(_ token: NSObjectProtocol) {
        tokens.append(token)
    }

    deinit {
        for token in tokens {
            NotificationCenter.default.removeObserver(token)
        }
    }
}

@MainActor
@Observable
public final class CameraRecorderEngine {
    public static let shared = CameraRecorderEngine()

    public private(set) var cameraAuthStatus: AVAuthorizationStatus = .notDetermined
    public private(set) var microphoneAuthStatus: AVAuthorizationStatus = .notDetermined
    public private(set) var photoAddAuthStatus: PHAuthorizationStatus = .notDetermined

    public private(set) var isSessionRunning: Bool = false
    public private(set) var isDemoCameraMode: Bool = false
    public private(set) var isRecording: Bool = false
    public private(set) var recordingElapsedSeconds: TimeInterval = 0
    public private(set) var currentCameraPosition: CameraLensPosition = .front
    public private(set) var currentResolution: VideoResolutionPreset = .hd1080p
    public private(set) var currentRotationAngle: CGFloat = 90
    public private(set) var lastErrorMessage: String? = nil

    private struct ActiveRecordingMetadata {
        let scriptID: UUID
        let scriptTitle: String
        let resolution: VideoResolutionPreset
        let cameraPosition: CameraLensPosition
        let scrollMode: PrompterScrollMode
        let wpmUsed: Double
    }

    private let bridge = CaptureSessionBridge()
    private let observerBag = SessionObserverBag()
    private var previewGeneration: UInt64 = 0
    private var isFinalizingRecording: Bool = false
    private var shouldStopSessionAfterFinalize: Bool = false
    private var recordingTimerTask: Task<Void, Never>?
    private var recordingStartedAt: Date?
    private var pendingRecordingURL: URL?
    private var recordingScriptTitle: String = ""
    private var activeMetadata: ActiveRecordingMetadata? = nil

    public var previewSession: AVCaptureSession {
        bridge.session
    }

    public init() {
        refreshAuthorizationStatuses()
        registerSessionObservers()
        #if targetEnvironment(simulator)
        isDemoCameraMode = true
        #endif
    }

    private func registerSessionObservers() {
        let center = NotificationCenter.default
        let session = bridge.session

        observerBag.add(
            center.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: session, queue: nil) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, !self.isDemoCameraMode else { return }
                    self.isSessionRunning = false
                }
            }
        )

        observerBag.add(
            center.addObserver(forName: AVCaptureSession.interruptionEndedNotification, object: session, queue: nil) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, !self.isDemoCameraMode else { return }
                    self.isSessionRunning = self.bridge.session.isRunning
                }
            }
        )

        observerBag.add(
            center.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: session, queue: nil) { [weak self] notification in
                let message = (notification.userInfo?[AVCaptureSessionErrorKey] as? NSError)?.localizedDescription
                Task { @MainActor [weak self] in
                    guard let self, !self.isDemoCameraMode else { return }
                    self.isSessionRunning = self.bridge.session.isRunning
                    if let message, !message.isEmpty {
                        self.lastErrorMessage = message
                    }
                }
            }
        )
    }

    public func refreshAuthorizationStatuses() {
        cameraAuthStatus = AVCaptureDevice.authorizationStatus(for: .video)
        microphoneAuthStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        photoAddAuthStatus = PHPhotoLibrary.authorizationStatus(for: .addOnly)
    }

    public func requestCameraAndMicrophonePermissions() async -> Bool {
        let camGranted: Bool
        let currentCam = AVCaptureDevice.authorizationStatus(for: .video)
        if currentCam == .notDetermined {
            camGranted = await AVCaptureDevice.requestAccess(for: .video)
        } else {
            camGranted = (currentCam == .authorized)
        }

        let micGranted: Bool
        let currentMic = AVCaptureDevice.authorizationStatus(for: .audio)
        if currentMic == .notDetermined {
            micGranted = await AVCaptureDevice.requestAccess(for: .audio)
        } else {
            micGranted = (currentMic == .authorized)
        }

        refreshAuthorizationStatuses()
        return camGranted && micGranted
    }

    public func attachAudioSampleConsumer(_ consumer: CameraAudioSampleConsumer?) {
        bridge.setAudioConsumer(consumer)
    }

    public func startPreviewSession(
        position: CameraLensPosition,
        resolution: VideoResolutionPreset,
        preferDemoIfUnavailable: Bool
    ) async {
        previewGeneration &+= 1
        shouldStopSessionAfterFinalize = false
        let myGeneration = previewGeneration

        currentCameraPosition = position
        currentResolution = resolution
        lastErrorMessage = nil
        refreshAuthorizationStatuses()

        #if targetEnvironment(simulator)
        if preferDemoIfUnavailable || AppPreferences.shared.isDemoCameraEnabled {
            activateDemoCameraMode()
            return
        }
        #endif

        if AppPreferences.shared.isDemoCameraEnabled {
            activateDemoCameraMode()
            return
        }

        if cameraAuthStatus == .notDetermined && !preferDemoIfUnavailable {
            _ = await requestCameraAndMicrophonePermissions()
            guard previewGeneration == myGeneration else { return }
        }

        guard cameraAuthStatus == .authorized else {
            if preferDemoIfUnavailable {
                activateDemoCameraMode()
            } else {
                stopPreviewSession()
                isDemoCameraMode = false
                lastErrorMessage = L10n.tr("Camera access is disabled. Grant Camera permission in Settings or enable Studio Demo Camera.")
            }
            return
        }

        let includeAudio = (microphoneAuthStatus == .authorized)
        if includeAudio {
            let audioSession = AVAudioSession.sharedInstance()
            try? audioSession.setCategory(.playAndRecord, mode: .videoRecording, options: [.defaultToSpeaker, .allowBluetooth])
            try? audioSession.setActive(true)
        }

        let angle = currentRotationAngle
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            bridge.configureAndStart(
                position: position,
                resolution: resolution,
                rotationAngle: angle,
                includeAudio: includeAudio
            ) { [weak self] result in
                Task { @MainActor [weak self] in
                    guard let self else {
                        continuation.resume()
                        return
                    }
                    guard self.previewGeneration == myGeneration else {
                        continuation.resume()
                        return
                    }
                    switch result {
                    case .success:
                        self.isDemoCameraMode = false
                        self.isSessionRunning = true
                        self.lastErrorMessage = nil
                    case .failure(let error):
                        if preferDemoIfUnavailable {
                            self.activateDemoCameraMode()
                        } else {
                            self.isSessionRunning = false
                            self.lastErrorMessage = error.localizedDescription
                        }
                    }
                    continuation.resume()
                }
            }
        }
    }

    public func activateDemoCameraMode() {
        previewGeneration &+= 1
        shouldStopSessionAfterFinalize = false
        bridge.stopSession()
        isDemoCameraMode = true
        isSessionRunning = true
        lastErrorMessage = nil
    }

    public func stopPreviewSession() {
        previewGeneration &+= 1
        stopRecordingTimerOnly()
        isRecording = false
        activeMetadata = nil
        if let staleURL = pendingRecordingURL {
            pendingRecordingURL = nil
            try? FileManager.default.removeItem(at: staleURL)
        }
        isSessionRunning = false
        if isFinalizingRecording {
            shouldStopSessionAfterFinalize = true
        } else {
            bridge.stopSession()
        }
    }

    public func switchCameraPosition(to position: CameraLensPosition) async {
        currentCameraPosition = position
        guard isSessionRunning, !isDemoCameraMode else { return }
        await startPreviewSession(
            position: position,
            resolution: currentResolution,
            preferDemoIfUnavailable: AppPreferences.shared.isDemoCameraEnabled
        )
    }

    public func switchResolution(to resolution: VideoResolutionPreset) async {
        currentResolution = resolution
        guard isSessionRunning, !isDemoCameraMode else { return }
        await startPreviewSession(
            position: currentCameraPosition,
            resolution: resolution,
            preferDemoIfUnavailable: AppPreferences.shared.isDemoCameraEnabled
        )
    }

    public func updateVideoRotationAngle(_ angle: CGFloat) {
        currentRotationAngle = angle
        guard isSessionRunning, !isDemoCameraMode else { return }
        bridge.updateRotationAngle(angle, isFrontCamera: currentCameraPosition == .front)
    }

    @discardableResult
    public func startRecording(
        scriptID: UUID = UUID(),
        scriptTitle: String,
        resolution: VideoResolutionPreset? = nil,
        cameraPosition: CameraLensPosition? = nil,
        scrollMode: PrompterScrollMode = .constantWPM,
        wpmUsed: Double = AppConstants.defaultWPM
    ) -> Bool {
        guard !isRecording else { return false }
        guard isDemoCameraMode || isSessionRunning else {
            lastErrorMessage = L10n.tr("Camera access is disabled. Grant Camera permission in Settings or enable Studio Demo Camera.")
            return false
        }
        lastErrorMessage = nil
        recordingScriptTitle = scriptTitle
        activeMetadata = ActiveRecordingMetadata(
            scriptID: scriptID,
            scriptTitle: scriptTitle,
            resolution: resolution ?? currentResolution,
            cameraPosition: cameraPosition ?? currentCameraPosition,
            scrollMode: scrollMode,
            wpmUsed: wpmUsed
        )

        let fileExt = isDemoCameraMode ? "mp4" : "mov"
        let fileName = "take-\(UUID().uuidString).\(fileExt)"
        let fileURL = RecordingTake.takesDirectoryURL().appendingPathComponent(fileName)
        pendingRecordingURL = fileURL

        recordingStartedAt = Date()
        recordingElapsedSeconds = 0
        isRecording = true
        startRecordingTimer()

        if !isDemoCameraMode {
            let angle = currentRotationAngle
            let isFront = currentCameraPosition == .front
            bridge.startMovieRecording(to: fileURL, rotationAngle: angle, isFrontCamera: isFront) { [weak self] result in
                Task { @MainActor [weak self] in
                    guard let self, self.isRecording else { return }
                    self.stopRecordingTimerOnly()
                    self.isRecording = false
                    if case .failure(let error) = result {
                        self.lastErrorMessage = error.localizedDescription
                    }
                }
            }
        }
        return true
    }

    public func finalizeAndSaveTake(
        into modelContext: ModelContext,
        targetScript: TeleprompterScript? = nil,
        fallbackTitle: String
    ) async -> RecordingTake? {
        let meta = activeMetadata
        activeMetadata = nil

        guard let output = await stopRecordingAndSave() else {
            return nil
        }

        let resolvedScript: TeleprompterScript?
        if let targetScript {
            resolvedScript = targetScript
        } else if let scriptID = meta?.scriptID {
            let descriptor = FetchDescriptor<TeleprompterScript>()
            resolvedScript = (try? modelContext.fetch(descriptor))?.first(where: { $0.id == scriptID })
        } else {
            resolvedScript = nil
        }

        let titleSnapshot = meta?.scriptTitle.isEmpty == false
            ? (meta?.scriptTitle ?? fallbackTitle)
            : (resolvedScript?.title ?? fallbackTitle)

        let take = RecordingTake(
            scriptID: resolvedScript?.id ?? meta?.scriptID ?? UUID(),
            scriptTitleSnapshot: titleSnapshot,
            recordedAt: Date(),
            durationSeconds: output.durationSeconds,
            resolution: meta?.resolution ?? currentResolution,
            cameraPosition: meta?.cameraPosition ?? currentCameraPosition,
            scrollMode: meta?.scrollMode ?? .constantWPM,
            wpmUsed: meta?.wpmUsed ?? AppConstants.defaultWPM,
            videoFileName: output.fileName,
            fileSizeBytes: output.fileSizeBytes,
            savedToPhotos: false,
            isSimulatedTake: output.isSimulated,
            script: resolvedScript
        )

        modelContext.insert(take)
        if let resolvedScript {
            resolvedScript.takes.append(take)
        }
        try? modelContext.save()
        return take
    }

    public func stopRecordingAndSave() async -> RecordedVideoOutput? {
        guard isRecording else { return nil }
        stopRecordingTimerOnly()
        isRecording = false
        isFinalizingRecording = true
        defer {
            isFinalizingRecording = false
            if shouldStopSessionAfterFinalize {
                shouldStopSessionAfterFinalize = false
                bridge.stopSession()
            }
        }

        let duration = max(0.5, Date().timeIntervalSince(recordingStartedAt ?? Date()))
        let targetURL = pendingRecordingURL ?? RecordingTake.takesDirectoryURL().appendingPathComponent("take-\(UUID().uuidString).mp4")
        pendingRecordingURL = nil

        if isDemoCameraMode {
            do {
                try await SimulatorTakeVideoGenerator.writeDemoVideo(
                    to: targetURL,
                    durationSeconds: duration,
                    resolution: currentResolution,
                    scriptTitle: recordingScriptTitle
                )
                let size = fileSize(at: targetURL)
                return RecordedVideoOutput(
                    fileURL: targetURL,
                    fileName: targetURL.lastPathComponent,
                    durationSeconds: duration,
                    fileSizeBytes: size,
                    isSimulated: true
                )
            } catch {
                lastErrorMessage = error.localizedDescription
                return nil
            }
        }

        return await withCheckedContinuation { (continuation: CheckedContinuation<RecordedVideoOutput?, Never>) in
            bridge.stopMovieRecording { [weak self] result in
                Task { @MainActor [weak self] in
                    guard let self else {
                        continuation.resume(returning: nil)
                        return
                    }
                    switch result {
                    case .success(let finalizedURL):
                        let size = self.fileSize(at: finalizedURL)
                        if size > 0 {
                            continuation.resume(
                                returning: RecordedVideoOutput(
                                    fileURL: finalizedURL,
                                    fileName: finalizedURL.lastPathComponent,
                                    durationSeconds: duration,
                                    fileSizeBytes: size,
                                    isSimulated: false
                                )
                            )
                        } else {
                            self.lastErrorMessage = L10n.tr("Recording finished without a playable video file.")
                            continuation.resume(returning: nil)
                        }
                    case .failure(let error):
                        self.lastErrorMessage = error.localizedDescription
                        continuation.resume(returning: nil)
                    }
                }
            }
        }
    }

    public func exportVideoToPhotos(fileURL: URL) async -> Bool {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            lastErrorMessage = L10n.tr("The local video file for this take could not be found.")
            return false
        }

        let currentStatus = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        let finalStatus: PHAuthorizationStatus
        if currentStatus == .notDetermined {
            finalStatus = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        } else {
            finalStatus = currentStatus
        }
        photoAddAuthStatus = finalStatus

        guard finalStatus == .authorized || finalStatus == .limited else {
            lastErrorMessage = L10n.tr("Photos save access is denied. Enable Add Photos Only permission in iOS Settings.")
            return false
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: fileURL)
            }
            return true
        } catch {
            lastErrorMessage = error.localizedDescription
            return false
        }
    }

    private func startRecordingTimer() {
        stopRecordingTimerOnly()
        recordingTimerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled, let self, self.isRecording else { return }
                self.recordingElapsedSeconds = max(0, Date().timeIntervalSince(self.recordingStartedAt ?? Date()))
            }
        }
    }

    private func stopRecordingTimerOnly() {
        recordingTimerTask?.cancel()
        recordingTimerTask = nil
    }

    private func fileSize(at url: URL) -> Int64 {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        return Int64(values?.fileSize ?? 0)
    }
}
