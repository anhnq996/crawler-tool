import Foundation

public enum WakeWindowState: Equatable, Sendable {
    case sleepingNow(since: Date)
    case upcoming(minutesRemaining: Int, awakeMinutes: Int)
    case sweetSpot(minutesRemaining: Int, awakeMinutes: Int)
    case overdue(minutesOver: Int, awakeMinutes: Int)
    case noSleepLoggedYet
}

public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let babyID: UUID?
    public let babyName: String
    public let babyAgeLabel: String
    public let lastFeedAt: Date?
    public let lastFeedType: FeedingType?
    public let lastBreastSide: BreastSide?
    public let lastBottleML: Double?
    public let isNursingTimerRunning: Bool
    public let activeNursingSide: BreastSide?
    public let nursingTimerStartedAt: Date?
    public let isSleepTimerRunning: Bool
    public let activeSleepType: SleepType?
    public let sleepTimerStartedAt: Date?
    public let lastSleepEndedAt: Date?
    public let wakeWindowMinMinutes: Int
    public let wakeWindowMaxMinutes: Int
    public let todayFeedCount: Int
    public let todaySleepMinutes: Int
    public let todayWetCount: Int
    public let todayDirtyCount: Int
    public let preferredVolumeUnit: VolumeUnit
    public let isPro: Bool
    public let updatedAt: Date

    public init(
        babyID: UUID? = nil,
        babyName: String,
        babyAgeLabel: String = "",
        lastFeedAt: Date? = nil,
        lastFeedType: FeedingType? = nil,
        lastBreastSide: BreastSide? = nil,
        lastBottleML: Double? = nil,
        isNursingTimerRunning: Bool = false,
        activeNursingSide: BreastSide? = nil,
        nursingTimerStartedAt: Date? = nil,
        isSleepTimerRunning: Bool = false,
        activeSleepType: SleepType? = nil,
        sleepTimerStartedAt: Date? = nil,
        lastSleepEndedAt: Date? = nil,
        wakeWindowMinMinutes: Int = 75,
        wakeWindowMaxMinutes: Int = 120,
        todayFeedCount: Int = 0,
        todaySleepMinutes: Int = 0,
        todayWetCount: Int = 0,
        todayDirtyCount: Int = 0,
        preferredVolumeUnit: VolumeUnit = .oz,
        isPro: Bool = false,
        updatedAt: Date = Date()
    ) {
        self.babyID = babyID
        self.babyName = babyName
        self.babyAgeLabel = babyAgeLabel
        self.lastFeedAt = lastFeedAt
        self.lastFeedType = lastFeedType
        self.lastBreastSide = lastBreastSide
        self.lastBottleML = lastBottleML
        self.isNursingTimerRunning = isNursingTimerRunning
        self.activeNursingSide = activeNursingSide
        self.nursingTimerStartedAt = nursingTimerStartedAt
        self.isSleepTimerRunning = isSleepTimerRunning
        self.activeSleepType = activeSleepType
        self.sleepTimerStartedAt = sleepTimerStartedAt
        self.lastSleepEndedAt = lastSleepEndedAt
        self.wakeWindowMinMinutes = wakeWindowMinMinutes
        self.wakeWindowMaxMinutes = wakeWindowMaxMinutes
        self.todayFeedCount = todayFeedCount
        self.todaySleepMinutes = todaySleepMinutes
        self.todayWetCount = todayWetCount
        self.todayDirtyCount = todayDirtyCount
        self.preferredVolumeUnit = preferredVolumeUnit
        self.isPro = isPro
        self.updatedAt = updatedAt
    }

    public var todayDiaperTotal: Int {
        todayWetCount + todayDirtyCount
    }

    public func wakeWindowState(at now: Date = Date()) -> WakeWindowState {
        if isSleepTimerRunning, let sleepStart = sleepTimerStartedAt {
            return .sleepingNow(since: sleepStart)
        }
        guard let wakeStart = lastSleepEndedAt else {
            return .noSleepLoggedYet
        }
        let awakeMinutes = max(0, Int(now.timeIntervalSince(wakeStart) / 60.0))
        if awakeMinutes < wakeWindowMinMinutes {
            return .upcoming(minutesRemaining: wakeWindowMinMinutes - awakeMinutes, awakeMinutes: awakeMinutes)
        }
        if awakeMinutes <= wakeWindowMaxMinutes {
            return .sweetSpot(minutesRemaining: wakeWindowMaxMinutes - awakeMinutes, awakeMinutes: awakeMinutes)
        }
        return .overdue(minutesOver: awakeMinutes - wakeWindowMaxMinutes, awakeMinutes: awakeMinutes)
    }

    public func feedSummaryLabel(at now: Date = Date(), locale: Locale = L10n.activeLocale) -> String {
        guard let lastFeedAt else {
            return L10n.tr("No feed logged yet", locale: locale)
        }
        let ago = BabyDurationFormatting.relativeElapsed(since: lastFeedAt, at: now, locale: locale)
        switch lastFeedType ?? .nursing {
        case .nursing:
            let side = (lastBreastSide ?? .left).localizedTitle(locale: locale)
            return "\(side) · \(ago)"
        case .bottle:
            let amt = preferredVolumeUnit.format(milliliters: lastBottleML ?? 120, locale: locale)
            return "\(amt) · \(ago)"
        case .solid:
            return "\(L10n.tr("Solids", locale: locale)) · \(ago)"
        }
    }

    public static func empty(isPro: Bool = false, locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        WidgetSnapshot(
            babyName: L10n.tr("Baby", locale: locale),
            isPro: isPro
        )
    }

    public static func placeholder(locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let now = Date()
        return WidgetSnapshot(
            babyID: UUID(),
            babyName: "Maya",
            babyAgeLabel: L10n.tr("%lldm %lldd", locale: locale, arguments: [3, 12]),
            lastFeedAt: now.addingTimeInterval(-5400),
            lastFeedType: .nursing,
            lastBreastSide: .left,
            lastBottleML: nil,
            isNursingTimerRunning: false,
            activeNursingSide: nil,
            nursingTimerStartedAt: nil,
            isSleepTimerRunning: false,
            activeSleepType: nil,
            sleepTimerStartedAt: nil,
            lastSleepEndedAt: now.addingTimeInterval(-3900),
            wakeWindowMinMinutes: 75,
            wakeWindowMaxMinutes: 120,
            todayFeedCount: 5,
            todaySleepMinutes: 310,
            todayWetCount: 4,
            todayDirtyCount: 2,
            preferredVolumeUnit: .oz,
            isPro: true,
            updatedAt: now
        )
    }
}

public enum WidgetSnapshotStore {
    private static let snapshotKey = "cribnote.widget.snapshot.v1"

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
