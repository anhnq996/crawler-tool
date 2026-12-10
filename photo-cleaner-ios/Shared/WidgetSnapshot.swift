import Foundation

public struct WidgetStorageSummary: Codable, Hashable, Sendable {
    public let totalDeviceBytes: Int64
    public let usedDeviceBytes: Int64
    public let reclaimableBytes: Int64
    public let stagedCount: Int
    public let stagedBytes: Int64
    public let lifetimeReclaimedBytes: Int64
    public let duplicateCount: Int
    public let similarCount: Int
    public let blurryCount: Int
    public let screenshotCount: Int
    public let largeVideoCount: Int
    public let remainingFreeToday: Int
    public let isPro: Bool
    public let isDemo: Bool
    public let lastScanDate: Date?
    public let updatedAt: Date

    public init(
        totalDeviceBytes: Int64,
        usedDeviceBytes: Int64,
        reclaimableBytes: Int64,
        stagedCount: Int,
        stagedBytes: Int64,
        lifetimeReclaimedBytes: Int64,
        duplicateCount: Int,
        similarCount: Int,
        blurryCount: Int,
        screenshotCount: Int,
        largeVideoCount: Int,
        remainingFreeToday: Int,
        isPro: Bool,
        isDemo: Bool,
        lastScanDate: Date?,
        updatedAt: Date = Date()
    ) {
        self.totalDeviceBytes = totalDeviceBytes
        self.usedDeviceBytes = usedDeviceBytes
        self.reclaimableBytes = reclaimableBytes
        self.stagedCount = stagedCount
        self.stagedBytes = stagedBytes
        self.lifetimeReclaimedBytes = lifetimeReclaimedBytes
        self.duplicateCount = duplicateCount
        self.similarCount = similarCount
        self.blurryCount = blurryCount
        self.screenshotCount = screenshotCount
        self.largeVideoCount = largeVideoCount
        self.remainingFreeToday = remainingFreeToday
        self.isPro = isPro
        self.isDemo = isDemo
        self.lastScanDate = lastScanDate
        self.updatedAt = updatedAt
    }

    public var usedFraction: Double {
        guard totalDeviceBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(usedDeviceBytes) / Double(totalDeviceBytes)))
    }

    public var usedPercentInt: Int {
        Int((usedFraction * 100.0).rounded())
    }

    public var totalCleanupCount: Int {
        duplicateCount + similarCount + blurryCount + screenshotCount + largeVideoCount
    }

    public static func empty(isPro: Bool = false) -> WidgetStorageSummary {
        WidgetStorageSummary(
            totalDeviceBytes: 128 * 1024 * 1024 * 1024,
            usedDeviceBytes: 84 * 1024 * 1024 * 1024,
            reclaimableBytes: 0,
            stagedCount: 0,
            stagedBytes: 0,
            lifetimeReclaimedBytes: 0,
            duplicateCount: 0,
            similarCount: 0,
            blurryCount: 0,
            screenshotCount: 0,
            largeVideoCount: 0,
            remainingFreeToday: AppConstants.freeDailyDeleteLimit,
            isPro: isPro,
            isDemo: false,
            lastScanDate: nil,
            updatedAt: Date()
        )
    }

    public static func placeholder() -> WidgetStorageSummary {
        WidgetStorageSummary(
            totalDeviceBytes: 128 * 1024 * 1024 * 1024,
            usedDeviceBytes: 94 * 1024 * 1024 * 1024,
            reclaimableBytes: 2_840 * 1024 * 1024,
            stagedCount: 14,
            stagedBytes: 420 * 1024 * 1024,
            lifetimeReclaimedBytes: 6_450 * 1024 * 1024,
            duplicateCount: 38,
            similarCount: 64,
            blurryCount: 19,
            screenshotCount: 47,
            largeVideoCount: 6,
            remainingFreeToday: AppConstants.freeDailyDeleteLimit,
            isPro: true,
            isDemo: true,
            lastScanDate: Date(),
            updatedAt: Date()
        )
    }
}

public enum WidgetSnapshotStore {
    private static let snapshotKey = "cleanroll.widget.snapshot.v1"

    public static func save(_ snapshot: WidgetStorageSummary) {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = try? JSONEncoder().encode(snapshot) else {
            return
        }
        defaults.set(data, forKey: snapshotKey)
    }

    public static func load() -> WidgetStorageSummary? {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = defaults.data(forKey: snapshotKey),
              let decoded = try? JSONDecoder().decode(WidgetStorageSummary.self, from: data) else {
            return nil
        }
        return decoded
    }
}
