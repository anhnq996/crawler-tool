import Foundation

public struct CompressionSettings: Codable, Hashable, Sendable {
    public var preset: CompressionPreset
    public var codec: VideoCodecChoice
    public var resolutionScale: ResolutionScaleOption
    public var frameRateCap: FrameRateCapOption
    public var customTargetMB: Double
    public var preserveMetadata: Bool
    public var useCleanAudioBitrate: Bool
    public var stripAudio: Bool

    public init(
        preset: CompressionPreset = .balancedHEVC,
        codec: VideoCodecChoice = .hevc,
        resolutionScale: ResolutionScaleOption = .original,
        frameRateCap: FrameRateCapOption = .original,
        customTargetMB: Double = AppConstants.defaultCustomTargetMB,
        preserveMetadata: Bool = true,
        useCleanAudioBitrate: Bool = false,
        stripAudio: Bool = false
    ) {
        self.preset = preset
        self.codec = codec
        self.resolutionScale = resolutionScale
        self.frameRateCap = frameRateCap
        self.customTargetMB = max(AppConstants.customTargetMinMB, min(AppConstants.customTargetMaxMB, customTargetMB))
        self.preserveMetadata = preserveMetadata
        self.useCleanAudioBitrate = useCleanAudioBitrate
        self.stripAudio = stripAudio
    }

    public static func forPreset(
        _ preset: CompressionPreset,
        customTargetMB: Double = AppConstants.defaultCustomTargetMB,
        preserveMetadata: Bool = true,
        useCleanAudioBitrate: Bool = false,
        stripAudio: Bool = false
    ) -> CompressionSettings {
        CompressionSettings(
            preset: preset,
            codec: preset.defaultCodec,
            resolutionScale: preset.defaultResolutionScale,
            frameRateCap: preset.defaultFrameRateCap,
            customTargetMB: customTargetMB,
            preserveMetadata: preserveMetadata,
            useCleanAudioBitrate: useCleanAudioBitrate,
            stripAudio: stripAudio
        )
    }
}

public struct VideoInspectionMetadata: Hashable, Sendable {
    public let fileName: String
    public let durationSeconds: Double
    public let fileSizeBytes: Int64
    public let naturalWidth: Int
    public let naturalHeight: Int
    public let nominalFrameRate: Double
    public let estimatedDataRateBps: Double
    public let hasAudioTrack: Bool
    public let codecName: String
    public let creationDate: Date?
    public let hasLocationMetadata: Bool

    public init(
        fileName: String,
        durationSeconds: Double,
        fileSizeBytes: Int64,
        naturalWidth: Int,
        naturalHeight: Int,
        nominalFrameRate: Double,
        estimatedDataRateBps: Double,
        hasAudioTrack: Bool,
        codecName: String,
        creationDate: Date? = nil,
        hasLocationMetadata: Bool = false
    ) {
        self.fileName = fileName
        self.durationSeconds = durationSeconds
        self.fileSizeBytes = fileSizeBytes
        self.naturalWidth = naturalWidth
        self.naturalHeight = naturalHeight
        self.nominalFrameRate = nominalFrameRate
        self.estimatedDataRateBps = estimatedDataRateBps
        self.hasAudioTrack = hasAudioTrack
        self.codecName = codecName
        self.creationDate = creationDate
        self.hasLocationMetadata = hasLocationMetadata
    }

    public var resolutionLabel: String {
        "\(naturalWidth)×\(naturalHeight)"
    }
}

public struct CompressionResult: Hashable, Sendable {
    public let outputURL: URL
    public let sourceBytes: Int64
    public let outputBytes: Int64
    public let durationSeconds: Double
    public let outputWidth: Int
    public let outputHeight: Int
    public let codec: VideoCodecChoice
    public let preset: CompressionPreset
    public let elapsedSeconds: Double
    public let didPreserveMetadata: Bool

    public init(
        outputURL: URL,
        sourceBytes: Int64,
        outputBytes: Int64,
        durationSeconds: Double,
        outputWidth: Int,
        outputHeight: Int,
        codec: VideoCodecChoice,
        preset: CompressionPreset,
        elapsedSeconds: Double,
        didPreserveMetadata: Bool
    ) {
        self.outputURL = outputURL
        self.sourceBytes = sourceBytes
        self.outputBytes = outputBytes
        self.durationSeconds = durationSeconds
        self.outputWidth = outputWidth
        self.outputHeight = outputHeight
        self.codec = codec
        self.preset = preset
        self.elapsedSeconds = elapsedSeconds
        self.didPreserveMetadata = didPreserveMetadata
    }

    public var savedBytes: Int64 {
        max(0, sourceBytes - outputBytes)
    }

    public var savingsPercent: Double {
        ByteFormatting.savingsPercentage(sourceBytes: sourceBytes, outputBytes: outputBytes)
    }

    public var resolutionLabel: String {
        "\(outputWidth)×\(outputHeight)"
    }
}

public enum BatchItemStatus: String, Codable, Sendable {
    case pending
    case inspecting
    case compressing
    case completed
    case failed
    case cancelled
}

public struct BatchQueueItem: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let sourceURL: URL
    public let fileName: String
    public var metadata: VideoInspectionMetadata?
    public var status: BatchItemStatus
    public var progress: Double
    public var outputURL: URL?
    public var outputBytes: Int64
    public var errorMessage: String?

    public init(
        id: UUID = UUID(),
        sourceURL: URL,
        fileName: String,
        metadata: VideoInspectionMetadata? = nil,
        status: BatchItemStatus = .pending,
        progress: Double = 0,
        outputURL: URL? = nil,
        outputBytes: Int64 = 0,
        errorMessage: String? = nil
    ) {
        self.id = id
        self.sourceURL = sourceURL
        self.fileName = fileName
        self.metadata = metadata
        self.status = status
        self.progress = progress
        self.outputURL = outputURL
        self.outputBytes = outputBytes
        self.errorMessage = errorMessage
    }

    public var sourceBytes: Int64 {
        metadata?.fileSizeBytes ?? 0
    }

    public var savedBytes: Int64 {
        guard status == .completed, sourceBytes > 0 else { return 0 }
        return max(0, sourceBytes - outputBytes)
    }
}
