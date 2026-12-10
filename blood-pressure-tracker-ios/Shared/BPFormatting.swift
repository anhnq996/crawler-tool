import Foundation

public enum BPFormatting {
    public static func formatReading(systolic: Int, diastolic: Int) -> String {
        "\(systolic)/\(diastolic)"
    }

    public static func formatReadingWithUnit(
        systolic: Int,
        diastolic: Int,
        locale: Locale = L10n.activeLocale
    ) -> String {
        "\(systolic)/\(diastolic) \(L10n.tr("mmHg", locale: locale))"
    }

    public static func formatPulse(_ pulse: Int?, locale: Locale = L10n.activeLocale) -> String {
        guard let pulse else { return "—" }
        return "\(pulse) \(L10n.tr("bpm", locale: locale))"
    }

    public static func formatAverage(systolic: Double, diastolic: Double) -> String {
        "\(Int(systolic.rounded()))/\(Int(diastolic.rounded()))"
    }

    public static func formatDecimal(
        _ value: Double,
        fractionDigits: Int = 1,
        locale: Locale = L10n.activeLocale
    ) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = fractionDigits
        formatter.maximumFractionDigits = fractionDigits
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.\(fractionDigits)f", value)
    }

    public static func formatDelta(_ delta: Double, locale: Locale = L10n.activeLocale) -> String {
        let rounded = Int(delta.rounded())
        if rounded > 0 {
            return "+\(rounded)"
        }
        return "\(rounded)"
    }

    public static func formatDateTime(_ date: Date, locale: Locale = L10n.activeLocale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    public static func formatShortDate(_ date: Date, locale: Locale = L10n.activeLocale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    public static func formatTime(_ date: Date, locale: Locale = L10n.activeLocale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    public static func formatRelativeDate(
        _ date: Date,
        relativeTo now: Date = .now,
        locale: Locale = L10n.activeLocale
    ) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: now)
    }

    /// Strictly parses a positive integer string without silently converting malformed strings to 0.
    public static func parseStrictPositiveInt(_ raw: String) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard trimmed.unicodeScalars.allSatisfy({ CharacterSet.decimalDigits.contains($0) }) else {
            return nil
        }
        guard let value = Int(trimmed), value > 0 else { return nil }
        return value
    }

    public static func clampSystolic(_ value: Int) -> Int {
        min(AppConstants.maxSystolic, max(AppConstants.minSystolic, value))
    }

    public static func clampDiastolic(_ value: Int) -> Int {
        min(AppConstants.maxDiastolic, max(AppConstants.minDiastolic, value))
    }

    public static func clampPulse(_ value: Int) -> Int {
        min(AppConstants.maxPulse, max(AppConstants.minPulse, value))
    }

    public static func isValidBloodPressure(systolic: Int, diastolic: Int) -> Bool {
        (AppConstants.minSystolic...AppConstants.maxSystolic).contains(systolic)
            && (AppConstants.minDiastolic...AppConstants.maxDiastolic).contains(diastolic)
            && systolic > diastolic
    }

    public static func isValidPulse(_ pulse: Int) -> Bool {
        (AppConstants.minPulse...AppConstants.maxPulse).contains(pulse)
    }
}
