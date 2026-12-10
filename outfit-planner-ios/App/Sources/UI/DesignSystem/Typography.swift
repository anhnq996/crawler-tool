import SwiftUI

/// Accessible editorial Dynamic Type and tabular numeric typography tokens for ClosetCraft.
enum ClosetTypography {
    static let editorialHero = Font.system(size: 30, weight: .bold, design: .serif)
    static let editorialTitle = Font.system(size: 22, weight: .semibold, design: .serif)
    static let heroMetric = Font.system(size: 32, weight: .bold, design: .rounded)
    static let compactMetric = Font.system(size: 22, weight: .bold, design: .rounded)
    static let sectionTitle = Font.title3.weight(.semibold)
    static let cardTitle = Font.headline.weight(.semibold)
    static let garmentTitle = Font.subheadline.weight(.semibold)
    static let rowMetric = Font.system(.subheadline, design: .rounded).weight(.semibold)
    static let body = Font.body
    static let caption = Font.caption.weight(.medium)
    static let footnote = Font.footnote
    static let microBadge = Font.caption2.weight(.semibold)
}

extension View {
    /// Tabular numeric alignment for prices, cost-per-wear, and counts.
    func closetNumericDisplay() -> some View {
        self.monospacedDigit()
    }

    /// Hero closet valuation / KPI display resilient against wide currencies (e.g. VND/JPY).
    func closetHeroMetricStyle() -> some View {
        self
            .font(ClosetTypography.heroMetric)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.60)
            .contentTransition(.numericText())
    }

    /// Compact numeric badge/row figure resistant to truncation across EN/VI locales.
    func closetPriceStyle() -> some View {
        self
            .font(ClosetTypography.rowMetric)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .layoutPriority(1)
    }
}
