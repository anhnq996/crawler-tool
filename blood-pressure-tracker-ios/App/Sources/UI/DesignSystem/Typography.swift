import SwiftUI

/// Accessible, senior-legible Dynamic Type and tabular numeric typography for PulseLog.
enum PulseTypography {
    static let heroReading = Font.system(.largeTitle, design: .rounded).weight(.bold)
    static let inputVital = Font.system(.title, design: .rounded).weight(.bold)
    static let metricValue = Font.system(.title2, design: .rounded).weight(.bold)
    static let sectionTitle = Font.title3.weight(.semibold)
    static let cardTitle = Font.headline.weight(.semibold)
    static let rowReading = Font.system(.title3, design: .rounded).weight(.bold)
    static let body = Font.body
    static let caption = Font.subheadline.weight(.medium)
    static let footnote = Font.footnote
    static let microBadge = Font.caption2.weight(.semibold)
}

extension View {
    /// Tabular numeric alignment for blood pressure readings, pulse, and averages.
    func pulseNumericDisplay() -> some View {
        self.monospacedDigit()
    }

    /// Hero blood pressure reading display that scales gracefully on small devices and large text sizes.
    func pulseHeroReadingStyle() -> some View {
        self
            .font(PulseTypography.heroReading)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            .contentTransition(.numericText())
    }

    /// Oversized vital field typography scaled with Dynamic Type.
    func pulseInputVitalStyle() -> some View {
        self
            .font(PulseTypography.inputVital)
            .monospacedDigit()
    }

    /// Row blood pressure value styling resilient under Dynamic Type & Vietnamese strings.
    func pulseRowReadingStyle() -> some View {
        self
            .font(PulseTypography.rowReading)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.78)
            .layoutPriority(1)
    }
}
