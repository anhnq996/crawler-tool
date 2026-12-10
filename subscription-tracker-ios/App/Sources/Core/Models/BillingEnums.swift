import Foundation

public enum BillingCycle: String, CaseIterable, Codable, Identifiable, Sendable {
    case weekly
    case monthly
    case quarterly
    case semiAnnual
    case yearly

    public var id: String { rawValue }

    public var localizedTitleKey: String {
        switch self {
        case .weekly: return "Weekly"
        case .monthly: return "Monthly"
        case .quarterly: return "Quarterly"
        case .semiAnnual: return "Every 6 Months"
        case .yearly: return "Yearly"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public var shortSuffixKey: String {
        switch self {
        case .weekly: return "/wk"
        case .monthly: return "/mo"
        case .quarterly: return "/qtr"
        case .semiAnnual: return "/6mo"
        case .yearly: return "/yr"
        }
    }

    public var shortSuffix: String {
        L10n.tr(shortSuffixKey)
    }

    public var yearlyMultiplier: Decimal {
        switch self {
        case .weekly: return Decimal(52)
        case .monthly: return Decimal(12)
        case .quarterly: return Decimal(4)
        case .semiAnnual: return Decimal(2)
        case .yearly: return Decimal(1)
        }
    }

    public var monthlyMultiplier: Decimal {
        switch self {
        case .weekly: return Decimal(52) / Decimal(12)
        case .monthly: return Decimal(1)
        case .quarterly: return Decimal(1) / Decimal(3)
        case .semiAnnual: return Decimal(1) / Decimal(6)
        case .yearly: return Decimal(1) / Decimal(12)
        }
    }

    public func nextDate(from date: Date, calendar: Calendar = .current) -> Date {
        switch self {
        case .weekly:
            return calendar.date(byAdding: .day, value: 7, to: date) ?? date.addingTimeInterval(7 * 86_400)
        case .monthly:
            return calendar.date(byAdding: .month, value: 1, to: date) ?? date.addingTimeInterval(30 * 86_400)
        case .quarterly:
            return calendar.date(byAdding: .month, value: 3, to: date) ?? date.addingTimeInterval(90 * 86_400)
        case .semiAnnual:
            return calendar.date(byAdding: .month, value: 6, to: date) ?? date.addingTimeInterval(182 * 86_400)
        case .yearly:
            return calendar.date(byAdding: .year, value: 1, to: date) ?? date.addingTimeInterval(365 * 86_400)
        }
    }
}

public enum SubscriptionStatus: String, CaseIterable, Codable, Identifiable, Sendable {
    case trial
    case active
    case paused
    case canceled

    public var id: String { rawValue }

    public var localizedTitleKey: String {
        switch self {
        case .trial: return "Free Trial"
        case .active: return "Active"
        case .paused: return "Paused"
        case .canceled: return "Canceled"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public var countsTowardFreeLimit: Bool {
        self == .trial || self == .active
    }
}

public enum BillingPlatform: String, CaseIterable, Codable, Identifiable, Sendable {
    case appleAppStore
    case googlePlay
    case directWeb
    case carrier
    case other

    public var id: String { rawValue }

    public var requires24HourEarlyCancel: Bool {
        switch self {
        case .appleAppStore, .googlePlay:
            return true
        case .directWeb, .carrier, .other:
            return false
        }
    }

    public var localizedTitleKey: String {
        switch self {
        case .appleAppStore: return "Apple App Store"
        case .googlePlay: return "Google Play"
        case .directWeb: return "Direct Website"
        case .carrier: return "Carrier / Bundle"
        case .other: return "Other"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public var sfSymbol: String {
        switch self {
        case .appleAppStore: return "apple.logo"
        case .googlePlay: return "play.rectangle.fill"
        case .directWeb: return "globe"
        case .carrier: return "antenna.radiowaves.left.and.right"
        case .other: return "creditcard"
        }
    }
}

public enum ServiceCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case streaming
    case music
    case aiProductivity
    case cloudStorage
    case gaming
    case newsReading
    case healthFitness
    case education
    case utilitiesTelecom
    case other

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .streaming: return "play.tv.fill"
        case .music: return "music.note"
        case .aiProductivity: return "sparkles"
        case .cloudStorage: return "icloud.fill"
        case .gaming: return "gamecontroller.fill"
        case .newsReading: return "newspaper.fill"
        case .healthFitness: return "heart.fill"
        case .education: return "graduationcap.fill"
        case .utilitiesTelecom: return "wrench.and.screwdriver.fill"
        case .other: return "square.grid.2x2.fill"
        }
    }

    public var accentHex: String {
        switch self {
        case .streaming: return "#E50914"
        case .music: return "#1DB954"
        case .aiProductivity: return "#4F46E5"
        case .cloudStorage: return "#0284C7"
        case .gaming: return "#7C3AED"
        case .newsReading: return "#334155"
        case .healthFitness: return "#E11D48"
        case .education: return "#16A34A"
        case .utilitiesTelecom: return "#D97706"
        case .other: return "#64748B"
        }
    }

    public var localizedTitleKey: String {
        switch self {
        case .streaming: return "Streaming"
        case .music: return "Music & Audio"
        case .aiProductivity: return "AI & Productivity"
        case .cloudStorage: return "Cloud & Storage"
        case .gaming: return "Gaming"
        case .newsReading: return "News & Reading"
        case .healthFitness: return "Health & Fitness"
        case .education: return "Education"
        case .utilitiesTelecom: return "Utilities & Telecom"
        case .other: return "Other"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }
}

public enum UrgencyLevel: String, Codable, Sendable {
    case critical
    case warning
    case upcoming
    case safe
}
