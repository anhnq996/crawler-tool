import Foundation

public enum BreastSide: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case left
    case right

    public var id: String { rawValue }

    public var opposite: BreastSide {
        self == .left ? .right : .left
    }

    public func shortBadge(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .left: return L10n.tr("L", locale: locale)
        case .right: return L10n.tr("R", locale: locale)
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .left: return L10n.tr("Left", locale: locale)
        case .right: return L10n.tr("Right", locale: locale)
        }
    }
}

public enum FeedingType: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case nursing
    case bottle
    case solid

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .nursing: return "heart.circle.fill"
        case .bottle: return "drop.fill"
        case .solid: return "fork.knife"
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .nursing: return L10n.tr("Nursing", locale: locale)
        case .bottle: return L10n.tr("Bottle", locale: locale)
        case .solid: return L10n.tr("Solids", locale: locale)
        }
    }
}

public enum BottleContentType: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case breastMilk
    case formula
    case water

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .breastMilk: return L10n.tr("Breast Milk", locale: locale)
        case .formula: return L10n.tr("Formula", locale: locale)
        case .water: return L10n.tr("Water", locale: locale)
        }
    }
}

public enum SleepType: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case nap
    case night

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .nap: return "sun.haze.fill"
        case .night: return "moon.stars.fill"
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .nap: return L10n.tr("Nap", locale: locale)
        case .night: return L10n.tr("Night Sleep", locale: locale)
        }
    }
}

public enum DiaperKind: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case wet
    case dirty
    case mixed

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .wet: return "drop.circle.fill"
        case .dirty: return "leaf.circle.fill"
        case .mixed: return "sparkles.rectangle.stack.fill"
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .wet: return L10n.tr("Wet", locale: locale)
        case .dirty: return L10n.tr("Dirty", locale: locale)
        case .mixed: return L10n.tr("Mixed", locale: locale)
        }
    }
}

public enum BabySex: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case girl
    case boy
    case unspecified

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .girl: return L10n.tr("Girl", locale: locale)
        case .boy: return L10n.tr("Boy", locale: locale)
        case .unspecified: return L10n.tr("Unspecified", locale: locale)
        }
    }
}

public enum VolumeUnit: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case oz
    case ml

    public var id: String { rawValue }

    public func shortLabel(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .oz: return L10n.tr("oz", locale: locale)
        case .ml: return L10n.tr("mL", locale: locale)
        }
    }

    public var quickPresets: [Double] {
        switch self {
        case .oz: return [2.0, 3.0, 4.0, 5.0, 6.0]
        case .ml: return [60, 90, 120, 150, 180]
        }
    }

    public func toMilliliters(_ value: Double) -> Double {
        let clamped = max(0, value)
        switch self {
        case .oz: return clamped * AppConstants.mlPerFluidOunce
        case .ml: return clamped
        }
    }

    public func fromMilliliters(_ ml: Double) -> Double {
        let clamped = max(0, ml)
        switch self {
        case .oz: return clamped / AppConstants.mlPerFluidOunce
        case .ml: return clamped
        }
    }

    public func format(milliliters: Double, locale: Locale = L10n.activeLocale) -> String {
        let value = fromMilliliters(milliliters)
        switch self {
        case .oz:
            return String(format: "%.1f %@", locale: locale, value, shortLabel(locale: locale))
        case .ml:
            return String(format: "%.0f %@", locale: locale, value.rounded(), shortLabel(locale: locale))
        }
    }
}

public enum GrowthUnitSystem: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case imperial
    case metric

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .imperial: return L10n.tr("Imperial (lb / in)", locale: locale)
        case .metric: return L10n.tr("Metric (kg / cm)", locale: locale)
        }
    }

    public func formatWeight(kg: Double, locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .imperial:
            let totalPounds = max(0, kg) / AppConstants.kgPerPound
            let wholePounds = Int(totalPounds)
            var ounces = Int(((totalPounds - Double(wholePounds)) * 16.0).rounded())
            var finalPounds = wholePounds
            if ounces >= 16 {
                finalPounds += 1
                ounces = 0
            }
            return L10n.tr("%lld lb %lld oz", locale: locale, arguments: [finalPounds, ounces])
        case .metric:
            return L10n.tr("%.2f kg", locale: locale, arguments: [max(0, kg)])
        }
    }

    public func formatLength(cm: Double, locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .imperial:
            let inches = max(0, cm) / AppConstants.cmPerInch
            return L10n.tr("%.1f in", locale: locale, arguments: [inches])
        case .metric:
            return L10n.tr("%.1f cm", locale: locale, arguments: [max(0, cm)])
        }
    }
}

public enum TimelineFilterKind: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case all
    case feeding
    case sleep
    case diaper
    case pumping
    case growth

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .all: return L10n.tr("All", locale: locale)
        case .feeding: return L10n.tr("Feeding", locale: locale)
        case .sleep: return L10n.tr("Sleep", locale: locale)
        case .diaper: return L10n.tr("Diaper", locale: locale)
        case .pumping: return L10n.tr("Pumping", locale: locale)
        case .growth: return L10n.tr("Growth", locale: locale)
        }
    }
}

public enum BabyAvatarTheme: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case sage
    case amber
    case indigo
    case rose
    case sky
    case plum

    public var id: String { rawValue }

    public var hex: String {
        switch self {
        case .sage: return "#0D9488"
        case .amber: return "#D97706"
        case .indigo: return "#6366F1"
        case .rose: return "#EC4899"
        case .sky: return "#0284C7"
        case .plum: return "#8B5CF6"
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .sage: return L10n.tr("Sage", locale: locale)
        case .amber: return L10n.tr("Amber", locale: locale)
        case .indigo: return L10n.tr("Indigo", locale: locale)
        case .rose: return L10n.tr("Rose", locale: locale)
        case .sky: return L10n.tr("Sky", locale: locale)
        case .plum: return L10n.tr("Plum", locale: locale)
        }
    }
}

public enum BabyDurationFormatting {
    public static func clockString(seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    public static func compactMinutes(_ totalSeconds: Int, locale: Locale = L10n.activeLocale) -> String {
        let clamped = max(0, totalSeconds)
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        if hours > 0 {
            return L10n.tr("%lldh %lldm", locale: locale, arguments: [hours, minutes])
        }
        let mins = max(1, (clamped + 30) / 60)
        return L10n.tr("%lld min", locale: locale, arguments: [mins])
    }

    public static func compactMinutesFromMinutes(_ minutes: Int, locale: Locale = L10n.activeLocale) -> String {
        let clamped = max(0, minutes)
        let hours = clamped / 60
        let mins = clamped % 60
        if hours > 0 {
            return L10n.tr("%lldh %lldm", locale: locale, arguments: [hours, mins])
        }
        return L10n.tr("%lld min", locale: locale, arguments: [mins])
    }

    public static func relativeElapsed(since date: Date, at now: Date = Date(), locale: Locale = L10n.activeLocale) -> String {
        let diff = max(0, Int(now.timeIntervalSince(date)))
        if diff < 60 {
            return L10n.tr("Just now", locale: locale)
        }
        let mins = diff / 60
        if mins < 60 {
            return L10n.tr("%lldm ago", locale: locale, arguments: [mins])
        }
        let hours = mins / 60
        let remMins = mins % 60
        if hours < 24 {
            return L10n.tr("%lldh %lldm ago", locale: locale, arguments: [hours, remMins])
        }
        let days = hours / 24
        return L10n.tr("%lldd ago", locale: locale, arguments: [days])
    }
}
