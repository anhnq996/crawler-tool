import Foundation

public enum BLEDeviceCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case audio
    case watchFitness
    case stylus
    case tracker
    case computerPhone
    case generic

    public var id: String { rawValue }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .audio: return L10n.tr("Audio & Earbuds", locale: locale)
        case .watchFitness: return L10n.tr("Watch & Fitness", locale: locale)
        case .stylus: return L10n.tr("Stylus & Pencil", locale: locale)
        case .tracker: return L10n.tr("Tracker & Tag", locale: locale)
        case .computerPhone: return L10n.tr("Phone & Computer", locale: locale)
        case .generic: return L10n.tr("Other BLE", locale: locale)
        }
    }

    public var shortLabel: String {
        shortLabel(locale: L10n.activeLocale)
    }

    public func shortLabel(locale: Locale) -> String {
        switch self {
        case .audio: return L10n.tr("Audio", locale: locale)
        case .watchFitness: return L10n.tr("Watches", locale: locale)
        case .stylus: return L10n.tr("Stylus", locale: locale)
        case .tracker: return L10n.tr("Trackers", locale: locale)
        case .computerPhone: return L10n.tr("Tech", locale: locale)
        case .generic: return L10n.tr("Other", locale: locale)
        }
    }

    public var sfSymbol: String {
        switch self {
        case .audio: return "headphones"
        case .watchFitness: return "applewatch"
        case .stylus: return "applepencil"
        case .tracker: return "tag.fill"
        case .computerPhone: return "laptopcomputer.and.iphone"
        case .generic: return "dot.radiowaves.left.and.right"
        }
    }

    public var accentColorHex: String {
        switch self {
        case .audio: return "#06B6D4"
        case .watchFitness: return "#10B981"
        case .stylus: return "#8B5CF6"
        case .tracker: return "#F59E0B"
        case .computerPhone: return "#3B82F6"
        case .generic: return "#64748B"
        }
    }

    public var defaultTxPower: Int {
        switch self {
        case .audio: return -59
        case .watchFitness: return -59
        case .stylus: return -62
        case .tracker: return -62
        case .computerPhone: return -55
        case .generic: return -59
        }
    }
}

public enum ProximityZone: String, Codable, CaseIterable, Identifiable, Sendable {
    case cold
    case warm
    case hot
    case found

    public var id: String { rawValue }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .cold: return L10n.tr("Cold", locale: locale)
        case .warm: return L10n.tr("Warm", locale: locale)
        case .hot: return L10n.tr("Hot", locale: locale)
        case .found: return L10n.tr("Found", locale: locale)
        }
    }

    public var sfSymbol: String {
        switch self {
        case .cold: return "snowflake"
        case .warm: return "flame"
        case .hot: return "flame.fill"
        case .found: return "checkmark.seal.fill"
        }
    }

    public var accentColorHex: String {
        switch self {
        case .cold: return "#38BDF8"
        case .warm: return "#F59E0B"
        case .hot: return "#F97316"
        case .found: return "#10B981"
        }
    }

    public static func from(score: Double) -> ProximityZone {
        if score >= 90.0 {
            return .found
        }
        if score >= 65.0 {
            return .hot
        }
        if score >= 30.0 {
            return .warm
        }
        return .cold
    }
}
