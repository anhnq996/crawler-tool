import Foundation

public enum PayPeriodFrequency: String, Codable, CaseIterable, Identifiable, Sendable {
    case weekly
    case biWeekly
    case semiMonthly
    case monthly

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .weekly: return L10n.tr("Weekly", locale: locale)
        case .biWeekly: return L10n.tr("Bi-Weekly", locale: locale)
        case .semiMonthly: return L10n.tr("Semi-Monthly", locale: locale)
        case .monthly: return L10n.tr("Monthly", locale: locale)
        }
    }

    public var supportsCustomStartWeekday: Bool {
        self == .weekly || self == .biWeekly
    }
}

/// Weekday matching `Calendar.Component.weekday` (1 = Sunday .. 7 = Saturday).
public enum PeriodStartWeekday: Int, Codable, CaseIterable, Identifiable, Sendable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7

    public var id: Int { rawValue }

    public static let mondayFirstOrdered: [PeriodStartWeekday] = [
        .monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday
    ]

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .sunday: return L10n.tr("Sunday", locale: locale)
        case .monday: return L10n.tr("Monday", locale: locale)
        case .tuesday: return L10n.tr("Tuesday", locale: locale)
        case .wednesday: return L10n.tr("Wednesday", locale: locale)
        case .thursday: return L10n.tr("Thursday", locale: locale)
        case .friday: return L10n.tr("Friday", locale: locale)
        case .saturday: return L10n.tr("Saturday", locale: locale)
        }
    }

    public func shortLabel(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .sunday: return L10n.tr("Sun", locale: locale)
        case .monday: return L10n.tr("Mon", locale: locale)
        case .tuesday: return L10n.tr("Tue", locale: locale)
        case .wednesday: return L10n.tr("Wed", locale: locale)
        case .thursday: return L10n.tr("Thu", locale: locale)
        case .friday: return L10n.tr("Fri", locale: locale)
        case .saturday: return L10n.tr("Sat", locale: locale)
        }
    }
}

public enum OvertimeRuleMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case dailyAndWeekly
    case weeklyOnly
    case dailyOnly
    case none

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .dailyAndWeekly: return L10n.tr("Daily + Weekly OT", locale: locale)
        case .weeklyOnly: return L10n.tr("Weekly OT Only", locale: locale)
        case .dailyOnly: return L10n.tr("Daily OT Only", locale: locale)
        case .none: return L10n.tr("Flat Rate (No OT)", locale: locale)
        }
    }

    public func localizedSubtitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .dailyAndWeekly:
            return L10n.tr("Applies daily 1.5x/2.0x tiers and weekly >40h overtime without double-counting.", locale: locale)
        case .weeklyOnly:
            return L10n.tr("Counts 1.5x overtime after the weekly hour threshold.", locale: locale)
        case .dailyOnly:
            return L10n.tr("Counts daily 1.5x and 2.0x double-time tiers per calendar day.", locale: locale)
        case .none:
            return L10n.tr("All worked hours pay the standard base hourly rate.", locale: locale)
        }
    }
}

public enum TaxFilingPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case standardW2
    case contractor1099
    case zeroTax
    case custom

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .standardW2: return L10n.tr("Standard W-2", locale: locale)
        case .contractor1099: return L10n.tr("1099 Contractor", locale: locale)
        case .zeroTax: return L10n.tr("Gross Only (0%)", locale: locale)
        case .custom: return L10n.tr("Custom Rates", locale: locale)
        }
    }

    public var defaultRates: (federal: Double, state: Double, payroll: Double) {
        switch self {
        case .standardW2: return (10.0, 4.0, 7.65)
        case .contractor1099: return (12.0, 4.0, 15.3)
        case .zeroTax: return (0.0, 0.0, 0.0)
        case .custom: return (10.0, 4.0, 7.65)
        }
    }
}

public enum JobColorPalette: String, Codable, CaseIterable, Identifiable, Sendable {
    case ledgerTeal = "#0F766E"
    case oceanBlue = "#0369A1"
    case amberGold = "#D97706"
    case indigoSlate = "#4338CA"
    case emeraldLeaf = "#059669"
    case crimsonCoral = "#DC2626"

    public var id: String { rawValue }

    public func localizedName(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .ledgerTeal: return L10n.tr("Ledger Teal", locale: locale)
        case .oceanBlue: return L10n.tr("Ocean Blue", locale: locale)
        case .amberGold: return L10n.tr("Amber Gold", locale: locale)
        case .indigoSlate: return L10n.tr("Indigo", locale: locale)
        case .emeraldLeaf: return L10n.tr("Emerald", locale: locale)
        case .crimsonCoral: return L10n.tr("Crimson", locale: locale)
        }
    }
}

public enum ShiftClockState: String, Codable, Sendable {
    case idle
    case clockedIn
    case onBreak

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .idle: return L10n.tr("Off the Clock", locale: locale)
        case .clockedIn: return L10n.tr("Clocked In", locale: locale)
        case .onBreak: return L10n.tr("On Break", locale: locale)
        }
    }
}

public enum PayrollFormatting {
    public static func currency(
        _ amount: Double,
        currencyCode: String,
        locale: Locale = L10n.activeLocale
    ) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode.isEmpty ? "USD" : currencyCode
        formatter.locale = locale
        if currencyCode.uppercased() == "VND" {
            formatter.maximumFractionDigits = 0
        } else {
            formatter.minimumFractionDigits = 2
            formatter.maximumFractionDigits = 2
        }
        return formatter.string(from: NSNumber(value: amount.isFinite ? amount : 0)) ?? String(format: "%.2f", amount)
    }

    public static func durationHM(seconds: TimeInterval) -> String {
        let totalSeconds = max(0, Int(seconds.rounded()))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        return String(format: "%dh %02dm", hours, minutes)
    }

    public static func timerHMS(seconds: TimeInterval) -> String {
        let totalSeconds = max(0, Int(seconds.rounded()))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let secs = totalSeconds % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, secs)
    }

    public static func decimalHours(_ hours: Double, locale: Locale = L10n.activeLocale) -> String {
        String(format: "%.2fh", locale: locale, max(0, hours.isFinite ? hours : 0))
    }

    public static func formattedDate(
        _ date: Date,
        dateStyle: DateFormatter.Style = .medium,
        timeStyle: DateFormatter.Style = .none,
        locale: Locale = L10n.activeLocale
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = dateStyle
        formatter.timeStyle = timeStyle
        return formatter.string(from: date)
    }
}
