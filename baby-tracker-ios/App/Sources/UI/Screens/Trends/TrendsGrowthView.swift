import Charts
import SwiftData
import SwiftUI

private struct DailySleepChartPoint: Identifiable {
    var id: String { "\(day.timeIntervalSince1970)-\(typeLabel)" }
    let day: Date
    let typeLabel: String
    let hours: Double
}

private struct DailyFeedingChartPoint: Identifiable {
    var id: Date { day }
    let day: Date
    let feedCount: Int
}

private struct BabyGrowthPlotPoint: Identifiable {
    let id: UUID
    let ageMonths: Double
    let value: Double
    let percentile: Double
    let date: Date
}

public struct TrendsGrowthView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    @Query(sort: \BabyProfile.createdAt, order: .forward) private var babies: [BabyProfile]

    private enum ActiveSheet: Identifiable {
        case growth
        case share(ShareableFileItem)

        var id: String {
            switch self {
            case .growth: return "growth"
            case .share(let item): return "share-\(item.id.uuidString)"
            }
        }
    }

    @State private var reportDays: Int = 7
    @State private var selectedGrowthMetric: WHOGrowthMetric = .weightKg
    @State private var activeSheet: ActiveSheet? = nil
    @State private var pendingShareFileURL: URL? = nil
    @State private var alertMessage: String? = nil

    public init() {}

    private var activeBaby: BabyProfile? {
        BabySelectorHelper.resolveActiveBaby(babies: babies, preferredID: preferences.activeBabyID)
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    if let baby = activeBaby {
                        VStack(spacing: 16) {
                            periodPickerSection
                            sleepChartCard(baby: baby)
                            feedingChartCard(baby: baby)
                            whoGrowthCard(baby: baby)
                            pediatricianReportCard(baby: baby)
                        }
                        .padding(16)
                    } else {
                        ContentUnavailableView(
                            L10n.tr("No Baby Profile Yet", locale: locale),
                            systemImage: "chart.xyaxis.line",
                            description: Text(L10n.tr("Add your baby to view sleep trends and WHO growth percentile charts.", locale: locale))
                        )
                        .padding(.top, 60)
                    }
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L10n.tr("Growth & Trends", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if activeBaby != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            activeSheet = .growth
                        } label: {
                            Label(L10n.tr("Log Growth", locale: locale), systemImage: "plus")
                        }
                    }
                }
            }
            .sheet(item: $activeSheet, onDismiss: cleanupTempShareFile) { sheet in
                switch sheet {
                case .growth:
                    if let baby = activeBaby {
                        GrowthMeasurementSheet(baby: baby)
                    }
                case .share(let item):
                    ShareSheet(items: [item.url])
                }
            }
            .alert(L10n.tr("CribNote", locale: locale), isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }

    private var periodPickerSection: some View {
        Picker(L10n.tr("Window", locale: locale), selection: $reportDays) {
            Text(L10n.tr("7 Days", locale: locale)).tag(7)
            Text(L10n.tr("14 Days", locale: locale)).tag(14)
        }
        .pickerStyle(.segmented)
    }

    private func sleepChartCard(baby: BabyProfile) -> some View {
        let points = buildDailySleepPoints(for: baby, days: reportDays)
        let totalHours = points.reduce(0.0) { $0 + $1.hours }
        let avgHours = totalHours / Double(max(1, reportDays))

        return CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(L10n.tr("Daily Sleep", locale: locale), systemImage: "moon.stars.fill")
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.sleepIndigo)
                    Spacer()
                    Text(L10n.tr("Avg %.1fh / day", locale: locale, arguments: [avgHours]))
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.textSecondary)
                }

                Chart(points) { item in
                    BarMark(
                        x: .value("Day", item.day, unit: .day),
                        y: .value("Hours", item.hours)
                    )
                    .foregroundStyle(by: .value("Type", item.typeLabel))
                    .cornerRadius(4)
                }
                .chartForegroundStyleScale([
                    SleepType.nap.localizedTitle(locale: locale): ThemeColors.brandAccent,
                    SleepType.night.localizedTitle(locale: locale): ThemeColors.sleepIndigo
                ])
                .chartYAxisLabel(L10n.tr("Hours", locale: locale))
                .frame(height: 170)
            }
        }
    }

    private func feedingChartCard(baby: BabyProfile) -> some View {
        let points = buildDailyFeedingPoints(for: baby, days: reportDays)
        let totalFeeds = points.reduce(0) { $0 + $1.feedCount }
        let avgFeeds = Double(totalFeeds) / Double(max(1, reportDays))

        return CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(L10n.tr("Feeds per Day", locale: locale), systemImage: "heart.circle.fill")
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.feedingAmber)
                    Spacer()
                    Text(L10n.tr("Avg %.1f / day", locale: locale, arguments: [avgFeeds]))
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.textSecondary)
                }

                Chart(points) { item in
                    BarMark(
                        x: .value("Day", item.day, unit: .day),
                        y: .value("Feeds", item.feedCount)
                    )
                    .foregroundStyle(ThemeColors.feedingAmber)
                    .cornerRadius(4)
                }
                .frame(height: 150)
            }
        }
    }

    private func whoGrowthCard(baby: BabyProfile) -> some View {
        let plotPoints = buildGrowthPlotPoints(for: baby, metric: selectedGrowthMetric)
        let maxDataMonth = max(baby.ageInMonthsWHO(at: Date()), plotPoints.map(\.ageMonths).max() ?? 3.0)
        let maxCurveMonth = min(24.0, max(6.0, ceil(maxDataMonth + 1.0)))
        let bands = WHOGrowthCalculator.percentileCurve(
            metric: selectedGrowthMetric,
            sex: baby.sex,
            maxMonths: maxCurveMonth
        )

        return CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label(L10n.tr("WHO Growth Percentiles", locale: locale), systemImage: "chart.line.uptrend.xyaxis")
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.growthEmerald)
                    Spacer()
                    Button {
                        activeSheet = .growth
                    } label: {
                        Label(L10n.tr("Add", locale: locale), systemImage: "plus.circle.fill")
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }
                }

                Picker(L10n.tr("Metric", locale: locale), selection: $selectedGrowthMetric) {
                    ForEach(WHOGrowthMetric.allCases) { metric in
                        Text(metric.localizedTitle(locale: locale)).tag(metric)
                    }
                }
                .pickerStyle(.segmented)

                if let latest = plotPoints.last {
                    HStack {
                        Text(formatMetricValue(latest.value, metric: selectedGrowthMetric))
                            .font(AppTypography.metricValue)
                            .foregroundStyle(ThemeColors.textPrimary)
                        Spacer()
                        Text(L10n.tr("WHO Percentile: P%lld", locale: locale, arguments: [Int(latest.percentile.rounded())]))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.growthEmerald)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(ThemeColors.growthEmerald.opacity(0.14), in: Capsule())
                    }
                }

                Chart {
                    ForEach(bands) { band in
                        LineMark(
                            x: .value("Month", band.month),
                            y: .value("Value", displayMetricValue(band.p97, metric: selectedGrowthMetric)),
                            series: .value("Curve", "P97")
                        )
                        .foregroundStyle(ThemeColors.textSecondary.opacity(0.32))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))

                        LineMark(
                            x: .value("Month", band.month),
                            y: .value("Value", displayMetricValue(band.p50, metric: selectedGrowthMetric)),
                            series: .value("Curve", "P50")
                        )
                        .foregroundStyle(ThemeColors.brandPrimary.opacity(0.55))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 3]))

                        LineMark(
                            x: .value("Month", band.month),
                            y: .value("Value", displayMetricValue(band.p3, metric: selectedGrowthMetric)),
                            series: .value("Curve", "P3")
                        )
                        .foregroundStyle(ThemeColors.textSecondary.opacity(0.32))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }

                    ForEach(plotPoints) { pt in
                        LineMark(
                            x: .value("Month", pt.ageMonths),
                            y: .value("Value", displayMetricValue(pt.value, metric: selectedGrowthMetric)),
                            series: .value("Curve", "Baby")
                        )
                        .foregroundStyle(ThemeColors.growthEmerald)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))

                        PointMark(
                            x: .value("Month", pt.ageMonths),
                            y: .value("Value", displayMetricValue(pt.value, metric: selectedGrowthMetric))
                        )
                        .foregroundStyle(ThemeColors.growthEmerald)
                        .symbolSize(48)
                    }
                }
                .chartXAxisLabel(L10n.tr("Age (Months)", locale: locale))
                .chartYAxisLabel(growthYAxisLabel(for: selectedGrowthMetric))
                .frame(height: 195)

                Text(L10n.tr("Dashed curves indicate WHO P3, P50 (median), and P97 standards for %@.", locale: locale, arguments: [baby.sex.localizedTitle(locale: locale)]))
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textSecondary)

                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .accessibilityHidden(true)
                    Text(L10n.tr("Informational reference only — WHO growth percentiles and wake windows are not medical advice or a clinical diagnosis. Consult your pediatrician for medical guidance.", locale: locale))
                        .font(.caption2)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                let sorted = baby.growthMeasurements.sorted { $0.measuredAt > $1.measuredAt }
                if !sorted.isEmpty {
                    Divider()
                    ForEach(sorted.prefix(4)) { item in
                        HStack {
                            Text(formatDateOnly(item.measuredAt))
                                .font(AppTypography.captionBold)
                                .foregroundStyle(ThemeColors.textPrimary)
                            Spacer()
                            Text(measurementRowText(item))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                            Button {
                                deleteGrowthMeasurement(item, from: baby)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.alertCoral)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L10n.tr("Delete", locale: locale))
                        }
                    }
                }
            }
        }
    }

    private func pediatricianReportCard(baby: BabyProfile) -> some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(L10n.tr("Pediatrician Visit Summary PDF", locale: locale), systemImage: "doc.richtext.fill")
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.brandPrimary)
                    Spacer()
                    if !storeManager.isPro {
                        Text(L10n.tr("Pro", locale: locale))
                            .font(AppTypography.badge)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(ThemeColors.brandPrimary, in: Capsule())
                    }
                }

                Text(L10n.tr("Generate a print-ready US Letter PDF with daily feed averages, sleep duration bars, diaper frequency, and WHO growth percentiles for your next clinic checkup.", locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)

                Button {
                    exportPediatricianPDF(for: baby)
                } label: {
                    Label(L10n.tr("Export Pediatrician PDF (%lld Days)", locale: locale, arguments: [reportDays]), systemImage: "square.and.arrow.up")
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func buildDailySleepPoints(for baby: BabyProfile, days: Int) -> [DailySleepChartPoint] {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        var result: [DailySleepChartPoint] = []

        for offset in (0..<days).reversed() {
            guard let dayStart = calendar.date(byAdding: .day, value: -offset, to: todayStart) else { continue }
            let daily = WHOGrowthCalculator.dailySummary(
                feedings: baby.feedingLogs,
                sleeps: baby.sleepSessions,
                diapers: baby.diaperLogs,
                pumpings: baby.pumpingLogs,
                on: dayStart,
                calendar: calendar
            )
            result.append(DailySleepChartPoint(
                day: dayStart,
                typeLabel: SleepType.nap.localizedTitle(locale: locale),
                hours: Double(daily.napSeconds) / 3600.0
            ))
            result.append(DailySleepChartPoint(
                day: dayStart,
                typeLabel: SleepType.night.localizedTitle(locale: locale),
                hours: Double(daily.nightSleepSeconds) / 3600.0
            ))
        }
        return result
    }

    private func buildDailyFeedingPoints(for baby: BabyProfile, days: Int) -> [DailyFeedingChartPoint] {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        var result: [DailyFeedingChartPoint] = []

        for offset in (0..<days).reversed() {
            guard let dayStart = calendar.date(byAdding: .day, value: -offset, to: todayStart) else { continue }
            let daily = WHOGrowthCalculator.dailySummary(
                feedings: baby.feedingLogs,
                sleeps: baby.sleepSessions,
                diapers: baby.diaperLogs,
                pumpings: baby.pumpingLogs,
                on: dayStart,
                calendar: calendar
            )
            result.append(DailyFeedingChartPoint(day: dayStart, feedCount: daily.feedCount))
        }
        return result
    }

    private func buildGrowthPlotPoints(for baby: BabyProfile, metric: WHOGrowthMetric) -> [BabyGrowthPlotPoint] {
        baby.growthMeasurements
            .sorted { $0.measuredAt < $1.measuredAt }
            .compactMap { item in
                let rawVal: Double?
                switch metric {
                case .weightKg: rawVal = item.weightKg
                case .lengthCm: rawVal = item.lengthCm
                case .headCircumferenceCm: rawVal = item.headCircumferenceCm
                }
                guard let val = rawVal else { return nil }
                let months = baby.ageInMonthsWHO(at: item.measuredAt)
                let p = WHOGrowthCalculator.percentile(value: val, metric: metric, sex: baby.sex, ageMonths: months)
                return BabyGrowthPlotPoint(id: item.id, ageMonths: months, value: val, percentile: p, date: item.measuredAt)
            }
    }

    private func displayMetricValue(_ metricValue: Double, metric: WHOGrowthMetric) -> Double {
        let isImperial = preferences.preferredGrowthUnitSystem == .imperial
        switch metric {
        case .weightKg:
            return isImperial ? metricValue / AppConstants.kgPerPound : metricValue
        case .lengthCm, .headCircumferenceCm:
            return isImperial ? metricValue / AppConstants.cmPerInch : metricValue
        }
    }

    private func formatMetricValue(_ metricValue: Double, metric: WHOGrowthMetric) -> String {
        switch metric {
        case .weightKg:
            return preferences.preferredGrowthUnitSystem.formatWeight(kg: metricValue, locale: locale)
        case .lengthCm, .headCircumferenceCm:
            return preferences.preferredGrowthUnitSystem.formatLength(cm: metricValue, locale: locale)
        }
    }

    private func growthYAxisLabel(for metric: WHOGrowthMetric) -> String {
        let isImperial = preferences.preferredGrowthUnitSystem == .imperial
        switch metric {
        case .weightKg:
            return isImperial ? L10n.tr("lb", locale: locale) : L10n.tr("kg", locale: locale)
        case .lengthCm, .headCircumferenceCm:
            return isImperial ? L10n.tr("in", locale: locale) : L10n.tr("cm", locale: locale)
        }
    }

    private func measurementRowText(_ item: GrowthMeasurement) -> String {
        var parts: [String] = []
        let unit = preferences.preferredGrowthUnitSystem
        if let w = item.weightKg {
            parts.append(unit.formatWeight(kg: w, locale: locale))
        }
        if let l = item.lengthCm {
            parts.append(unit.formatLength(cm: l, locale: locale))
        }
        if let h = item.headCircumferenceCm {
            parts.append(L10n.tr("HC %@", locale: locale, arguments: [unit.formatLength(cm: h, locale: locale)]))
        }
        return parts.joined(separator: " · ")
    }

    private func formatDateOnly(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = locale
        fmt.dateStyle = .medium
        fmt.timeStyle = .none
        return fmt.string(from: date)
    }

    @MainActor
    private func deleteGrowthMeasurement(_ item: GrowthMeasurement, from baby: BabyProfile) {
        baby.growthMeasurements.removeAll { $0.id == item.id }
        modelContext.delete(item)
        try? modelContext.save()
        HapticEngine.warning()
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
    }

    @MainActor
    private func exportPediatricianPDF(for baby: BabyProfile) {
        HapticEngine.impact(.medium)
        guard storeManager.canExportReports() else {
            router.presentPaywallSafely()
            return
        }
        cleanupTempShareFile()
        do {
            let url = try BabyExportSyncService.writePediatricianPDFFile(
                baby: baby,
                reportDays: reportDays,
                volumeUnit: preferences.preferredVolumeUnit,
                growthSystem: preferences.preferredGrowthUnitSystem,
                locale: locale
            )
            pendingShareFileURL = url
            activeSheet = .share(ShareableFileItem(url: url))
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    @MainActor
    private func cleanupTempShareFile() {
        if let staleURL = pendingShareFileURL {
            try? FileManager.default.removeItem(at: staleURL)
        }
        pendingShareFileURL = nil
    }
}
