import Foundation
import SwiftData

@Model
public final class ScanSessionRecord {
    public var id: UUID
    public var scannedAt: Date
    public var totalAssetsScanned: Int
    public var duplicateCount: Int
    public var similarCount: Int
    public var blurryCount: Int
    public var screenshotCount: Int
    public var largeVideoCount: Int
    public var reclaimableBytes: Int64
    public var scanDurationSeconds: Double
    public var isDemo: Bool

    public init(
        id: UUID = UUID(),
        scannedAt: Date = Date(),
        totalAssetsScanned: Int,
        duplicateCount: Int,
        similarCount: Int,
        blurryCount: Int,
        screenshotCount: Int,
        largeVideoCount: Int,
        reclaimableBytes: Int64,
        scanDurationSeconds: Double,
        isDemo: Bool = false
    ) {
        self.id = id
        self.scannedAt = scannedAt
        self.totalAssetsScanned = max(0, totalAssetsScanned)
        self.duplicateCount = max(0, duplicateCount)
        self.similarCount = max(0, similarCount)
        self.blurryCount = max(0, blurryCount)
        self.screenshotCount = max(0, screenshotCount)
        self.largeVideoCount = max(0, largeVideoCount)
        self.reclaimableBytes = max(0, reclaimableBytes)
        self.scanDurationSeconds = max(0, scanDurationSeconds)
        self.isDemo = isDemo
    }
}
