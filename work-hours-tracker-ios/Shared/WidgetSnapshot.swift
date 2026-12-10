import Foundation

public struct WidgetActiveShiftInfo: Codable, Hashable, Sendable {
    public let shiftID: UUID
    public let jobTitle: String
    public let jobColorHex: String
    public let clockInAt: Date
    public let isOnBreak: Bool
    public let activeBreakIsPaid: Bool
    public let breakStartedAt: Date?
    public let completedUnpaidBreakSeconds: TimeInterval
    public let hourlyRate: Double
    public let currencyCode: String

    public init(
        shiftID: UUID,
        jobTitle: String,
        jobColorHex: String,
        clockInAt: Date,
        isOnBreak: Bool,
        activeBreakIsPaid: Bool = false,
        breakStartedAt: Date?,
        completedUnpaidBreakSeconds: TimeInterval,
        hourlyRate: Double,
        currencyCode: String
    ) {
        self.shiftID = shiftID
        self.jobTitle = jobTitle
        self.jobColorHex = jobColorHex
        self.clockInAt = clockInAt
        self.isOnBreak = isOnBreak
        self.activeBreakIsPaid = activeBreakIsPaid
        self.breakStartedAt = breakStartedAt
        self.completedUnpaidBreakSeconds = max(0, completedUnpaidBreakSeconds.isFinite ? completedUnpaidBreakSeconds : 0)
        self.hourlyRate = max(0, hourlyRate.isFinite ? hourlyRate : 0)
        self.currencyCode = currencyCode
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.shiftID = try container.decode(UUID.self, forKey: .shiftID)
        self.jobTitle = try container.decode(String.self, forKey: .jobTitle)
        self.jobColorHex = try container.decode(String.self, forKey: .jobColorHex)
        self.clockInAt = try container.decode(Date.self, forKey: .clockInAt)
        self.isOnBreak = try container.decode(Bool.self, forKey: .isOnBreak)
        self.activeBreakIsPaid = try container.decodeIfPresent(Bool.self, forKey: .activeBreakIsPaid) ?? false
        self.breakStartedAt = try container.decodeIfPresent(Date.self, forKey: .breakStartedAt)
        let rawBreak = try container.decode(TimeInterval.self, forKey: .completedUnpaidBreakSeconds)
        self.completedUnpaidBreakSeconds = max(0, rawBreak.isFinite ? rawBreak : 0)
        let rawRate = try container.decode(Double.self, forKey: .hourlyRate)
        self.hourlyRate = max(0, rawRate.isFinite ? rawRate : 0)
        self.currencyCode = try container.decode(String.self, forKey: .currencyCode)
    }

    public func workedSeconds(at referenceDate: Date = Date()) -> TimeInterval {
        let effectiveEnd = (isOnBreak && !activeBreakIsPaid) ? (breakStartedAt ?? referenceDate) : referenceDate
        let span = max(0, effectiveEnd.timeIntervalSince(clockInAt))
        return max(0, span - completedUnpaidBreakSeconds)
    }

    public var effectiveTimerAnchorDate: Date {
        clockInAt.addingTimeInterval(completedUnpaidBreakSeconds)
    }
}

public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let activeShift: WidgetActiveShiftInfo?
    public let periodLabel: String
    public let periodStart: Date
    public let periodEnd: Date
    public let periodWorkedHours: Double
    public let periodOvertimeHours: Double
    public let periodGrossPay: Double
    public let periodNetPay: Double
    public let currencyCode: String
    public let shiftsCountInPeriod: Int
    public let activeJobName: String?
    public let isPro: Bool
    public let updatedAt: Date

    public init(
        activeShift: WidgetActiveShiftInfo?,
        periodLabel: String,
        periodStart: Date,
        periodEnd: Date,
        periodWorkedHours: Double,
        periodOvertimeHours: Double,
        periodGrossPay: Double,
        periodNetPay: Double,
        currencyCode: String,
        shiftsCountInPeriod: Int,
        activeJobName: String?,
        isPro: Bool,
        updatedAt: Date = Date()
    ) {
        self.activeShift = activeShift
        self.periodLabel = periodLabel
        self.periodStart = periodStart
        self.periodEnd = periodEnd
        self.periodWorkedHours = max(0, periodWorkedHours)
        self.periodOvertimeHours = max(0, periodOvertimeHours)
        self.periodGrossPay = max(0, periodGrossPay)
        self.periodNetPay = max(0, periodNetPay)
        self.currencyCode = currencyCode
        self.shiftsCountInPeriod = max(0, shiftsCountInPeriod)
        self.activeJobName = activeJobName
        self.isPro = isPro
        self.updatedAt = updatedAt
    }

    public static func empty(isPro: Bool = false, locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let now = Date()
        return WidgetSnapshot(
            activeShift: nil,
            periodLabel: L10n.tr("Current Pay Period", locale: locale),
            periodStart: now,
            periodEnd: now,
            periodWorkedHours: 0,
            periodOvertimeHours: 0,
            periodGrossPay: 0,
            periodNetPay: 0,
            currencyCode: "USD",
            shiftsCountInPeriod: 0,
            activeJobName: nil,
            isPro: isPro,
            updatedAt: now
        )
    }

    public static func placeholder(locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let now = Date()
        let active = WidgetActiveShiftInfo(
            shiftID: UUID(),
            jobTitle: L10n.tr("Hospital Ward RN", locale: locale),
            jobColorHex: JobColorPalette.ledgerTeal.rawValue,
            clockInAt: now.addingTimeInterval(-3 * 3600 - 15 * 60),
            isOnBreak: false,
            breakStartedAt: nil,
            completedUnpaidBreakSeconds: 1800,
            hourlyRate: 42.0,
            currencyCode: "USD"
        )
        return WidgetSnapshot(
            activeShift: active,
            periodLabel: L10n.tr("Current Pay Period", locale: locale),
            periodStart: now.addingTimeInterval(-7 * 86400),
            periodEnd: now.addingTimeInterval(7 * 86400),
            periodWorkedHours: 44.5,
            periodOvertimeHours: 4.5,
            periodGrossPay: 1963.50,
            periodNetPay: 1538.40,
            currencyCode: "USD",
            shiftsCountInPeriod: 5,
            activeJobName: active.jobTitle,
            isPro: true,
            updatedAt: now
        )
    }
}

public enum WidgetSnapshotStore {
    private static let snapshotKey = "shiftledger.widget.snapshot.v1"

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
