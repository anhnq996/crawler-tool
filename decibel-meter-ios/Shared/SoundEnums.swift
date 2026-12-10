import Foundation

public enum FrequencyWeighting: String, Codable, CaseIterable, Identifiable, Sendable {
    case aWeighted
    case cWeighted
    case zWeighted

    public var id: String { rawValue }

    public var shortUnit: String {
        switch self {
        case .aWeighted: return "dBA"
        case .cWeighted: return "dBC"
        case .zWeighted: return "dBZ"
        }
    }

    public var badgeCode: String {
        switch self {
        case .aWeighted: return "A"
        case .cWeighted: return "C"
        case .zWeighted: return "Z"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .aWeighted: return "ear"
        case .cWeighted: return "speaker.wave.3.fill"
        case .zWeighted: return "waveform.path"
        }
    }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .aWeighted:
            return L10n.tr("A-Weighted (Human Ear)", locale: locale)
        case .cWeighted:
            return L10n.tr("C-Weighted (Peak & Bass)", locale: locale)
        case .zWeighted:
            return L10n.tr("Z-Weighted (Flat Response)", locale: locale)
        }
    }

    public var localizedDescription: String {
        localizedDescription(locale: L10n.activeLocale)
    }

    public func localizedDescription(locale: Locale) -> String {
        switch self {
        case .aWeighted:
            return L10n.tr("Standard curve matching human hearing sensitivity for OSHA, NIOSH & WHO checks.", locale: locale)
        case .cWeighted:
            return L10n.tr("Captures low-frequency rumble, HVAC, subwoofers, and loud impulse peaks.", locale: locale)
        case .zWeighted:
            return L10n.tr("Unweighted flat frequency response across the full audible spectrum.", locale: locale)
        }
    }
}

public enum MeterResponseSpeed: String, Codable, CaseIterable, Identifiable, Sendable {
    case fast
    case slow

    public var id: String { rawValue }

    /// IEC 61672 time constant in seconds.
    public var timeConstantSeconds: Double {
        switch self {
        case .fast: return 0.125
        case .slow: return 1.0
        }
    }

    public var sfSymbol: String {
        switch self {
        case .fast: return "bolt.fill"
        case .slow: return "metronome.fill"
        }
    }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .fast:
            return L10n.tr("Fast (125 ms)", locale: locale)
        case .slow:
            return L10n.tr("Slow (1.0 s)", locale: locale)
        }
    }

    public var shortTitle: String {
        shortTitle(locale: L10n.activeLocale)
    }

    public func shortTitle(locale: Locale) -> String {
        switch self {
        case .fast: return L10n.tr("Fast", locale: locale)
        case .slow: return L10n.tr("Slow", locale: locale)
        }
    }
}

public enum NoiseExposureZone: String, Codable, CaseIterable, Identifiable, Sendable {
    case quiet
    case moderate
    case loud
    case hazardous
    case extreme

    public var id: String { rawValue }

    public static func from(decibels: Double) -> NoiseExposureZone {
        switch decibels {
        case ..<50.0:
            return .quiet
        case 50.0..<70.0:
            return .moderate
        case 70.0..<85.0:
            return .loud
        case 85.0..<100.0:
            return .hazardous
        default:
            return .extreme
        }
    }

    public var accentColorHex: String {
        switch self {
        case .quiet: return "#10B981"
        case .moderate: return "#0EA5E9"
        case .loud: return "#F59E0B"
        case .hazardous: return "#F97316"
        case .extreme: return "#EF4444"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .quiet: return "leaf.fill"
        case .moderate: return "waveform"
        case .loud: return "car.fill"
        case .hazardous: return "exclamationmark.triangle.fill"
        case .extreme: return "ear.trianglebadge.exclamationmark"
        }
    }

    public var thresholdRangeText: String {
        switch self {
        case .quiet: return "< 50 dB"
        case .moderate: return "50–69 dB"
        case .loud: return "70–84 dB"
        case .hazardous: return "85–99 dB"
        case .extreme: return ">= 100 dB"
        }
    }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .quiet:
            return L10n.tr("Quiet", locale: locale)
        case .moderate:
            return L10n.tr("Moderate", locale: locale)
        case .loud:
            return L10n.tr("Loud", locale: locale)
        case .hazardous:
            return L10n.tr("Hazardous", locale: locale)
        case .extreme:
            return L10n.tr("Extreme", locale: locale)
        }
    }

    public var localizedGuidance: String {
        localizedGuidance(locale: L10n.activeLocale)
    }

    public func localizedGuidance(locale: Locale) -> String {
        switch self {
        case .quiet:
            return L10n.tr("Safe for sleep, nursery white noise, and deep focus.", locale: locale)
        case .moderate:
            return L10n.tr("Typical conversation or quiet office; safe for all-day exposure.", locale: locale)
        case .loud:
            return L10n.tr("City traffic or loud appliances; prolonged exposure causes fatigue.", locale: locale)
        case .hazardous:
            return L10n.tr("Exceeds 85 dBA NIOSH limit; hearing protection recommended.", locale: locale)
        case .extreme:
            return L10n.tr("Immediate hearing risk; limit exposure and wear ear protection.", locale: locale)
        }
    }

    public var recommendedExposureText: String {
        recommendedExposureText(locale: L10n.activeLocale)
    }

    public func recommendedExposureText(locale: Locale) -> String {
        switch self {
        case .quiet, .moderate:
            return L10n.tr("Unlimited safe duration", locale: locale)
        case .loud:
            return L10n.tr("Up to 8 hrs/day (WHO)", locale: locale)
        case .hazardous:
            return L10n.tr("Under 8 hrs (NIOSH 85 dBA)", locale: locale)
        case .extreme:
            return L10n.tr("Under 15 min without protection", locale: locale)
        }
    }
}

public enum AcousticEnvironmentPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case babyNursery
    case sleepRoom
    case studyFocus
    case neighborDispute
    case studioWorkshop
    case custom

    public var id: String { rawValue }

    public var defaultThresholdDB: Double {
        switch self {
        case .babyNursery: return 50.0
        case .sleepRoom: return 45.0
        case .studyFocus: return 60.0
        case .neighborDispute: return 65.0
        case .studioWorkshop: return 85.0
        case .custom: return 75.0
        }
    }

    public var sfSymbol: String {
        switch self {
        case .babyNursery: return "moon.zzz.fill"
        case .sleepRoom: return "bed.double.fill"
        case .studyFocus: return "book.fill"
        case .neighborDispute: return "house.fill"
        case .studioWorkshop: return "wrench.and.screwdriver.fill"
        case .custom: return "slider.horizontal.3"
        }
    }

    public var accentColorHex: String {
        switch self {
        case .babyNursery: return "#6366F1"
        case .sleepRoom: return "#0EA5E9"
        case .studyFocus: return "#10B981"
        case .neighborDispute: return "#F59E0B"
        case .studioWorkshop: return "#EF4444"
        case .custom: return "#8B5CF6"
        }
    }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .babyNursery:
            return L10n.tr("Baby Nursery", locale: locale)
        case .sleepRoom:
            return L10n.tr("Sleep Room", locale: locale)
        case .studyFocus:
            return L10n.tr("Study & Focus", locale: locale)
        case .neighborDispute:
            return L10n.tr("Neighbor Evidence", locale: locale)
        case .studioWorkshop:
            return L10n.tr("Studio & Workshop", locale: locale)
        case .custom:
            return L10n.tr("Custom Monitor", locale: locale)
        }
    }

    public var localizedSubtitle: String {
        localizedSubtitle(locale: L10n.activeLocale)
    }

    public func localizedSubtitle(locale: Locale) -> String {
        switch self {
        case .babyNursery:
            return L10n.tr("AAP infant safe limit <= 50 dBA", locale: locale)
        case .sleepRoom:
            return L10n.tr("Quiet bedroom threshold 45 dBA", locale: locale)
        case .studyFocus:
            return L10n.tr("Library & office focus alert 60 dBA", locale: locale)
        case .neighborDispute:
            return L10n.tr("Logs spikes > 65 dB for reports", locale: locale)
        case .studioWorkshop:
            return L10n.tr("NIOSH 85 dBA hearing protection limit", locale: locale)
        case .custom:
            return L10n.tr("User-defined dB threshold", locale: locale)
        }
    }
}

public enum DosimeterStandard: String, Codable, CaseIterable, Identifiable, Sendable {
    case niosh
    case osha

    public var id: String { rawValue }

    public var criterionDB: Double {
        switch self {
        case .niosh: return AppConstants.nioshCriterionDB
        case .osha: return AppConstants.oshaCriterionDB
        }
    }

    public var exchangeRateDB: Double {
        switch self {
        case .niosh: return AppConstants.nioshExchangeRateDB
        case .osha: return AppConstants.oshaExchangeRateDB
        }
    }

    public var referenceHours: Double { 8.0 }

    public var shortCode: String {
        switch self {
        case .niosh: return "NIOSH"
        case .osha: return "OSHA"
        }
    }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .niosh:
            return L10n.tr("NIOSH (85 dBA / 3 dB)", locale: locale)
        case .osha:
            return L10n.tr("OSHA (90 dBA / 5 dB)", locale: locale)
        }
    }
}

public enum DemoSignalScenario: String, Codable, CaseIterable, Identifiable, Sendable {
    case quietNursery
    case officeConversation
    case cityTraffic
    case concertPeak
    case dynamicSweep

    public var id: String { rawValue }

    public var targetNominalDB: Double {
        switch self {
        case .quietNursery: return 42.0
        case .officeConversation: return 61.0
        case .cityTraffic: return 77.0
        case .concertPeak: return 96.0
        case .dynamicSweep: return 70.0
        }
    }

    public var sfSymbol: String {
        switch self {
        case .quietNursery: return "moon.stars.fill"
        case .officeConversation: return "person.2.wave.2.fill"
        case .cityTraffic: return "bus.fill"
        case .concertPeak: return "hifispeaker.2.fill"
        case .dynamicSweep: return "waveform.path.ecg"
        }
    }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .quietNursery:
            return L10n.tr("Quiet Nursery (~42 dB)", locale: locale)
        case .officeConversation:
            return L10n.tr("Office Speech (~61 dB)", locale: locale)
        case .cityTraffic:
            return L10n.tr("City Traffic (~77 dB)", locale: locale)
        case .concertPeak:
            return L10n.tr("Concert Peak (~96 dB)", locale: locale)
        case .dynamicSweep:
            return L10n.tr("Dynamic Sweep (38–98 dB)", locale: locale)
        }
    }
}
