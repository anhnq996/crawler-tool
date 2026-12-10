import Foundation

public struct VolumeStorageSnapshot: Equatable, Sendable {
    public let totalBytes: Int64
    public let availableBytes: Int64
    public let usedBytes: Int64

    public init(totalBytes: Int64, availableBytes: Int64, usedBytes: Int64) {
        self.totalBytes = totalBytes
        self.availableBytes = availableBytes
        self.usedBytes = usedBytes
    }
}

public enum DeviceStorageService {
    public static func readVolumeStorage() -> VolumeStorageSnapshot {
        let homeURL = URL(fileURLWithPath: NSHomeDirectory())
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]

        if let values = try? homeURL.resourceValues(forKeys: keys),
           let totalInt = values.volumeTotalCapacity,
           totalInt > 0 {
            let total = Int64(totalInt)
            let availableImportant = values.volumeAvailableCapacityForImportantUsage ?? 0
            let availableStandard = Int64(values.volumeAvailableCapacity ?? 0)
            let available = max(0, min(total, availableImportant > 0 ? availableImportant : availableStandard))
            let used = max(0, total - available)
            return VolumeStorageSnapshot(totalBytes: total, availableBytes: available, usedBytes: used)
        }

        // Graceful fallback for constrained environments
        let fallbackTotal: Int64 = 128 * 1024 * 1024 * 1024
        let fallbackAvailable: Int64 = 42 * 1024 * 1024 * 1024
        return VolumeStorageSnapshot(
            totalBytes: fallbackTotal,
            availableBytes: fallbackAvailable,
            usedBytes: fallbackTotal - fallbackAvailable
        )
    }

    /// Computes a disjoint, non-overlapping `StorageBreakdown` so category reclaimable totals
    /// never double-count assets appearing in multiple candidate lists.
    public static func buildBreakdown(
        volume: VolumeStorageSnapshot,
        allScannedItems: [PhotoAssetItem],
        exactClusters: [PhotoCluster],
        similarClusters: [PhotoCluster],
        blurryItems: [PhotoAssetItem],
        screenshotItems: [PhotoAssetItem],
        largeVideoItems: [PhotoAssetItem]
    ) -> StorageBreakdown {
        let scannedBytes = allScannedItems.reduce(0) { $0 + max(0, $1.fileSizeBytes) }
        var countedIDs = Set<String>()

        var duplicateBytes: Int64 = 0
        for cluster in exactClusters {
            for item in cluster.items where item.id != cluster.bestShotID {
                if countedIDs.insert(item.id).inserted {
                    duplicateBytes += max(0, item.fileSizeBytes)
                }
            }
        }

        var similarBytes: Int64 = 0
        for cluster in similarClusters {
            for item in cluster.items where item.id != cluster.bestShotID {
                if countedIDs.insert(item.id).inserted {
                    similarBytes += max(0, item.fileSizeBytes)
                }
            }
        }

        var blurryBytes: Int64 = 0
        for item in blurryItems where countedIDs.insert(item.id).inserted {
            blurryBytes += max(0, item.fileSizeBytes)
        }

        var screenshotBytes: Int64 = 0
        for item in screenshotItems where countedIDs.insert(item.id).inserted {
            screenshotBytes += max(0, item.fileSizeBytes)
        }

        var videoBytes: Int64 = 0
        for item in largeVideoItems where countedIDs.insert(item.id).inserted {
            videoBytes += max(0, item.fileSizeBytes)
        }

        return StorageBreakdown(
            totalDeviceBytes: volume.totalBytes,
            usedDeviceBytes: volume.usedBytes,
            availableDeviceBytes: volume.availableBytes,
            scannedLibraryBytes: scannedBytes,
            reclaimableDuplicateBytes: duplicateBytes,
            reclaimableSimilarBytes: similarBytes,
            reclaimableBlurryBytes: blurryBytes,
            reclaimableScreenshotBytes: screenshotBytes,
            reclaimableVideoBytes: videoBytes
        )
    }
}
