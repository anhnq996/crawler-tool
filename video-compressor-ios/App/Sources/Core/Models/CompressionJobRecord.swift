import Foundation
import SwiftData

@Model
public final class CompressionJobRecord {
    public var id: UUID = UUID()
    public var fileName: String = "Video.mp4"
    public var presetRawValue: String = CompressionPreset.balancedHEVC.rawValue
    public var codecRawValue: String = VideoCodecChoice.hevc.rawValue
    public var resolutionLabel: String = "1920×1080"
    public var durationSeconds: Double = 0
    public var sourceBytes: Int64 = 0
    public var outputBytes: Int64 = 0
    public var savedToPhotos: Bool = false
    public var preservedMetadata: Bool = true
    public var isDemoSample: Bool = false
    public var createdAt: Date = Date()

    public var preset: CompressionPreset {
        get { CompressionPreset(rawValue: presetRawValue) ?? .balancedHEVC }
        set { presetRawValue = newValue.rawValue }
    }

    public var codec: VideoCodecChoice {
        get { VideoCodecChoice(rawValue: codecRawValue) ?? .hevc }
        set { codecRawValue = newValue.rawValue }
    }

    public var savedBytes: Int64 {
        max(0, sourceBytes - outputBytes)
    }

    public var savingsPercent: Double {
        ByteFormatting.savingsPercentage(sourceBytes: sourceBytes, outputBytes: outputBytes)
    }

    public init(
        id: UUID = UUID(),
        fileName: String,
        preset: CompressionPreset = .balancedHEVC,
        codec: VideoCodecChoice = .hevc,
        resolutionLabel: String = "1920×1080",
        durationSeconds: Double = 0,
        sourceBytes: Int64,
        outputBytes: Int64,
        savedToPhotos: Bool = false,
        preservedMetadata: Bool = true,
        isDemoSample: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.fileName = Self.sanitizeFileName(fileName)
        self.presetRawValue = preset.rawValue
        self.codecRawValue = codec.rawValue
        self.resolutionLabel = resolutionLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        self.durationSeconds = max(0, durationSeconds)
        self.sourceBytes = max(0, sourceBytes)
        self.outputBytes = max(0, outputBytes)
        self.savedToPhotos = savedToPhotos
        self.preservedMetadata = preservedMetadata
        self.isDemoSample = isDemoSample
        self.createdAt = createdAt
    }

    public func toWidgetRecentJob() -> WidgetRecentJob {
        WidgetRecentJob(
            id: id,
            fileName: fileName,
            preset: preset,
            sourceBytes: sourceBytes,
            outputBytes: outputBytes,
            createdAt: createdAt
        )
    }

    public static func sanitizeFileName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Compressed_Video.mp4" : String(trimmed.prefix(120))
    }
}
