import Foundation

public struct WidgetRecentJob: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let fileName: String
    public let preset: CompressionPreset
    public let sourceBytes: Int64
    public let outputBytes: Int64
    public let createdAt: Date

    public init(
        id: UUID,
        fileName: String,
        preset: CompressionPreset,
        sourceBytes: Int64,
        outputBytes: Int64,
        createdAt: Date
    ) {
        self.id = id
        self.fileName = fileName
        self.preset = preset
        self.sourceBytes = sourceBytes
        self.outputBytes = outputBytes
        self.createdAt = createdAt
    }

    public var savedBytes: Int64 {
        max(0, sourceBytes - outputBytes)
    }

    public var savingsPercent: Double {
        ByteFormatting.savingsPercentage(sourceBytes: sourceBytes, outputBytes: outputBytes)
    }
}

public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let totalJobsCount: Int
    public let totalSourceBytes: Int64
    public let totalOutputBytes: Int64
    public let totalSavedBytes: Int64
    public let averageSavingsPercent: Double
    public let lastJob: WidgetRecentJob?
    public let isPro: Bool
    public let updatedAt: Date

    public init(
        totalJobsCount: Int,
        totalSourceBytes: Int64,
        totalOutputBytes: Int64,
        totalSavedBytes: Int64,
        averageSavingsPercent: Double,
        lastJob: WidgetRecentJob?,
        isPro: Bool,
        updatedAt: Date = Date()
    ) {
        self.totalJobsCount = totalJobsCount
        self.totalSourceBytes = totalSourceBytes
        self.totalOutputBytes = totalOutputBytes
        self.totalSavedBytes = totalSavedBytes
        self.averageSavingsPercent = averageSavingsPercent
        self.lastJob = lastJob
        self.isPro = isPro
        self.updatedAt = updatedAt
    }

    public static func empty(isPro: Bool = false) -> WidgetSnapshot {
        WidgetSnapshot(
            totalJobsCount: 0,
            totalSourceBytes: 0,
            totalOutputBytes: 0,
            totalSavedBytes: 0,
            averageSavingsPercent: 0,
            lastJob: nil,
            isPro: isPro,
            updatedAt: Date()
        )
    }

    public static func placeholder(locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let sampleTitle = L10n.tr("Vacation_4K_Clip.mov", locale: locale)
        let recent = WidgetRecentJob(
            id: UUID(),
            fileName: sampleTitle,
            preset: .balancedHEVC,
            sourceBytes: 148_500_000,
            outputBytes: 39_200_000,
            createdAt: Date()
        )
        return WidgetSnapshot(
            totalJobsCount: 12,
            totalSourceBytes: 1_240_000_000,
            totalOutputBytes: 348_000_000,
            totalSavedBytes: 892_000_000,
            averageSavingsPercent: 71.9,
            lastJob: recent,
            isPro: true,
            updatedAt: Date()
        )
    }
}

public enum WidgetSnapshotStore {
    private static let snapshotKey = "clipslim.widget.snapshot.v1"

    public static func save(_ snapshot: WidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = try? JSONEncoder().encode(snapshot) else {
            return
        }
        defaults.set(data, forKey: snapshotKey)
    }

    public static func load() -> WidgetSnapshot? {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = defaults.data(forKey: snapshotKey),
              let decoded = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return nil
        }
        return decoded
    }
}
