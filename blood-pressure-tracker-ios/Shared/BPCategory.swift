import Foundation

/// AHA / ACC blood pressure classification categories.
/// Informational reference only — not a medical diagnosis.
public enum BPCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case normal
    case elevated
    case stage1
    case stage2
    case crisis

    public var id: String { rawValue }

    /// Classifies a blood pressure reading using AHA/ACC adult guidelines:
    /// - Hypertensive Crisis: Systolic > 180 OR Diastolic > 120
    /// - Stage 2 Hypertension: Systolic >= 140 OR Diastolic >= 90
    /// - Stage 1 Hypertension: Systolic 130–139 OR Diastolic 80–89
    /// - Elevated: Systolic 120–129 AND Diastolic < 80
    /// - Normal: Systolic < 120 AND Diastolic < 80
    public static func classify(systolic: Int, diastolic: Int) -> BPCategory {
        if systolic > 180 || diastolic > 120 {
            return .crisis
        }
        if systolic >= 140 || diastolic >= 90 {
            return .stage2
        }
        if systolic >= 130 || diastolic >= 80 {
            return .stage1
        }
        if systolic >= 120 && diastolic < 80 {
            return .elevated
        }
        return .normal
    }

    /// Secondary informational helper for readings below typical hypotension thresholds (<90 / <60).
    public static func isLowBloodPressure(systolic: Int, diastolic: Int) -> Bool {
        systolic < 90 || diastolic < 60
    }

    public var severityRank: Int {
        switch self {
        case .normal: return 0
        case .elevated: return 1
        case .stage1: return 2
        case .stage2: return 3
        case .crisis: return 4
        }
    }

    public var isCrisis: Bool {
        self == .crisis
    }

    public var localizedTitleKey: String {
        switch self {
        case .normal: return "Normal"
        case .elevated: return "Elevated"
        case .stage1: return "Stage 1 Hypertension"
        case .stage2: return "Stage 2 Hypertension"
        case .crisis: return "Hypertensive Crisis"
        }
    }

    public var localizedShortTitleKey: String {
        switch self {
        case .normal: return "Normal"
        case .elevated: return "Elevated"
        case .stage1: return "Stage 1"
        case .stage2: return "Stage 2"
        case .crisis: return "Crisis"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public var localizedShortTitle: String {
        L10n.tr(localizedShortTitleKey)
    }

    public var localizedGuidanceKey: String {
        switch self {
        case .normal:
            return "Within the AHA normal range. Keep tracking consistently."
        case .elevated:
            return "Slightly above normal. Continue regular logs and healthy habits."
        case .stage1:
            return "In the Stage 1 range. Share your multi-day trend with your doctor."
        case .stage2:
            return "In the Stage 2 range. Consider scheduling a review with your healthcare provider."
        case .crisis:
            return "Very high reading. Rest quietly for 5 minutes and re-check. If it stays above 180/120 or you have symptoms, seek urgent medical care."
        }
    }

    public var localizedGuidance: String {
        L10n.tr(localizedGuidanceKey)
    }

    public var thresholdRangeText: String {
        switch self {
        case .normal: return "<120 / <80"
        case .elevated: return "120–129 / <80"
        case .stage1: return "130–139 / 80–89"
        case .stage2: return "≥140 / ≥90"
        case .crisis: return ">180 / >120"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .normal: return "checkmark.circle.fill"
        case .elevated: return "arrow.up.right.circle.fill"
        case .stage1: return "exclamationmark.circle.fill"
        case .stage2: return "exclamationmark.triangle.fill"
        case .crisis: return "cross.circle.fill"
        }
    }

    public var accentColorHex: String {
        switch self {
        case .normal: return "#15803D"
        case .elevated: return "#A16207"
        case .stage1: return "#C2410C"
        case .stage2: return "#DC2626"
        case .crisis: return "#991B1B"
        }
    }

    public var softBackgroundHex: String {
        switch self {
        case .normal: return "#DCFCE7"
        case .elevated: return "#FEF9C3"
        case .stage1: return "#FFEDD5"
        case .stage2: return "#FEE2E2"
        case .crisis: return "#FECACA"
        }
    }
}
