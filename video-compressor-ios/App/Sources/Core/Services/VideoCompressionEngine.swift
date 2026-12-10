import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation
import Observation

public enum CompressionEngineError: LocalizedError, Sendable {
    case fileNotFound
    case noVideoTrack
    case invalidDuration
    case busy
    case readerInitializationFailed(String)
    case writerInitializationFailed(String)
    case transcodeFailed(String)
    case sampleGenerationFailed(String)

    public var errorDescription: String? {
        switch self {
        case .fileNotFound:
            return L10n.tr("The selected video file could not be found.")
        case .noVideoTrack:
            return L10n.tr("The selected file does not contain a readable video track.")
        case .invalidDuration:
            return L10n.tr("The video duration is too short to compress.")
        case .busy:
            return L10n.tr("A compression job is already running.")
        case .readerInitializationFailed(let reason):
            return L10n.tr("Unable to read video frames: %@", reason)
        case .writerInitializationFailed(let reason):
            return L10n.tr("Unable to configure video encoder: %@", reason)
        case .transcodeFailed(let reason):
            return L10n.tr("Compression failed: %@", reason)
        case .sampleGenerationFailed(let reason):
            return L10n.tr("Could not generate Simulator sample video: %@", reason)
        }
    }
}

private final class AtomicCancellationFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }
}

private final class TrackPumpState: @unchecked Sendable {
    private let lock = NSLock()
    private var finished = false
    private var terminalError: Error?
    private var continuation: CheckedContinuation<Void, Error>?

    func setContinuation(_ cont: CheckedContinuation<Void, Error>) {
        lock.lock()
        if finished {
            let error = terminalError
            lock.unlock()
            if let error {
                cont.resume(throwing: error)
            } else {
                cont.resume()
            }
            return
        }
        continuation = cont
        lock.unlock()
    }

    func finish(throwing error: Error? = nil) {
        lock.lock()
        guard !finished else {
            lock.unlock()
            return
        }
        finished = true
        terminalError = error
        let cont = continuation
        continuation = nil
        lock.unlock()

        if let error {
            cont?.resume(throwing: error)
        } else {
            cont?.resume()
        }
    }
}

private final class ProgressThrottle: @unchecked Sendable {
    private let lock = NSLock()
    private var lastReportedFraction: Double = -1.0
    private var lastReportDate = Date.distantPast

    func shouldEmit(fraction: Double) -> Bool {
        lock.lock()
        defer { lock.unlock() }

        let now = Date()
        if fraction >= 0.99 || abs(fraction - lastReportedFraction) >= 0.015 || now.timeIntervalSince(lastReportDate) >= 0.08 {
            lastReportedFraction = fraction
            lastReportDate = now
            return true
        }
        return false
    }
}

@MainActor
@Observable
public final class VideoCompressionEngine {
    public var isCompressing: Bool = false
    public var progress: Double = 0
    public var statusMessage: String = ""
    public var lastErrorMessage: String? = nil

    private var activeTask: Task<CompressionResult, Error>?

    public init() {}

    public func cancelCurrentCompression() {
        activeTask?.cancel()
        activeTask = nil
    }

    public func inspectVideo(at url: URL) async throws -> VideoInspectionMetadata {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw CompressionEngineError.fileNotFound
        }

        let fileSize = Self.fileSizeBytes(at: url)
        let asset = AVURLAsset(url: url)

        let duration = try await asset.load(.duration)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard let videoTrack = videoTracks.first else {
            throw CompressionEngineError.noVideoTrack
        }
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)

        let naturalSize = try await videoTrack.load(.naturalSize)
        guard naturalSize.width > 0, naturalSize.height > 0 else {
            throw CompressionEngineError.noVideoTrack
        }
        let preferredTransform = try await videoTrack.load(.preferredTransform)
        let nominalFrameRate = try await videoTrack.load(.nominalFrameRate)
        let estimatedDataRate = try await videoTrack.load(.estimatedDataRate)
        let formatDescriptions = try await videoTrack.load(.formatDescriptions)
        let commonMetadata = try await asset.load(.commonMetadata)
        let quickTimeMetadata = (try? await asset.loadMetadata(for: .quickTimeMetadata)) ?? []

        let transformed = CGRect(origin: .zero, size: naturalSize).applying(preferredTransform)
        let displayWidth = max(2, Int(abs(transformed.width).rounded()))
        let displayHeight = max(2, Int(abs(transformed.height).rounded()))

        let codecName: String
        if let firstDesc = formatDescriptions.first {
            let subType = CMFormatDescriptionGetMediaSubType(firstDesc)
            switch subType {
            case kCMVideoCodecType_HEVC:
                codecName = "HEVC"
            case kCMVideoCodecType_H264:
                codecName = "H.264"
            case kCMVideoCodecType_AppleProRes422, kCMVideoCodecType_AppleProRes4444:
                codecName = "ProRes"
            default:
                codecName = "Video"
            }
        } else {
            codecName = "Video"
        }

        var creationDate: Date?
        var hasLocation = false
        for item in commonMetadata {
            if item.commonKey == .commonKeyCreationDate {
                creationDate = try? await item.load(.dateValue)
            } else if item.commonKey == .commonKeyLocation {
                hasLocation = true
            }
        }
        if !hasLocation {
            for item in quickTimeMetadata where item.identifier == .quickTimeMetadataLocationISO6709 {
                hasLocation = true
            }
        }

        let rawDurationSeconds = CMTimeGetSeconds(duration)
        let safeDurationSeconds = rawDurationSeconds.isFinite ? max(0, rawDurationSeconds) : 0

        return VideoInspectionMetadata(
            fileName: url.lastPathComponent,
            durationSeconds: safeDurationSeconds,
            fileSizeBytes: fileSize,
            naturalWidth: displayWidth,
            naturalHeight: displayHeight,
            nominalFrameRate: Double(nominalFrameRate),
            estimatedDataRateBps: Double(estimatedDataRate),
            hasAudioTrack: !audioTracks.isEmpty,
            codecName: codecName,
            creationDate: creationDate,
            hasLocationMetadata: hasLocation
        )
    }

    public func compressVideo(
        sourceURL: URL,
        settings: CompressionSettings
    ) async throws -> CompressionResult {
        guard !isCompressing else {
            throw CompressionEngineError.busy
        }

        isCompressing = true
        progress = 0
        lastErrorMessage = nil
        statusMessage = L10n.tr("Preparing encoder...")

        let task = Task<CompressionResult, Error> { [weak self] in
            guard let self else {
                throw CancellationError()
            }
            return try await self.performTranscode(sourceURL: sourceURL, settings: settings)
        }
        activeTask = task

        defer {
            isCompressing = false
            activeTask = nil
        }

        do {
            let result = try await withTaskCancellationHandler {
                try await task.value
            } onCancel: {
                task.cancel()
            }
            progress = 1.0
            statusMessage = L10n.tr("Completed")
            return result
        } catch {
            if !(error is CancellationError) {
                lastErrorMessage = error.localizedDescription
            } else {
                statusMessage = L10n.tr("Cancelled")
            }
            throw error
        }
    }

    private func performTranscode(
        sourceURL: URL,
        settings: CompressionSettings
    ) async throws -> CompressionResult {
        let startDate = Date()
        let inspection = try await inspectVideo(at: sourceURL)
        try Task.checkCancellation()

        guard inspection.durationSeconds.isFinite, inspection.durationSeconds > 0.05 else {
            throw CompressionEngineError.invalidDuration
        }

        let alignedSize = BitrateCalculator.alignedDimensions(
            sourceWidth: inspection.naturalWidth,
            sourceHeight: inspection.naturalHeight,
            scaleOption: settings.resolutionScale
        )

        let estimate = BitrateCalculator.estimate(
            sourceBytes: inspection.fileSizeBytes,
            durationSeconds: inspection.durationSeconds,
            sourceVideoBitrateBps: inspection.estimatedDataRateBps > 0 ? inspection.estimatedDataRateBps : nil,
            settings: settings,
            hasAudio: inspection.hasAudioTrack
        )

        let sourceFPS = inspection.nominalFrameRate > 1 ? inspection.nominalFrameRate : 30.0
        let targetFPS: Int
        if let capFPS = settings.frameRateCap.maxFPS {
            targetFPS = max(1, min(capFPS, Int(sourceFPS.rounded())))
        } else {
            targetFPS = max(1, min(60, Int(sourceFPS.rounded())))
        }

        let asset = AVURLAsset(url: sourceURL)
        let assetDuration = try await asset.load(.duration)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard let videoTrack = videoTracks.first else {
            throw CompressionEngineError.noVideoTrack
        }
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        let naturalSize = try await videoTrack.load(.naturalSize)
        guard naturalSize.width > 0, naturalSize.height > 0 else {
            throw CompressionEngineError.noVideoTrack
        }
        let preferredTransform = try await videoTrack.load(.preferredTransform)

        let preservedMetadata: [AVMetadataItem]
        if settings.preserveMetadata {
            preservedMetadata = await Self.extractPreservedMetadata(from: asset)
        } else {
            preservedMetadata = []
        }

        try Task.checkCancellation()
        statusMessage = L10n.tr("Compressing video...")

        // Build upright, proportionally scaled composition preserving preferredTransform
        let transformedRect = CGRect(origin: .zero, size: naturalSize).applying(preferredTransform)
        let orientedWidth = max(2.0, abs(transformedRect.width))
        let orientedHeight = max(2.0, abs(transformedRect.height))

        let translateToOrigin = CGAffineTransform(
            translationX: -transformedRect.minX,
            y: -transformedRect.minY
        )
        let scaleTransform = CGAffineTransform(
            scaleX: CGFloat(alignedSize.width) / orientedWidth,
            y: CGFloat(alignedSize.height) / orientedHeight
        )
        let finalTransform = preferredTransform
            .concatenating(translateToOrigin)
            .concatenating(scaleTransform)

        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: assetDuration)
        let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: videoTrack)
        layerInstruction.setTransform(finalTransform, at: .zero)
        instruction.layerInstructions = [layerInstruction]

        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = CGSize(width: alignedSize.width, height: alignedSize.height)
        videoComposition.frameDuration = CMTime(value: 1, timescale: CMTimeScale(targetFPS))
        // Tone-map HDR / wide-color iPhone clips cleanly to Rec.709 SDR for 8-bit 4:2:0 encoding
        // so Discord, WhatsApp, Email, and older players avoid washed-out highlights.
        videoComposition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
        videoComposition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
        videoComposition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
        videoComposition.instructions = [instruction]

        let reader: AVAssetReader
        do {
            reader = try AVAssetReader(asset: asset)
        } catch {
            throw CompressionEngineError.readerInitializationFailed(error.localizedDescription)
        }

        let readerVideoSettings: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange)
        ]
        let videoOutput = AVAssetReaderVideoCompositionOutput(
            videoTracks: [videoTrack],
            videoSettings: readerVideoSettings
        )
        videoOutput.videoComposition = videoComposition
        videoOutput.alwaysCopiesSampleData = false
        guard reader.canAdd(videoOutput) else {
            throw CompressionEngineError.readerInitializationFailed("Cannot add video composition output.")
        }
        reader.add(videoOutput)

        var audioOutput: AVAssetReaderAudioMixOutput?
        if !audioTracks.isEmpty && !settings.stripAudio {
            let pcmSettings: [String: Any] = [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 2,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsNonInterleaved: false
            ]
            let candidateAudioOutput = AVAssetReaderAudioMixOutput(
                audioTracks: audioTracks,
                audioSettings: pcmSettings
            )
            candidateAudioOutput.alwaysCopiesSampleData = false
            if reader.canAdd(candidateAudioOutput) {
                reader.add(candidateAudioOutput)
                audioOutput = candidateAudioOutput
            }
        }

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClipSlim-\(UUID().uuidString).mp4")

        let writer: AVAssetWriter
        do {
            writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)
        } catch {
            throw CompressionEngineError.writerInitializationFailed(error.localizedDescription)
        }

        writer.shouldOptimizeForNetworkUse = true
        if !preservedMetadata.isEmpty {
            writer.metadata = preservedMetadata
        }

        var selectedCodec = settings.codec
        var avCodec: AVVideoCodecType = selectedCodec == .hevc ? .hevc : .h264
        var videoSettings = Self.makeVideoOutputSettings(
            codec: avCodec,
            width: alignedSize.width,
            height: alignedSize.height,
            bitrateBps: estimate.targetVideoBitrateBps,
            fps: targetFPS,
            includeColorProperties: true
        )

        if !writer.canApply(outputSettings: videoSettings, forMediaType: .video) {
            let fallbackNoColor = Self.makeVideoOutputSettings(
                codec: avCodec,
                width: alignedSize.width,
                height: alignedSize.height,
                bitrateBps: estimate.targetVideoBitrateBps,
                fps: targetFPS,
                includeColorProperties: false
            )
            if writer.canApply(outputSettings: fallbackNoColor, forMediaType: .video) {
                videoSettings = fallbackNoColor
            } else if avCodec == .hevc {
                selectedCodec = .h264
                avCodec = .h264
                let h264WithColor = Self.makeVideoOutputSettings(
                    codec: avCodec,
                    width: alignedSize.width,
                    height: alignedSize.height,
                    bitrateBps: estimate.targetVideoBitrateBps,
                    fps: targetFPS,
                    includeColorProperties: true
                )
                if writer.canApply(outputSettings: h264WithColor, forMediaType: .video) {
                    videoSettings = h264WithColor
                } else {
                    videoSettings = Self.makeVideoOutputSettings(
                        codec: avCodec,
                        width: alignedSize.width,
                        height: alignedSize.height,
                        bitrateBps: estimate.targetVideoBitrateBps,
                        fps: targetFPS,
                        includeColorProperties: false
                    )
                }
            }
        }

        guard writer.canApply(outputSettings: videoSettings, forMediaType: .video) else {
            throw CompressionEngineError.writerInitializationFailed("Unsupported video encoder settings.")
        }

        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoInput.expectsMediaDataInRealTime = false
        guard writer.canAdd(videoInput) else {
            throw CompressionEngineError.writerInitializationFailed("Cannot add video writer input.")
        }
        writer.add(videoInput)

        var audioInput: AVAssetWriterInput?
        if audioOutput != nil {
            let aacSettings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: max(64_000, estimate.targetAudioBitrateBps)
            ]
            if writer.canApply(outputSettings: aacSettings, forMediaType: .audio) {
                let input = AVAssetWriterInput(mediaType: .audio, outputSettings: aacSettings)
                input.expectsMediaDataInRealTime = false
                if writer.canAdd(input) {
                    writer.add(input)
                    audioInput = input
                } else {
                    audioOutput = nil
                }
            } else {
                audioOutput = nil
            }
        }

        guard writer.startWriting() else {
            try? FileManager.default.removeItem(at: outputURL)
            throw CompressionEngineError.writerInitializationFailed(
                writer.error?.localizedDescription ?? "startWriting failed"
            )
        }
        guard reader.startReading() else {
            writer.cancelWriting()
            try? FileManager.default.removeItem(at: outputURL)
            throw CompressionEngineError.readerInitializationFailed(
                reader.error?.localizedDescription ?? "startReading failed"
            )
        }
        writer.startSession(atSourceTime: .zero)

        let rwQueue = DispatchQueue(label: "com.helpfulbench.videocompressor.rw", qos: .userInitiated)
        let cancellationFlag = AtomicCancellationFlag()
        let throttle = ProgressThrottle()
        let totalDuration = inspection.durationSeconds

        do {
            let activeAudioOutput = audioOutput
            let activeAudioInput = audioInput

            async let videoPump: Void = Self.pumpSamples(
                reader: reader,
                readerOutput: videoOutput,
                writer: writer,
                writerInput: videoInput,
                queue: rwQueue,
                cancellationFlag: cancellationFlag,
                totalDurationSeconds: totalDuration,
                onProgress: { [weak self] fraction in
                    guard throttle.shouldEmit(fraction: fraction) else { return }
                    Task { @MainActor [weak self] in
                        self?.progress = fraction
                    }
                }
            )

            async let audioPump: Void = {
                if let activeAudioOutput, let activeAudioInput {
                    try await Self.pumpSamples(
                        reader: reader,
                        readerOutput: activeAudioOutput,
                        writer: writer,
                        writerInput: activeAudioInput,
                        queue: rwQueue,
                        cancellationFlag: cancellationFlag,
                        totalDurationSeconds: totalDuration,
                        onProgress: nil
                    )
                }
            }()

            _ = try await (videoPump, audioPump)
            try Task.checkCancellation()

            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                writer.finishWriting {
                    continuation.resume()
                }
            }

            try Task.checkCancellation()
            if writer.status == .failed {
                throw CompressionEngineError.transcodeFailed(
                    writer.error?.localizedDescription ?? "AVAssetWriter failed"
                )
            }
            if Task.isCancelled || writer.status == .cancelled || cancellationFlag.isCancelled {
                throw CancellationError()
            }

            let outputBytes = Self.fileSizeBytes(at: outputURL)
            guard outputBytes > 0 else {
                throw CompressionEngineError.transcodeFailed("Output file is empty.")
            }

            let elapsed = max(0.01, Date().timeIntervalSince(startDate))
            return CompressionResult(
                outputURL: outputURL,
                sourceBytes: inspection.fileSizeBytes,
                outputBytes: outputBytes,
                durationSeconds: inspection.durationSeconds,
                outputWidth: alignedSize.width,
                outputHeight: alignedSize.height,
                codec: selectedCodec,
                preset: settings.preset,
                elapsedSeconds: elapsed,
                didPreserveMetadata: settings.preserveMetadata && !preservedMetadata.isEmpty
            )
        } catch {
            cancellationFlag.cancel()
            rwQueue.async {
                reader.cancelReading()
                writer.cancelWriting()
                try? FileManager.default.removeItem(at: outputURL)
            }
            throw error
        }
    }

    nonisolated private static func pumpSamples(
        reader: AVAssetReader,
        readerOutput: AVAssetReaderOutput,
        writer: AVAssetWriter,
        writerInput: AVAssetWriterInput,
        queue: DispatchQueue,
        cancellationFlag: AtomicCancellationFlag,
        totalDurationSeconds: Double,
        onProgress: (@Sendable (Double) -> Void)?
    ) async throws {
        let pumpState = TrackPumpState()

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                pumpState.setContinuation(continuation)

                writerInput.requestMediaDataWhenReady(on: queue) {
                    while writerInput.isReadyForMoreMediaData {
                        if cancellationFlag.isCancelled {
                            if writer.status == .writing {
                                writerInput.markAsFinished()
                            }
                            pumpState.finish(throwing: CancellationError())
                            return
                        }

                        if reader.status == .failed {
                            if writer.status == .writing {
                                writerInput.markAsFinished()
                            }
                            pumpState.finish(
                                throwing: reader.error
                                    ?? CompressionEngineError.transcodeFailed("Asset reader failed.")
                            )
                            return
                        }

                        if reader.status == .cancelled {
                            if writer.status == .writing {
                                writerInput.markAsFinished()
                            }
                            pumpState.finish(throwing: CancellationError())
                            return
                        }

                        if let sampleBuffer = readerOutput.copyNextSampleBuffer() {
                            if let onProgress {
                                let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
                                if pts.isValid && totalDurationSeconds > 0 {
                                    let fraction = min(0.99, max(0.0, CMTimeGetSeconds(pts) / totalDurationSeconds))
                                    onProgress(fraction)
                                }
                            }

                            if !writerInput.append(sampleBuffer) {
                                if writer.status == .writing {
                                    writerInput.markAsFinished()
                                }
                                pumpState.finish(
                                    throwing: writer.error
                                        ?? CompressionEngineError.transcodeFailed("Asset writer append failed.")
                                )
                                return
                            }
                        } else {
                            if writer.status == .writing {
                                writerInput.markAsFinished()
                            }
                            if reader.status == .failed {
                                pumpState.finish(
                                    throwing: reader.error
                                        ?? CompressionEngineError.transcodeFailed("Asset reader failed.")
                                )
                            } else if reader.status == .cancelled || cancellationFlag.isCancelled {
                                pumpState.finish(throwing: CancellationError())
                            } else {
                                pumpState.finish()
                            }
                            return
                        }
                    }
                }
            }
        } onCancel: {
            cancellationFlag.cancel()
            pumpState.finish(throwing: CancellationError())
        }
    }

    nonisolated private static func makeVideoOutputSettings(
        codec: AVVideoCodecType,
        width: Int,
        height: Int,
        bitrateBps: Int,
        fps: Int,
        includeColorProperties: Bool = true
    ) -> [String: Any] {
        var compressionProperties: [String: Any] = [
            AVVideoAverageBitRateKey: bitrateBps,
            AVVideoExpectedSourceFrameRateKey: fps,
            AVVideoMaxKeyFrameIntervalKey: max(1, fps * 2)
        ]
        if codec == .h264 {
            compressionProperties[AVVideoProfileLevelKey] = AVVideoProfileLevelH264HighAutoLevel
        }
        var output: [String: Any] = [
            AVVideoCodecKey: codec,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: compressionProperties
        ]
        if includeColorProperties {
            output[AVVideoColorPropertiesKey] = [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2
            ]
        }
        return output
    }

    nonisolated private static func extractPreservedMetadata(from asset: AVURLAsset) async -> [AVMetadataItem] {
        let common = (try? await asset.load(.commonMetadata)) ?? []
        let quickTime = (try? await asset.loadMetadata(for: .quickTimeMetadata)) ?? []

        let allowedCommonKeys: Set<AVMetadataKey> = [
            .commonKeyCreationDate,
            .commonKeyLocation,
            .commonKeyMake,
            .commonKeyModel
        ]

        var preserved: [AVMetadataItem] = []
        var hasLocation = false
        var hasCreationDate = false

        for item in common {
            guard let commonKey = item.commonKey, allowedCommonKeys.contains(commonKey),
                  let value = try? await item.load(.value) else {
                continue
            }
            let mutable = AVMutableMetadataItem()
            mutable.keySpace = .common
            mutable.key = commonKey.rawValue as NSString
            mutable.value = value
            mutable.dataType = try? await item.load(.dataType)
            preserved.append(mutable)

            if commonKey == .commonKeyLocation { hasLocation = true }
            if commonKey == .commonKeyCreationDate { hasCreationDate = true }
        }

        for item in quickTime {
            if item.identifier == .quickTimeMetadataLocationISO6709, !hasLocation,
               let value = try? await item.load(.value) {
                let mutable = AVMutableMetadataItem()
                mutable.keySpace = .common
                mutable.key = AVMetadataKey.commonKeyLocation.rawValue as NSString
                mutable.value = value
                mutable.dataType = try? await item.load(.dataType)
                preserved.append(mutable)
                hasLocation = true
            } else if item.identifier == .quickTimeMetadataCreationDate, !hasCreationDate,
                      let value = try? await item.load(.value) {
                let mutable = AVMutableMetadataItem()
                mutable.keySpace = .common
                mutable.key = AVMetadataKey.commonKeyCreationDate.rawValue as NSString
                mutable.value = value
                mutable.dataType = try? await item.load(.dataType)
                preserved.append(mutable)
                hasCreationDate = true
            }
        }

        return preserved
    }

    nonisolated public static func fileSizeBytes(at url: URL) -> Int64 {
        var mutableURL = url
        mutableURL.removeCachedResourceValue(forKey: .fileSizeKey)
        mutableURL.removeCachedResourceValue(forKey: .totalFileSizeKey)
        if let resourceValues = try? mutableURL.resourceValues(forKeys: [.fileSizeKey]),
           let size = resourceValues.fileSize {
            return Int64(size)
        }
        if let resourceValues = try? mutableURL.resourceValues(forKeys: [.totalFileSizeKey]),
           let totalSize = resourceValues.totalFileSize {
            return Int64(totalSize)
        }
        return 0
    }
}

public enum SampleVideoGenerator {
    /// Synthesizes a local 3-second high-bitrate `.mp4` clip using `AVAssetWriter` + `CVPixelBuffer`
    /// so single and batch compression flows work immediately inside iOS Simulator without Photo Library imports.
    public static func generateSampleVideo(
        durationSeconds: Double = 3.0,
        width: Int = 1280,
        height: Int = 720,
        fps: Int = 30,
        targetBitrateBps: Int = 10_000_000,
        fileNamePrefix: String = "ClipSlim-Sample"
    ) async throws -> URL {
        let safeWidth = max(2, (width / 2) * 2)
        let safeHeight = max(2, (height / 2) * 2)
        let safeFPS = max(15, min(60, fps))
        let totalFrames = max(safeFPS, Int((max(1.0, durationSeconds) * Double(safeFPS)).rounded()))

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(fileNamePrefix)-\(UUID().uuidString.prefix(8)).mp4")

        if FileManager.default.fileExists(atPath: outputURL.path) {
            try? FileManager.default.removeItem(at: outputURL)
        }

        let writer: AVAssetWriter
        do {
            writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)
        } catch {
            throw CompressionEngineError.sampleGenerationFailed(error.localizedDescription)
        }

        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: safeWidth,
            AVVideoHeightKey: safeHeight,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: targetBitrateBps,
                AVVideoExpectedSourceFrameRateKey: safeFPS,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
            ]
        ]

        let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        input.expectsMediaDataInRealTime = false

        let pixelBufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            kCVPixelBufferWidthKey as String: safeWidth,
            kCVPixelBufferHeightKey as String: safeHeight
        ]

        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: pixelBufferAttributes
        )

        guard writer.canAdd(input) else {
            throw CompressionEngineError.sampleGenerationFailed("Cannot attach sample video writer input.")
        }
        writer.add(input)

        guard writer.startWriting() else {
            throw CompressionEngineError.sampleGenerationFailed(
                writer.error?.localizedDescription ?? "startWriting failed"
            )
        }
        writer.startSession(atSourceTime: .zero)

        do {
            for frameIndex in 0..<totalFrames {
                try Task.checkCancellation()

                while !input.isReadyForMoreMediaData {
                    try Task.checkCancellation()
                    try await Task.sleep(nanoseconds: 5_000_000)
                }

                guard let pool = adaptor.pixelBufferPool else {
                    throw CompressionEngineError.sampleGenerationFailed("Missing CVPixelBufferPool.")
                }

                var pixelBufferOut: CVPixelBuffer?
                let createStatus = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBufferOut)
                guard createStatus == kCVReturnSuccess, let pixelBuffer = pixelBufferOut else {
                    throw CompressionEngineError.sampleGenerationFailed("Failed to allocate CVPixelBuffer.")
                }

                fillSamplePattern(
                    pixelBuffer: pixelBuffer,
                    frameIndex: frameIndex,
                    totalFrames: totalFrames,
                    width: safeWidth,
                    height: safeHeight
                )

                let presentationTime = CMTime(value: Int64(frameIndex), timescale: CMTimeScale(safeFPS))
                if !adaptor.append(pixelBuffer, withPresentationTime: presentationTime) {
                    throw CompressionEngineError.sampleGenerationFailed(
                        writer.error?.localizedDescription ?? "Failed appending sample frame."
                    )
                }
            }

            if writer.status == .writing {
                input.markAsFinished()
            }
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                writer.finishWriting {
                    continuation.resume()
                }
            }

            try Task.checkCancellation()
            if writer.status != .completed {
                throw CompressionEngineError.sampleGenerationFailed(
                    writer.error?.localizedDescription ?? "Sample video finishing failed."
                )
            }

            return outputURL
        } catch {
            writer.cancelWriting()
            try? FileManager.default.removeItem(at: outputURL)
            throw error
        }
    }

    private static func fillSamplePattern(
        pixelBuffer: CVPixelBuffer,
        frameIndex: Int,
        totalFrames: Int,
        width: Int,
        height: Int
    ) {
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else { return }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let buffer = baseAddress.assumingMemoryBound(to: UInt8.self)

        let phase = (frameIndex * 7) % 255
        let progressX = Int((Double(frameIndex) / Double(max(1, totalFrames))) * Double(width))
        let barHalfWidth = max(12, width / 28)

        for y in 0..<height {
            let rowOffset = y * bytesPerRow
            let yFactor = (y * 255) / max(1, height)
            let stripe = ((y + frameIndex * 6) / 36) % 2 == 0 ? 18 : 0

            for x in 0..<width {
                let idx = rowOffset + x * 4
                let xFactor = (x * 255) / max(1, width)
                let isSweepingBar = abs(x - progressX) <= barHalfWidth

                if isSweepingBar {
                    buffer[idx] = 250     // B
                    buffer[idx + 1] = 230 // G
                    buffer[idx + 2] = 90  // R
                    buffer[idx + 3] = 255 // A
                } else {
                    let b = UInt8((xFactor &+ phase &+ stripe) % 256)
                    let g = UInt8((yFactor &+ (phase / 2) &+ stripe) % 256)
                    let r = UInt8(((255 - xFactor / 2) &+ (yFactor / 3)) % 256)
                    buffer[idx] = b
                    buffer[idx + 1] = g
                    buffer[idx + 2] = r
                    buffer[idx + 3] = 255
                }
            }
        }
    }
}
