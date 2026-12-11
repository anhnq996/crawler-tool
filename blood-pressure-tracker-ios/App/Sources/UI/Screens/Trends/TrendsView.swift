import Charts
import SwiftData
import SwiftUI

/// Tab 2: Trends — Swift Charts Systolic & Diastolic trend chart across 7D/30D/90D/All,
/// AHA/ACC category distribution, Morning vs Evening comparison, Pulse Pressure & MAP.
struct TrendsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(BPStoreManager.self) private var storeManager

    @Query(sort: \BPProfile.createdAt, order: .forward) private var profiles: [BPProfile]
    @Query(sort: \BPReading.measuredAt, order: .reverse) private var allReadings: [BPReading]

    @State private var selectedRange: BPTimeRange = .thirtyDays
    @State private var selectedChartDate: Date? = nil

    private var activeProfile: BPProfile? {
        ActiveProfileResolver.resolve(profiles: profiles, preferences: preferences)
    }

    private var targetSystolic: Int {
        activeProfile?.targetSystolic ?? 120
    }

    private var targetDiastolic: Int {
        activeProfile?.targetDiastolic ?? 80
    }

    private var selectedDailyPoint: BPDailyPoint? {
        guard let selectedChartDate, !summary.dailyPoints.isEmpty else { return nil }
        return summary.dailyPoints.min {
            abs($0.date.timeIntervalSince(selectedChartDate)) < abs($1.date.timeIntervalSince(selectedChartDate))
        }
    }

    private var profileReadings: [BPReading] {
        guard let activeProfile else { return allReadings }
        return allReadings.filter { $0.profileID == activeProfile.id }
    }

    private var accessibleReadings: [BPReading] {
        BPAnalytics.accessibleReadings(
            from: profileReadings,
            isPro: storeManager.isPro,
            referenceDate: Date(),
            calendar: .current
        )
    }

    private var effectiveRange: BPTimeRange {
        if selectedRange.requiresPro && !storeManager.isPro {
            return .thirtyDays
        }
        return selectedRange
    }

    private var summary: BPPeriodSummary {
        BPAnalytics.summarize(
            readings: accessibleReadings,
            profileID: nil,
            range: effectiveRange,
            referenceDate: Date(),
            calendar: .current
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    rangeSelectorBar
                    trendChartCard
                    if let overall = summary.overall {
                        kpiSummaryGrid(overall)
                        hemodynamicsCard(overall)
                    }
                    morningEveningComparisonCard
                    categoryDistributionCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle(L10n.tr("Trends", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ProfileSwitcherToolbarMenu(profiles: profiles, activeProfile: activeProfile)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        HapticEngine.impact(.light)
                        router.presentLog(mode: .manual)
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }
                    .accessibilityLabel(L10n.tr("Log Reading", locale: locale))
                }
            }
            .onChange(of: selectedRange) { _, _ in
                selectedChartDate = nil
            }
            .onChange(of: preferences.selectedProfileIDString) { _, _ in
                selectedChartDate = nil
            }
        }
    }

    // MARK: - Range Selector

    private var rangeSelectorBar: some View {
        HStack(spacing: 6) {
            ForEach(BPTimeRange.allCases) { range in
                let isLocked = range.requiresPro && !storeManager.isPro
                let isSelected = effectiveRange == range
                Button {
                    HapticEngine.selection()
                    if isLocked {
                        router.showPaywall = true
                    } else if reduceMotion {
                        selectedRange = range
                    } else {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                            selectedRange = range
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(L10n.tr(range.localizedShortTitleKey, locale: locale))
                            .font(.subheadline.weight(.semibold))
                        if isLocked {
                            Image(systemName: "lock.fill")
                                .font(.caption2)
                        }
                    }
                    .foregroundStyle(isSelected ? .white : (isLocked ? ThemeColors.textTertiary : ThemeColors.textPrimary))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(isSelected ? ThemeColors.brandPrimary : Color.clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(ThemeColors.bgSubtle)
        )
    }

    // MARK: - Swift Charts Systolic / Diastolic Trend Chart

    private var trendChartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Chart", locale: locale))
                        .font(PulseTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text("\(L10n.tr(effectiveRange.localizedTitleKey, locale: locale)) · \(L10n.tr("Target BP", locale: locale)): \(BPFormatting.formatReading(systolic: targetSystolic, diastolic: targetDiastolic))")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                Spacer()
                HStack(spacing: 12) {
                    legendItem(color: ThemeColors.brandPrimary, label: L10n.tr("SYS", locale: locale))
                    legendItem(color: ThemeColors.diastolicTeal, label: L10n.tr("DIA", locale: locale))
                }
            }

            if let inspected = selectedDailyPoint {
                chartInspectionStrip(inspected)
            }

            if summary.dailyPoints.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.largeTitle)
                        .foregroundStyle(ThemeColors.textTertiary)
                    Text(L10n.tr("Log at least one reading to view your trend chart.", locale: locale))
                        .font(.subheadline)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, minHeight: 180)
                .padding(.vertical, 12)
            } else {
                let yDomain = chartYDomain(points: summary.dailyPoints)
                Chart {
                    // Profile Target BP reference guidelines
                    RuleMark(y: .value("SYS Target", Double(targetSystolic)))
                        .foregroundStyle(ThemeColors.bpNormal.opacity(0.38))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                    RuleMark(y: .value("DIA Target", Double(targetDiastolic)))
                        .foregroundStyle(ThemeColors.diastolicTeal.opacity(0.38))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                    if let inspected = selectedDailyPoint {
                        RuleMark(x: .value("Selected", inspected.date))
                            .foregroundStyle(ThemeColors.textTertiary.opacity(0.55))
                            .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                    }

                    ForEach(summary.dailyPoints) { point in
                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Systolic", point.avgSystolic),
                            series: .value("Metric", "SYS")
                        )
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))

                        PointMark(
                            x: .value("Date", point.date),
                            y: .value("Systolic", point.avgSystolic)
                        )
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .symbolSize(selectedDailyPoint?.id == point.id ? 64 : 34)

                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Diastolic", point.avgDiastolic),
                            series: .value("Metric", "DIA")
                        )
                        .foregroundStyle(ThemeColors.diastolicTeal)
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))

                        PointMark(
                            x: .value("Date", point.date),
                            y: .value("Diastolic", point.avgDiastolic)
                        )
                        .foregroundStyle(ThemeColors.diastolicTeal)
                        .symbolSize(selectedDailyPoint?.id == point.id ? 64 : 34)
                    }
                }
                .chartYScale(domain: yDomain)
                .chartLegend(.hidden)
                .chartXSelection(value: $selectedChartDate)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine().foregroundStyle(ThemeColors.hairlineBorder)
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                            .font(.caption2)
                            .foregroundStyle(ThemeColors.textTertiary)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) { _ in
                        AxisGridLine().foregroundStyle(ThemeColors.hairlineBorder)
                        AxisValueLabel()
                            .font(.caption2)
                            .foregroundStyle(ThemeColors.textTertiary)
                    }
                }
                .frame(height: 220)
            }
        }
        .pulseCard(padding: 16, cornerRadius: 18)
    }

    private func chartInspectionStrip(_ point: BPDailyPoint) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(BPFormatting.formatShortDate(point.date, locale: locale))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)
                Text(L10n.tr("%lld readings logged", locale: locale, arguments: [Int64(point.readingCount)]))
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            Spacer(minLength: 6)

            HStack(spacing: 10) {
                Text(
                    BPFormatting.formatReadingWithUnit(
                        systolic: Int(point.avgSystolic.rounded()),
                        diastolic: Int(point.avgDiastolic.rounded()),
                        locale: locale
                    )
                )
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(ThemeColors.foreground(for: point.category))

                if let pulse = point.avgPulse {
                    HStack(spacing: 3) {
                        Image(systemName: "heart.fill")
                            .font(.caption2)
                            .foregroundStyle(ThemeColors.pulseRose)
                        Text(BPFormatting.formatPulse(Int(pulse.rounded()), locale: locale))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(ThemeColors.bgSubtle)
        )
    }

    private func legendItem(color: Color, label: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(ThemeColors.textSecondary)
        }
    }

    private func chartYDomain(points: [BPDailyPoint]) -> ClosedRange<Double> {
        let minDia = min(points.map(\.avgDiastolic).min() ?? 60, Double(targetDiastolic))
        let maxSys = max(points.map(\.avgSystolic).max() ?? 140, Double(targetSystolic))
        let lower = max(40, floor((min(minDia, 75) - 10) / 10) * 10)
        let upper = min(260, ceil((max(maxSys, 130) + 12) / 10) * 10)
        return lower...max(lower + 40, upper)
    }

    // MARK: - KPI Summary Grid

    private func kpiSummaryGrid(_ overall: BPAverageMetrics) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr("Overall Average", locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text(overall.formattedAverage)
                        .font(PulseTypography.metricValue)
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                    BPCategoryBadge(category: overall.category, compact: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .pulseCard(padding: 15, cornerRadius: 16)

                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr("Average Pulse", locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text(overall.roundedPulse.map { BPFormatting.formatPulse($0, locale: locale) } ?? "—")
                        .font(PulseTypography.metricValue)
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(L10n.tr("%lld readings logged", locale: locale, arguments: [Int64(overall.count)]))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(ThemeColors.textTertiary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .pulseCard(padding: 15, cornerRadius: 16)
            }

            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.tr("Systolic / Diastolic Range", locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text("\(overall.minSystolic)–\(overall.maxSystolic) / \(overall.minDiastolic)–\(overall.maxDiastolic) \(L10n.tr("mmHg", locale: locale))")
                        .font(.headline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                }
                Spacer()
                Text(L10n.tr("Min–Max (mmHg)", locale: locale))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(ThemeColors.textTertiary)
            }
            .pulseCard(padding: 15, cornerRadius: 16)
        }
    }

    // MARK: - Hemodynamics (Pulse Pressure, MAP & Trend Delta)

    private func hemodynamicsCard(_ overall: BPAverageMetrics) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.tr("Summary", locale: locale))
                .font(PulseTypography.cardTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("Pulse Pressure", locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(2)
                    Text("\(Int(overall.avgPulsePressure.rounded())) \(L10n.tr("mmHg", locale: locale))")
                        .font(.headline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider().frame(height: 36).overlay(ThemeColors.hairlineBorder)

                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("Mean Arterial Pressure", locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(2)
                    Text("\(BPFormatting.formatDecimal(overall.avgMAP, fractionDigits: 1, locale: locale)) \(L10n.tr("mmHg", locale: locale))")
                        .font(.headline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let delta = summary.trendDelta {
                Divider().overlay(ThemeColors.hairlineBorder)

                HStack {
                    Text(L10n.tr("Period Trend", locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    Spacer()
                    let statusColor: Color = delta.isImproving
                        ? ThemeColors.bpNormal
                        : (delta.isRising ? ThemeColors.bpStage1 : ThemeColors.brandPrimary)
                    let statusTitle: String = delta.isImproving
                        ? L10n.tr("Improving", locale: locale)
                        : (delta.isRising ? L10n.tr("Rising", locale: locale) : L10n.tr("Steady", locale: locale))
                    Text("\(statusTitle) · \(BPFormatting.formatDelta(delta.systolicDelta, locale: locale))/\(BPFormatting.formatDelta(delta.diastolicDelta, locale: locale)) \(L10n.tr("vs. prior period", locale: locale))")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(statusColor)
                        .multilineTextAlignment(.trailing)
                }
            }
        }
        .pulseCard(padding: 16, cornerRadius: 18)
    }

    // MARK: - Morning vs Evening Comparison

    private var morningEveningComparisonCard: some View {
        let split = summary.morningEvening
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.tr("Morning vs. Evening", locale: locale))
                    .font(PulseTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                if let surge = split.systolicMorningSurge {
                    Text("\(L10n.tr("Morning Surge", locale: locale)): \(BPFormatting.formatDelta(surge, locale: locale))")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(surge >= 10 ? ThemeColors.bpStage1 : ThemeColors.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule().fill(surge >= 10 ? ThemeColors.bpStage1Bg : ThemeColors.bgSubtle)
                        )
                }
            }

            HStack(spacing: 12) {
                splitTile(
                    title: L10n.tr("Morning Average", locale: locale),
                    symbol: "sunrise.fill",
                    symbolColor: ThemeColors.bpElevated,
                    metrics: split.morning,
                    countFormatKey: "%lld readings · 04:00–11:59",
                    emptyKey: "No morning readings"
                )

                splitTile(
                    title: L10n.tr("Evening Average", locale: locale),
                    symbol: "moon.stars.fill",
                    symbolColor: ThemeColors.brandPrimary,
                    metrics: split.evening,
                    countFormatKey: "%lld readings · 17:00–03:59",
                    emptyKey: "No evening readings"
                )
            }
        }
        .pulseCard(padding: 16, cornerRadius: 18)
    }

    private func splitTile(
        title: String,
        symbol: String,
        symbolColor: Color,
        metrics: BPAverageMetrics?,
        countFormatKey: String,
        emptyKey: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(symbolColor)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            if let metrics {
                Text(metrics.formattedAverage)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(ThemeColors.textPrimary)
                Text(L10n.tr(countFormatKey, locale: locale, arguments: [Int64(metrics.count)]))
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } else {
                Text("—")
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(ThemeColors.textTertiary)
                Text(L10n.tr(emptyKey, locale: locale))
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(ThemeColors.bgSubtle)
        )
    }

    // MARK: - AHA / ACC Category Distribution

    private var categoryDistributionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.tr("AHA / ACC Category Breakdown", locale: locale))
                .font(PulseTypography.cardTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            ForEach(summary.categoryBreakdown) { item in
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(ThemeColors.foreground(for: item.category))
                                .frame(width: 9, height: 9)
                            Text(L10n.tr(item.category.localizedTitleKey, locale: locale))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ThemeColors.textPrimary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        Text(item.category.thresholdRangeText)
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textTertiary)
                        Text("\(item.count) (\(Int(item.percentage.rounded()))%)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textSecondary)
                            .frame(minWidth: 62, alignment: .trailing)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(ThemeColors.bgSubtle)
                            let ratio = min(1.0, max(0.0, item.percentage / 100.0))
                            if ratio > 0 {
                                Capsule()
                                    .fill(ThemeColors.foreground(for: item.category))
                                    .frame(width: max(6, geo.size.width * ratio))
                            }
                        }
                    }
                    .frame(height: 8)
                }
            }

            Text(L10n.tr("AHA / ACC classifications are for informational reference only, not a medical diagnosis.", locale: locale))
                .font(.caption2)
                .foregroundStyle(ThemeColors.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
        }
        .pulseCard(padding: 16, cornerRadius: 18)
    }
}
