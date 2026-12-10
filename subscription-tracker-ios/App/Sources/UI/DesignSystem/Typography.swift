import SwiftUI

/// Accessible Dynamic Type and monospaced numeric typography system for Kanso.
enum KansoTypography {
    static let heroAmount = Font.system(size: 38, weight: .bold, design: .rounded)
    static let heroAmountCompact = Font.system(size: 30, weight: .bold, design: .rounded)
    static let sectionTitle = Font.title3.weight(.semibold)
    static let cardTitle = Font.headline.weight(.semibold)
    static let rowAmount = Font.system(.body, design: .rounded).weight(.semibold)
    static let rowAmountLarge = Font.system(.title3, design: .rounded).weight(.bold)
    static let body = Font.body
    static let caption = Font.subheadline.weight(.medium)
    static let footnote = Font.footnote
    static let microBadge = Font.caption2.weight(.semibold)
}

extension View {
    /// Tabular numeric alignment for currency figures, countdowns, and metrics.
    func kansoNumericDisplay() -> some View {
        self.monospacedDigit()
    }

    /// Hero currency amount styling with long-number resilience (e.g. VND/JPY/KRW).
    func kansoHeroAmountStyle() -> some View {
        self
            .font(KansoTypography.heroAmount)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.60)
            .contentTransition(.numericText())
    }

    /// Price label styling in list rows that resists truncation under +35% locale expansion.
    func kansoRowPriceStyle() -> some View {
        self
            .font(KansoTypography.rowAmount)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .layoutPriority(1)
    }
}
