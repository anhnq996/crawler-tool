import Charts
import SwiftData
import SwiftUI

/// Tab 3: Insights — Money Saved celebration card, Swift Charts category donut,
/// Monthly vs Yearly commitment split, and 12-month spend projection.
/// Shows a tasteful blurred preview + Upgrade CTA for Free users, full live charts for Pro.
struct InsightsView: View {
    struct CategorySlice: Identifiable {
        let category: ServiceCategory
        let monthlyAmount: Double
        let decimalAmount: Decimal
        let share: Double
        var id: String { category.rawValue }
    }

    struct MonthProjectionPoint: Identifiable {
        let monthStart: Date
        let label: String
        let amount: Double
        var id: Date { monthStart }
    }

    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(RevenueCatManager.self) private var revenueCat

    @Query(sort: \SubscriptionItem.nextRenewalDate) private var allItems: [SubscriptionItem]

    private var activeItems: [SubscriptionItem] {
        allItems.filter { $0.status == .active }
    }

    private var canceledItems: [SubscriptionItem] {
        allItems.filter { $0.status == .canceled }
    }

    private var converter: CurrencyConverter { CurrencyConverter.shared }

    private var totalMonthlyBase: Decimal {
        activeItems.reduce(Decimal(0)) { partial, item in
            partial + converter.convert(
                item.monthlyNormalizedAmount,
                from: item.currencyCode,
                to: preferences.baseCurrencyCode,
                overrides: preferences.manualFXOverrides
            )
        }
    }

    private var totalSavedAnnualBase: Decimal {
        canceledItems.reduce(Decimal(0)) { partial, item in
            partial + converter.convert(
                item.savedAnnualAmount,
                from: item.currencyCode,
                to: preferences.baseCurrencyCode,
                overrides: preferences.manualFXOverrides
            )
        }
    }

    private var categorySlices: [CategorySlice] {
        var buckets: [ServiceCategory: Decimal] = [:]
        for item in activeItems {
            let converted = converter.convert(
                item.monthlyNormalizedAmount,
                from: item.currencyCode,
                to: preferences.baseCurrencyCode,
                overrides: preferences.manualFXOverrides
            )
            buckets[item.category, default: Decimal(0)] += converted
        }

        let totalDouble = NSDecimalNumber(decimal: totalMonthlyBase).doubleValue
        guard totalDouble > 0 else { return [] }

        return buckets
            .map { cat, dec in
                let val = NSDecimalNumber(decimal: dec).doubleValue
                return CategorySlice(
                    category: cat,
                    monthlyAmount: val,
                    decimalAmount: dec,
                    share: val / totalDouble
                )
            }
            .sorted { $0.monthlyAmount > $1.monthlyAmount }
    }

    private var monthlyBilledTotal: Decimal {
        activeItems
            .filter { $0.billingCycle == .monthly || $0.billingCycle == .weekly }
            .reduce(Decimal(0)) { partial, item in
                partial + converter.convert(
                    item.yearlyNormalizedAmount,
                    from: item.currencyCode,
                    to: preferences.baseCurrencyCode,
                    overrides: preferences.manualFXOverrides
                )
            }
    }

    private var annualCommittedTotal: Decimal {
        activeItems
            .filter { $0.billingCycle == .yearly || $0.billingCycle == .semiAnnual || $0.billingCycle == .quarterly }
            .reduce(Decimal(0)) { partial, item in
                partial + converter.convert(
                    item.yearlyNormalizedAmount,
                    from: item.currencyCode,
                    to: preferences.baseCurrencyCode,
                    overrides: preferences.manualFXOverrides
                )
            }
    }

    private var twelveMonthProjection: [MonthProjectionPoint] {
        var cal = Calendar.current
        cal.locale = locale
        let baseMonth = cal.date(from: cal.dateComponents([.year, .month], from: Date())) ?? Date()

        return (0..<12).compactMap { offset in
            guard let monthStart = cal.date(byAdding: .month, value: offset, to: baseMonth),
                  let monthInterval = cal.dateInterval(of: .month, for: monthStart) else {
                return nil
            }

            var monthSum = Decimal(0)
            for item in activeItems {
                var cursor = item.nextRenewalDate
                var guardCount = 0
                while cursor < monthInterval.start && guardCount < 60 {
                    cursor = item.billingCycle.nextDate(from: cursor, calendar: cal)
                    guardCount += 1
                }
                var safety = 0
                while cursor >= monthInterval.start && cursor < monthInterval.end && safety < 6 {
                    monthSum += converter.convert(
                        item.amount,
                        from: item.currencyCode,
                        to: preferences.baseCurrencyCode,
                        overrides: preferences.manualFXOverrides
                    )
                    cursor = item.billingCycle.nextDate(from: cursor, calendar: cal)
                    safety += 1
                }
            }

            return MonthProjectionPoint(
                monthStart: monthStart,
                label: monthStart.formatted(.dateTime.month(.abbreviated).locale(locale)),
                amount: NSDecimalNumber(decimal: monthSum).doubleValue
            )
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Always visible: Money Saved So Far celebration card
                    moneySavedCard

                    if activeItems.isEmpty {
                        emptyInsightsCard
                    } else if revenueCat.isPro {
                        categoryDonutCard
                        cycleSplitCard
                        twelveMonthProjectionCard
                    } else {
                        proLockedInsightsPreview
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, revenueCat.isPro ? 32 : 76)
                .adaptiveReadableWidth()
            }
            .scrollIndicators(.hidden)
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle("Insights")
        }
    }

    // MARK: - Money Saved Celebration Card

    private var moneySavedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(ThemeColors.urgencySafe.opacity(0.16))
                        .frame(width: 46, height: 46)
                    Image(systemName: "leaf.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(ThemeColors.urgencySafe)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Projected Yearly Savings")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text(CurrencyFormatting.format(totalSavedAnnualBase, currencyCode: preferences.baseCurrencyCode, locale: locale))
                        .font(SubWardTypography.heroAmountCompact)
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.urgencySafe)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                }

                Spacer(minLength: 4)
            }

            if canceledItems.isEmpty {
                Text("Cancel a forgotten trial or unused plan via Cancel Guide to track your yearly savings here.")
                    .font(.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Annualized savings from \(canceledItems.count) canceled plans & trials.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ThemeColors.textSecondary)
            }
        }
        .subWardCard(
            padding: 18,
            cornerRadius: 20,
            fill: ThemeColors.urgencySafeBg,
            border: ThemeColors.urgencySafe.opacity(0.24),
            showsShadow: false
        )
    }

    // MARK: - Category Donut Card (Swift Charts)

    private var categoryDonutCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Spend by Category")
                    .font(SubWardTypography.sectionTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Text(preferences.baseCurrencyCode)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textTertiary)
            }

            ZStack {
                Chart(categorySlices) { slice in
                    SectorMark(
                        angle: .value("Monthly", slice.monthlyAmount),
                        innerRadius: .ratio(0.62),
                        angularInset: 2
                    )
                    .cornerRadius(6)
                    .foregroundStyle(slice.category.accentColor)
                }
                .frame(height: 210)

                VStack(spacing: 2) {
                    Text("Monthly")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text(CurrencyFormatting.format(totalMonthlyBase, currencyCode: preferences.baseCurrencyCode, locale: locale))
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                        .frame(maxWidth: 112)
                }
            }

            VStack(spacing: 10) {
                ForEach(categorySlices) { slice in
                    HStack(spacing: 10) {
                        Circle()
                            .fill(slice.category.accentColor)
                            .frame(width: 10, height: 10)

                        Text(slice.category.localizedDisplayName)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(ThemeColors.textPrimary)
                            .lineLimit(1)

                        Spacer(minLength: 8)

                        Text("\(Int((slice.share * 100).rounded()))%")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textTertiary)

                        Text(CurrencyFormatting.format(slice.decimalAmount, currencyCode: preferences.baseCurrencyCode, locale: locale))
                            .subWardRowPriceStyle()
                            .foregroundStyle(ThemeColors.textPrimary)
                    }
                }
            }
        }
        .subWardCard(padding: 18, cornerRadius: 20)
    }

    // MARK: - Monthly vs Yearly Commitment Split

    private var cycleSplitCard: some View {
        let monthlyD = NSDecimalNumber(decimal: monthlyBilledTotal).doubleValue
        let annualD = NSDecimalNumber(decimal: annualCommittedTotal).doubleValue
        let total = max(1, monthlyD + annualD)
        let monthlyRatio = monthlyD / total

        return VStack(alignment: .leading, spacing: 14) {
            Text("Billing Commitment Split")
                .font(SubWardTypography.sectionTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            GeometryReader { geo in
                HStack(spacing: 4) {
                    if monthlyD > 0 {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(ThemeColors.brandPrimary)
                            .frame(width: max(12, geo.size.width * monthlyRatio))
                    }
                    if annualD > 0 {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(ThemeColors.urgencySafe)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .frame(height: 14)

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Circle().fill(ThemeColors.brandPrimary).frame(width: 8, height: 8)
                        Text("Flexible (Monthly/Weekly)")
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Text("\(CurrencyFormatting.format(monthlyBilledTotal, currencyCode: preferences.baseCurrencyCode, locale: locale))/yr")
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 3) {
                    HStack(spacing: 5) {
                        Circle().fill(ThemeColors.urgencySafe).frame(width: 8, height: 8)
                        Text("Multi-Month / Yearly")
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Text("\(CurrencyFormatting.format(annualCommittedTotal, currencyCode: preferences.baseCurrencyCode, locale: locale))/yr")
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                }
            }
        }
        .subWardCard(padding: 18, cornerRadius: 20)
    }

    // MARK: - 12-Month Spend Projection Chart

    private var twelveMonthProjectionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("12-Month Spend Projection")
                    .font(SubWardTypography.sectionTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Text("Spot upcoming annual renewal spikes early")
                    .font(.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            Chart(twelveMonthProjection) { point in
                BarMark(
                    x: .value("Month", point.label),
                    y: .value("Amount", point.amount)
                )
                .foregroundStyle(ThemeColors.brandPrimary.gradient)
                .cornerRadius(5)
            }
            .chartYAxis {
                AxisMarks(position: .leading)
            }
            .frame(height: 190)

            if converter.hasConversion(items: activeItems, baseCurrency: preferences.baseCurrencyCode) {
                Text(
                    L10n.tr(
                        "Multi-currency totals converted to %@ · rates as of %@",
                        locale: locale,
                        arguments: [preferences.baseCurrencyCode, FXDateFormatting.formattedRatesAsOfDate(locale: locale)]
                    )
                )
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textTertiary)
            }
        }
        .subWardCard(padding: 18, cornerRadius: 20)
    }

    // MARK: - Free User Tasteful Blurred Preview

    private var proLockedInsightsPreview: some View {
        ZStack {
            VStack(spacing: 16) {
                categoryDonutCard
                twelveMonthProjectionCard
            }
            .blur(radius: 8)
            .allowsHitTesting(false)

            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(ThemeColors.proGoldBg)
                        .frame(width: 58, height: 58)
                    Image(systemName: "chart.pie.fill")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(ThemeColors.proGold)
                }

                Text("Unlock Full Spend Insights")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)
                    .multilineTextAlignment(.center)

                Text("See category breakdowns, monthly vs. yearly splits, and 12-month renewal spike forecasts. Pay once, keep forever.")
                    .font(.subheadline)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    HapticEngine.impact(.light)
                    router.showPaywall = true
                } label: {
                    Label("Unlock SubWard Pro", systemImage: "sparkles")
                }
                .buttonStyle(SubWardPrimaryButtonStyle())
            }
            .padding(22)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(ThemeColors.bgElevated.opacity(0.96))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.12), radius: 18, y: 8)
            )
            .padding(.horizontal, 12)
        }
    }

    private var emptyInsightsCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.bar.xaxis")
                .font(.largeTitle)
                .foregroundStyle(ThemeColors.textTertiary)
            Text("Add subscriptions to see charts")
                .font(.headline)
                .foregroundStyle(ThemeColors.textPrimary)
            Text("Once you track active plans, SubWard visualizes your categories and 12-month forecast here.")
                .font(.caption)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .subWardCard(padding: 28, cornerRadius: 20)
    }
}
