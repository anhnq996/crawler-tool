import AVFoundation
import Foundation
import Photos

public struct VideoCompressionResult: Equatable, Sendable {
    public let originalBytes: Int64
    public let compressedBytes: Int64
    public let savedBytes: Int64
    public let savedAssetIdentifier: String?
    public let isSimulated: Bool

    public init(
        originalBytes: Int64,
        compressedBytes: Int64,
        savedBytes: Int64,
        savedAssetIdentifier: String?,
        isSimulated: Bool
    ) {
        self.originalBytes = originalBytes
        self.compressedBytes = compressedBytes
        self.savedBytes = savedBytes
        self.savedAssetIdentifier = savedAssetIdentifier
        self.isSimulated = isSimulated
    }
}

public enum VideoCompressionError: LocalizedError {
    case assetNotFound
    case exportSessionUnavailable
    case exportFailed(String)

    public var errorDescription: String? {
        switch self {
        case .assetNotFound:
            return L10n.tr("Could not access the selected video locally on this device.")
        case .exportSessionUnavailable:
            return L10n.tr("Video compression preset is not compatible with this video format.")
        case .exportFailed(let reason):
            return reason
        }
    }
}

private final class LockedStringBox: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: String?

    var value: String? {
        get {
            lock.lock()
            defer { lock.unlock() }
            return storage
        }
        set {
            lock.lock()
            storage = newValue
            lock.unlock()
        }
    }
}

public enum VideoCompressorService {
    public static func avPreset(for preset: VideoCompressionPreset) -> String {
        switch preset {
        case .smallFile:
            return AVAssetExportPresetMediumQuality
        case .balanced720p:
            return AVAssetExportPreset1280x720
        case .crisp1080p:
            return AVAssetExportPreset1920x1080
        }
    }

    public static func estimateCompressedSize(
        originalBytes: Int64,
        preset: VideoCompressionPreset
    ) -> Int64 {
        max(1024, Int64((Double(max(0, originalBytes)) * preset.estimatedRetentionRatio).rounded()))
    }

    public static func compressItem(
        _ item: PhotoAssetItem,
        preset: VideoCompressionPreset
    ) async throws -> VideoCompressionResult {
        if item.isDemo {
            try await Task.sleep(for: .milliseconds(550))
            let compressed = estimateCompressedSize(originalBytes: item.fileSizeBytes, preset: preset)
            let saved = max(0, item.fileSizeBytes - compressed)
            DemoPhotoLibraryProvider.shared.overrideFileSize(id: item.id, newSizeBytes: compressed)
            return VideoCompressionResult(
                originalBytes: item.fileSizeBytes,
                compressedBytes: compressed,
                savedBytes: saved,
                savedAssetIdentifier: nil,
                isSimulated: true
            )
        }

        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: [item.id], options: nil)
        guard let asset = fetchResult.firstObject else {
            throw VideoCompressionError.assetNotFound
        }

        let avAsset = try await requestAVAsset(for: asset)
        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("CleanRoll-Compressed-\(UUID().uuidString).mp4")
        defer {
            try? FileManager.default.removeItem(at: outputURL)
        }

        let exportPreset = avPreset(for: preset)
        guard let exporter = AVAssetExportSession(asset: avAsset, presetName: exportPreset)
                ?? AVAssetExportSession(asset: avAsset, presetName: AVAssetExportPresetMediumQuality) else {
            throw VideoCompressionError.exportSessionUnavailable
        }

        exporter.outputURL = outputURL
        exporter.outputFileType = .mp4
        exporter.shouldOptimizeForNetworkUse = true

        await exporter.export()

        if exporter.status != .completed {
            let reason = exporter.error?.localizedDescription ?? L10n.tr("Video export did not complete.")
            throw VideoCompressionError.exportFailed(reason)
        }

        let resourceValues = try? outputURL.resourceValues(forKeys: [.fileSizeKey])
        let compressedBytes: Int64
        if let fileSize = resourceValues?.fileSize, fileSize > 0 {
            compressedBytes = Int64(fileSize)
        } else {
            compressedBytes = estimateCompressedSize(originalBytes: item.fileSizeBytes, preset: preset)
        }

        let createdIDBox = LockedStringBox()
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: outputURL)
            createdIDBox.value = request?.placeholderForCreatedAsset?.localIdentifier
        }

        let savedBytes = max(0, item.fileSizeBytes - compressedBytes)
        return VideoCompressionResult(
            originalBytes: item.fileSizeBytes,
            compressedBytes: compressedBytes,
            savedBytes: savedBytes,
            savedAssetIdentifier: createdIDBox.value,
            isSimulated: false
        )
    }

    private static func requestAVAsset(for asset: PHAsset) async throws -> AVAsset {
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = false
        options.deliveryMode = .highQualityFormat

        return try await withCheckedThrowingContinuation { continuation in
            let lock = NSLock()
            var didResume = false

            PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, info in
                lock.lock()
                defer { lock.unlock() }
                guard !didResume else { return }
                didResume = true

                if let avAsset {
                    continuation.resume(returning: avAsset)
                } else if let error = info?[PHImageErrorKey] as? Error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(throwing: VideoCompressionError.assetNotFound)
                }
            }
        }
    }
}
