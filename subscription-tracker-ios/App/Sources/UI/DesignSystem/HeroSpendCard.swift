import SwiftUI

/// Primary Radar dashboard hero card showing Monthly/Yearly normalized spend,
/// active & trial counts, multi-currency FX footnote, and cumulative savings pill.
struct HeroSpendCard: View {
    enum SpendPeriod: String, CaseIterable, Identifiable {
        case monthly
        case yearly
        var id: String { rawValue }
    }

    let monthlyTotal: Decimal
    let yearlyTotal: Decimal
    let baseCurrencyCode: String
    let activeCount: Int
    let trialCount: Int
    let totalSavedAnnual: Decimal
    let hasCurrencyConversion: Bool

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selectedPeriod: SpendPeriod

    private var displayedAmount: String {
        let amount = selectedPeriod == .monthly ? monthlyTotal : yearlyTotal
        let formatted = CurrencyFormatting.format(amount, currencyCode: baseCurrencyCode, locale: locale)
        return hasCurrencyConversion ? "≈ \(formatted)" : formatted
    }

    private var savedFormatted: String {
        CurrencyFormatting.format(totalSavedAnnual, currencyCode: baseCurrencyCode, locale: locale)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Top Row: Label + Monthly/Yearly Segmented Pill
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(selectedPeriod == .monthly ? "Monthly spend" : "Yearly projection")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 8)

                periodToggle
            }

            // Hero Numeric Figure
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(displayedAmount)
                    .subWardHeroAmountStyle()
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(selectedPeriod == .monthly ? "/ mo" : "/ yr")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)
                    .lineLimit(1)
            }

            // Metadata Chips Row (adapts gracefully to long localized strings)
            ViewThatFits(in: .horizontal) {
                metricsRow
                VStack(alignment: .leading, spacing: 8) {
                    metricsLeadingPills
                    if totalSavedAnnual > 0 {
                        savedBadge
                    }
                }
            }

            // Multi-currency FX disclosure footnote
            if hasCurrencyConversion {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.caption2)
                    Text(
                        L10n.tr(
                            "Converted to %@ · rates as of %@",
                            locale: locale,
                            arguments: [baseCurrencyCode, FXDateFormatting.formattedRatesAsOfDate(locale: locale)]
                        )
                    )
                        .font(.caption2)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                }
                .foregroundStyle(ThemeColors.textTertiary)
                .padding(.top, 2)
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(ThemeColors.bgElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    ThemeColors.brandPrimary.opacity(0.065),
                                    Color.clear
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                )
                .shadow(color: Color(hex: "#0F172A", alpha: 0.05), radius: 14, y: 6)
        )
    }

    private var periodToggle: some View {
        HStack(spacing: 2) {
            ForEach(SpendPeriod.allCases) { period in
                Button {
                    guard selectedPeriod != period else { return }
                    HapticEngine.selection()
                    if reduceMotion {
                        selectedPeriod = period
                    } else {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                            selectedPeriod = period
                        }
                    }
                } label: {
                    Text(period == .monthly ? "Monthly" : "Yearly")
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .foregroundStyle(
                            selectedPeriod == period ? .white : ThemeColors.textSecondary
                        )
                        .background(
                            Capsule(style: .continuous)
                                .fill(selectedPeriod == period ? ThemeColors.brandPrimary : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            Capsule(style: .continuous)
                .fill(ThemeColors.bgSubtle)
        )
    }

    private var metricsRow: some View {
        HStack(spacing: 8) {
            metricsLeadingPills
            Spacer(minLength: 4)
            if totalSavedAnnual > 0 {
                savedBadge
            }
        }
    }

    private var metricsLeadingPills: some View {
        HStack(spacing: 8) {
            pill(
                icon: "checkmark.circle.fill",
                iconColor: ThemeColors.brandPrimary,
                text: L10n.tr("%lld active", locale: locale, arguments: [Int64(activeCount)])
            )

            if trialCount > 0 {
                pill(
                    icon: "clock.badge.exclamationmark.fill",
                    iconColor: ThemeColors.urgencyWarning,
                    text: L10n.tr("%lld trials", locale: locale, arguments: [Int64(trialCount)])
                )
            }
        }
    }

    private func pill(icon: String, iconColor: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundStyle(iconColor)
            Text(text)
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(ThemeColors.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(ThemeColors.bgSubtle)
        )
        .fixedSize(horizontal: true, vertical: false)
    }

    private var savedBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: "leaf.fill")
                .font(.caption2)
            Text("Saved \(savedFormatted)/yr")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(ThemeColors.urgencySafe)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(ThemeColors.urgencySafeBg)
        )
        .fixedSize(horizontal: true, vertical: false)
    }
}
