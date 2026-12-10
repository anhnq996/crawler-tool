import Foundation

public enum MeasurementArm: String, CaseIterable, Codable, Identifiable, Sendable {
    case left
    case right
    case wristLeft
    case wristRight

    public var id: String { rawValue }

    public var localizedTitleKey: String {
        switch self {
        case .left: return "Left Arm"
        case .right: return "Right Arm"
        case .wristLeft: return "Left Wrist"
        case .wristRight: return "Right Wrist"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public var sfSymbol: String {
        switch self {
        case .left, .right: return "figure.arms.open"
        case .wristLeft, .wristRight: return "applewatch"
        }
    }
}

public enum MeasurementPosture: String, CaseIterable, Codable, Identifiable, Sendable {
    case seated
    case lyingDown
    case standing

    public var id: String { rawValue }

    public var localizedTitleKey: String {
        switch self {
        case .seated: return "Seated"
        case .lyingDown: return "Lying Down"
        case .standing: return "Standing"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public var sfSymbol: String {
        switch self {
        case .seated: return "figure.seated.side"
        case .lyingDown: return "bed.double.fill"
        case .standing: return "figure.stand"
        }
    }
}

public enum ReadingTag: String, CaseIterable, Codable, Identifiable, Sendable {
    case morning
    case evening
    case afterMedication
    case beforeMedication
    case afterExercise
    case stressed
    case afterCoffee
    case rested
    case feelingUnwell

    public var id: String { rawValue }

    public var localizedTitleKey: String {
        switch self {
        case .morning: return "Morning"
        case .evening: return "Evening"
        case .afterMedication: return "After Medication"
        case .beforeMedication: return "Before Medication"
        case .afterExercise: return "After Exercise"
        case .stressed: return "Stressed"
        case .afterCoffee: return "After Coffee"
        case .rested: return "Rested 5 min"
        case .feelingUnwell: return "Feeling Unwell"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public var sfSymbol: String {
        switch self {
        case .morning: return "sunrise.fill"
        case .evening: return "moon.stars.fill"
        case .afterMedication: return "pills.fill"
        case .beforeMedication: return "pills"
        case .afterExercise: return "figure.walk"
        case .stressed: return "bolt.heart.fill"
        case .afterCoffee: return "cup.and.saucer.fill"
        case .rested: return "lungs.fill"
        case .feelingUnwell: return "waveform.path.ecg"
        }
    }
}

public enum TimeOfDayBucket: String, CaseIterable, Codable, Sendable {
    case morning
    case afternoon
    case evening

    /// Standard clinical split:
    /// - Morning: 04:00–11:59
    /// - Afternoon: 12:00–16:59
    /// - Evening: 17:00–03:59
    public static func bucket(for date: Date, calendar: Calendar = .current) -> TimeOfDayBucket {
        let hour = calendar.component(.hour, from: date)
        if hour >= 4 && hour < 12 {
            return .morning
        } else if hour >= 12 && hour < 17 {
            return .afternoon
        } else {
            return .evening
        }
    }
}

public enum BPTimeRange: String, CaseIterable, Codable, Identifiable, Sendable {
    case sevenDays
    case thirtyDays
    case ninetyDays
    case allTime

    public var id: String { rawValue }

    public var days: Int? {
        switch self {
        case .sevenDays: return 7
        case .thirtyDays: return 30
        case .ninetyDays: return 90
        case .allTime: return nil
        }
    }

    public var requiresPro: Bool {
        switch self {
        case .sevenDays, .thirtyDays: return false
        case .ninetyDays, .allTime: return true
        }
    }

    public var localizedShortTitleKey: String {
        switch self {
        case .sevenDays: return "7D"
        case .thirtyDays: return "30D"
        case .ninetyDays: return "90D"
        case .allTime: return "All"
        }
    }

    public var localizedTitleKey: String {
        switch self {
        case .sevenDays: return "Last 7 Days"
        case .thirtyDays: return "Last 30 Days"
        case .ninetyDays: return "Last 90 Days"
        case .allTime: return "All Time"
        }
    }

    public var localizedShortTitle: String {
        L10n.tr(localizedShortTitleKey)
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }
}

public enum ProfileAvatarColor: String, CaseIterable, Codable, Identifiable, Sendable {
    case blue = "#1D4ED8"
    case teal = "#0F766E"
    case rose = "#BE123C"
    case amber = "#B45309"
    case indigo = "#4338CA"
    case emerald = "#047857"

    public var id: String { rawValue }
    public var hex: String { rawValue }

    public var localizedTitleKey: String {
        switch self {
        case .blue: return "Blue"
        case .teal: return "Teal"
        case .rose: return "Rose"
        case .amber: return "Amber"
        case .indigo: return "Indigo"
        case .emerald: return "Emerald"
        }
    }
}
