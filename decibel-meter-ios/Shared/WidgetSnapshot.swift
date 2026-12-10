import Foundation

public struct WidgetSessionSummary: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let title: String
    public let preset: AcousticEnvironmentPreset
    public let weighting: FrequencyWeighting
    public let averageDB: Double
    public let peakDB: Double
    public let laeqDB: Double
    public let durationSeconds: TimeInterval
    public let startedAt: Date

    public init(
        id: UUID,
        title: String,
        preset: AcousticEnvironmentPreset,
        weighting: FrequencyWeighting,
        averageDB: Double,
        peakDB: Double,
        laeqDB: Double,
        durationSeconds: TimeInterval,
        startedAt: Date
    ) {
        self.id = id
        self.title = title
        self.preset = preset
        self.weighting = weighting
        self.averageDB = averageDB
        self.peakDB = peakDB
        self.laeqDB = laeqDB
        self.durationSeconds = durationSeconds
        self.startedAt = startedAt
    }

    public var exposureZone: NoiseExposureZone {
        NoiseExposureZone.from(decibels: laeqDB > 0 ? laeqDB : averageDB)
    }
}

public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let latestSession: WidgetSessionSummary?
    public let lastMeasuredDB: Double?
    public let currentZone: NoiseExposureZone
    public let activeWeighting: FrequencyWeighting
    public let savedSessionsCount: Int
    public let dailyDosePercent: Double
    public let isPro: Bool
    public let updatedAt: Date

    public init(
        latestSession: WidgetSessionSummary?,
        lastMeasuredDB: Double?,
        currentZone: NoiseExposureZone,
        activeWeighting: FrequencyWeighting,
        savedSessionsCount: Int,
        dailyDosePercent: Double,
        isPro: Bool,
        updatedAt: Date = Date()
    ) {
        self.latestSession = latestSession
        self.lastMeasuredDB = lastMeasuredDB
        self.currentZone = currentZone
        self.activeWeighting = activeWeighting
        self.savedSessionsCount = savedSessionsCount
        self.dailyDosePercent = dailyDosePercent
        self.isPro = isPro
        self.updatedAt = updatedAt
    }

    public static func empty(isPro: Bool = false) -> WidgetSnapshot {
        WidgetSnapshot(
            latestSession: nil,
            lastMeasuredDB: nil,
            currentZone: .quiet,
            activeWeighting: .aWeighted,
            savedSessionsCount: 0,
            dailyDosePercent: 0,
            isPro: isPro,
            updatedAt: Date()
        )
    }

    public static func placeholder(locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let sampleTitle = L10n.tr("Nursery Nap Check", locale: locale)
        let summary = WidgetSessionSummary(
            id: UUID(),
            title: sampleTitle,
            preset: .babyNursery,
            weighting: .aWeighted,
            averageDB: 44.6,
            peakDB: 56.2,
            laeqDB: 46.1,
            durationSeconds: 920,
            startedAt: Date().addingTimeInterval(-1800)
        )
        return WidgetSnapshot(
            latestSession: summary,
            lastMeasuredDB: 44.6,
            currentZone: .quiet,
            activeWeighting: .aWeighted,
            savedSessionsCount: 4,
            dailyDosePercent: 3.5,
            isPro: true,
            updatedAt: Date()
        )
    }
}

public enum WidgetSnapshotStore {
    private static let snapshotKey = "decibellab.widget.snapshot.v1"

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
