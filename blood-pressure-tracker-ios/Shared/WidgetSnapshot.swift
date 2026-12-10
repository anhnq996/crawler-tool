import Foundation

public struct WidgetReadingSummary: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public let systolic: Int
    public let diastolic: Int
    public let pulse: Int?
    public let measuredAt: Date
    public let categoryRaw: String

    public var category: BPCategory {
        BPCategory(rawValue: categoryRaw) ?? BPCategory.classify(systolic: systolic, diastolic: diastolic)
    }

    public var formattedReading: String {
        BPFormatting.formatReading(systolic: systolic, diastolic: diastolic)
    }

    public init(
        id: UUID,
        systolic: Int,
        diastolic: Int,
        pulse: Int?,
        measuredAt: Date,
        categoryRaw: String
    ) {
        self.id = id
        self.systolic = systolic
        self.diastolic = diastolic
        self.pulse = pulse
        self.measuredAt = measuredAt
        self.categoryRaw = categoryRaw
    }
}

public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let updatedAt: Date
    public let isPro: Bool
    public let profileName: String
    public let latestReading: WidgetReadingSummary?
    public let sevenDayAvgSystolic: Int?
    public let sevenDayAvgDiastolic: Int?
    public let sevenDayAvgPulse: Int?
    public let totalReadings7d: Int
    public let totalReadingsAll: Int
    public let recentReadings: [WidgetReadingSummary]

    public var sevenDayCategory: BPCategory? {
        guard let sys = sevenDayAvgSystolic, let dia = sevenDayAvgDiastolic else { return nil }
        return BPCategory.classify(systolic: sys, diastolic: dia)
    }

    public var sevenDayAverageText: String? {
        guard let sys = sevenDayAvgSystolic, let dia = sevenDayAvgDiastolic else { return nil }
        return BPFormatting.formatReading(systolic: sys, diastolic: dia)
    }

    public init(
        updatedAt: Date = Date(),
        isPro: Bool = false,
        profileName: String = "Me",
        latestReading: WidgetReadingSummary? = nil,
        sevenDayAvgSystolic: Int? = nil,
        sevenDayAvgDiastolic: Int? = nil,
        sevenDayAvgPulse: Int? = nil,
        totalReadings7d: Int = 0,
        totalReadingsAll: Int = 0,
        recentReadings: [WidgetReadingSummary] = []
    ) {
        self.updatedAt = updatedAt
        self.isPro = isPro
        self.profileName = profileName
        self.latestReading = latestReading
        self.sevenDayAvgSystolic = sevenDayAvgSystolic
        self.sevenDayAvgDiastolic = sevenDayAvgDiastolic
        self.sevenDayAvgPulse = sevenDayAvgPulse
        self.totalReadings7d = totalReadings7d
        self.totalReadingsAll = totalReadingsAll
        self.recentReadings = recentReadings
    }

    public static func empty(
        profileName: String = L10n.tr("Me"),
        isPro: Bool = false
    ) -> WidgetSnapshot {
        WidgetSnapshot(
            updatedAt: Date(),
            isPro: isPro,
            profileName: profileName,
            latestReading: nil,
            sevenDayAvgSystolic: nil,
            sevenDayAvgDiastolic: nil,
            sevenDayAvgPulse: nil,
            totalReadings7d: 0,
            totalReadingsAll: 0,
            recentReadings: []
        )
    }

    public static func placeholder(locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let now = Date()
        let latest = WidgetReadingSummary(
            id: UUID(),
            systolic: 118,
            diastolic: 76,
            pulse: 68,
            measuredAt: now.addingTimeInterval(-3600 * 2),
            categoryRaw: BPCategory.normal.rawValue
        )
        let second = WidgetReadingSummary(
            id: UUID(),
            systolic: 122,
            diastolic: 78,
            pulse: 70,
            measuredAt: now.addingTimeInterval(-3600 * 14),
            categoryRaw: BPCategory.elevated.rawValue
        )
        let third = WidgetReadingSummary(
            id: UUID(),
            systolic: 119,
            diastolic: 77,
            pulse: 67,
            measuredAt: now.addingTimeInterval(-3600 * 26),
            categoryRaw: BPCategory.normal.rawValue
        )
        return WidgetSnapshot(
            updatedAt: now,
            isPro: true,
            profileName: L10n.tr("Me", locale: locale),
            latestReading: latest,
            sevenDayAvgSystolic: 120,
            sevenDayAvgDiastolic: 77,
            sevenDayAvgPulse: 68,
            totalReadings7d: 8,
            totalReadingsAll: 24,
            recentReadings: [latest, second, third]
        )
    }
}

public enum WidgetSnapshotStore {
    private static let storageKey = "pulselog.widget.snapshot.v1"

    private static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
    }

    public static func save(_ snapshot: WidgetSnapshot) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }

        sharedDefaults.set(data, forKey: storageKey)
        if sharedDefaults !== UserDefaults.standard {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    public static func load() -> WidgetSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let data = sharedDefaults.data(forKey: storageKey),
           let decoded = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return decoded
        }

        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return decoded
        }

        return WidgetSnapshot.empty()
    }
}
