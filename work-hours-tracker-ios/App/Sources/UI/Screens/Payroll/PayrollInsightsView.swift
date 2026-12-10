import Charts
import SwiftData
import SwiftUI

public struct PayrollInsightsView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(SLStoreManager.self) private var storeManager
    @Environment(TimeClockManager.self) private var clockManager

    @Query(sort: [SortDescriptor(\JobProfile.createdAt, order: .forward)])
    private var allJobs: [JobProfile]

    @Query(sort: [SortDescriptor(\WorkShift.clockInAt, order: .reverse)])
    private var allShifts: [WorkShift]

    @State private var selectedJobID: UUID? = nil
    @State private var periodOffset: Int = 0
    @State private var editingJob: JobProfile? = nil
    @State private var showNewJobSheet: Bool = false
    @State private var pendingDeleteJob: JobProfile? = nil
    @State private var shareFileURL: URL? = nil
    @State private var alertMessage: String? = nil

    public init() {}

    private var activeJobs: [JobProfile] {
        allJobs.filter { !$0.isArchived }
    }

    private var nonDemoJobCount: Int {
        allJobs.filter { !$0.isDemo }.count
    }

    private var activeJob: JobProfile? {
        if let selectedJobID, let match = activeJobs.first(where: { $0.id == selectedJobID }) {
            return match
        }
        if let prefID = preferences.selectedJobID, let match = activeJobs.first(where: { $0.id == prefID }) {
            return match
        }
        return activeJobs.first
    }

    private var currentWindow: PayPeriodWindow? {
        guard let job = activeJob else { return nil }
        let base = PayrollCalculator.payPeriodRange(
            for: Date(),
            frequency: job.payPeriodFrequency,
            startWeekday: job.payPeriodStartWeekday,
            anchorDate: job.payPeriodAnchorDate
        )
        return PayrollCalculator.shiftPayPeriod(
            from: base,
            step: periodOffset,
            startWeekday: job.payPeriodStartWeekday,
            anchorDate: job.payPeriodAnchorDate
        )
    }

    private var jobShiftsInPeriod: [WorkShift] {
        guard let job = activeJob, let window = currentWindow else { return [] }
        return allShifts.filter { shift in
            guard shift.isCompleted, (shift.job?.id ?? shift.jobID) == job.id else { return false }
            let slices = PayrollCalculator.splitShiftIntoCalendarDaySlices(
                PayrollShiftInput(from: shift),
                job: PayrollJobConfig(from: job),
                splitOvernightAtMidnight: preferences.splitOvernightAtMidnight
            )
            return slices.contains { window.contains($0.dayStart) || window.contains($0.sliceStart) }
        }
    }

    private var periodSummary: PeriodPayrollSummary? {
        guard let job = activeJob, let window = currentWindow else { return nil }
        let jobShifts = allShifts
            .filter { $0.isCompleted && ($0.job?.id ?? $0.jobID) == job.id }
            .map(PayrollShiftInput.init(from:))
        return PayrollCalculator.calculatePayroll(
            shifts: jobShifts,
            job: PayrollJobConfig(from: job),
            window: window,
            splitOvernightAtMidnight: preferences.splitOvernightAtMidnight
        )
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        if let job = activeJob, let window = currentWindow, let summary = periodSummary {
                            periodHeaderCard(job: job, window: window)
                            paycheckBreakdownCard(job: job, summary: summary)
                            if !summary.dailyBuckets.isEmpty {
                                dailyPayChartCard(job: job, buckets: summary.dailyBuckets)
                            }
                            exportActionsCard(job: job, window: window, summary: summary)
                        }
                        jobsDirectoryCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L10n.tr("Payroll & Jobs", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        handleCreateJobTap()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .accessibilityLabel(L10n.tr("Add Job Profile", locale: locale))
                }
            }
            .sheet(isPresented: $showNewJobSheet) {
                JobEditorSheetView(existingJob: nil)
            }
            .sheet(item: $editingJob) { job in
                JobEditorSheetView(existingJob: job)
            }
            .sheet(isPresented: Binding(
                get: { shareFileURL != nil },
                set: { isPresented in
                    if !isPresented {
                        cleanupTempShareFile()
                    }
                }
            )) {
                if let url = shareFileURL {
                    ShareSheet(items: [url])
                }
            }
            .alert(
                L10n.tr("Delete Job Profile?", locale: locale),
                isPresented: Binding(
                    get: { pendingDeleteJob != nil },
                    set: { if !$0 { pendingDeleteJob = nil } }
                )
            ) {
                Button(L10n.tr("Delete", locale: locale), role: .destructive) {
                    if let target = pendingDeleteJob {
                        deleteJob(target)
                    }
                    pendingDeleteJob = nil
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {
                    pendingDeleteJob = nil
                }
            } message: {
                Text(L10n.tr("Deleting this job also removes all shifts linked to it on this device.", locale: locale))
            }
            .alert(
                L10n.tr("ShiftLedger", locale: locale),
                isPresented: Binding(
                    get: { alertMessage != nil },
                    set: { if !$0 { alertMessage = nil } }
                )
            ) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }

    private func periodHeaderCard(job: JobProfile, window: PayPeriodWindow) -> some View {
        CardSurface {
            VStack(spacing: 12) {
                if activeJobs.count > 1 {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(activeJobs) { item in
                                let isSelected = item.id == job.id
                                Button {
                                    HapticEngine.selection()
                                    selectedJobID = item.id
                                    periodOffset = 0
                                } label: {
                                    HStack(spacing: 6) {
                                        JobColorDot(hex: item.colorHex, size: 8)
                                        Text(item.name)
                                            .font(AppTypography.captionBold)
                                    }
                                    .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(
                                        Capsule()
                                            .fill(isSelected ? ThemeColors.fromHex(item.colorHex) : ThemeColors.elevatedSurface)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }

                HStack {
                    Button {
                        HapticEngine.impact(.light)
                        periodOffset -= 1
                    } label: {
                        Image(systemName: "chevron.left.circle.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }
                    .accessibilityLabel(L10n.tr("Previous Pay Period", locale: locale))

                    Spacer()

                    VStack(spacing: 2) {
                        Text(window.formattedRange(locale: locale))
                            .font(AppTypography.sectionHeader)
                        Text("\(job.payPeriodFrequency.localizedTitle(locale: locale)) · \(L10n.tr("Starts %@", locale: locale, arguments: [job.payPeriodStartWeekday.localizedTitle(locale: locale)]))")
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }

                    Spacer()

                    Button {
                        HapticEngine.impact(.light)
                        periodOffset += 1
                    } label: {
                        Image(systemName: "chevron.right.circle.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }
                    .accessibilityLabel(L10n.tr("Next Pay Period", locale: locale))
                }
            }
        }
    }

    private func paycheckBreakdownCard(job: JobProfile, summary: PeriodPayrollSummary) -> some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.tr("Paycheck Breakdown", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Spacer()
                    Text(job.overtimeMode.localizedTitle(locale: locale))
                        .font(AppTypography.badge)
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                }

                Divider()

                breakdownRow(
                    label: L10n.tr("Regular (%@)", locale: locale, arguments: [PayrollFormatting.decimalHours(summary.regularHours, locale: locale)]),
                    value: PayrollFormatting.currency(summary.regularPay, currencyCode: job.currencyCode, locale: locale),
                    color: ThemeColors.textPrimary
                )

                if summary.overtime15Hours > 0 {
                    breakdownRow(
                        label: L10n.tr("Overtime 1.5x (%@)", locale: locale, arguments: [PayrollFormatting.decimalHours(summary.overtime15Hours, locale: locale)]),
                        value: PayrollFormatting.currency(summary.overtimePay, currencyCode: job.currencyCode, locale: locale),
                        color: ThemeColors.statusBreak
                    )
                }

                if summary.doubleTime20Hours > 0 {
                    breakdownRow(
                        label: L10n.tr("Double Time 2.0x (%@)", locale: locale, arguments: [PayrollFormatting.decimalHours(summary.doubleTime20Hours, locale: locale)]),
                        value: PayrollFormatting.currency(summary.doubleTimePay, currencyCode: job.currencyCode, locale: locale),
                        color: ThemeColors.statusDanger
                    )
                }

                if summary.tipsTotal + summary.bonusTotal > 0 {
                    breakdownRow(
                        label: L10n.tr("Tips & Bonuses", locale: locale),
                        value: PayrollFormatting.currency(summary.tipsTotal + summary.bonusTotal, currencyCode: job.currencyCode, locale: locale),
                        color: ThemeColors.statusActive
                    )
                }

                if summary.stipendTotal > 0 {
                    breakdownRow(
                        label: L10n.tr("Daily Stipends (%lld days)", locale: locale, arguments: [summary.workedDaysCount]),
                        value: PayrollFormatting.currency(summary.stipendTotal, currencyCode: job.currencyCode, locale: locale),
                        color: ThemeColors.brandPrimary
                    )
                }

                Divider()

                HStack {
                    Text(L10n.tr("Gross Pay", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Spacer()
                    Text(PayrollFormatting.currency(summary.grossPay, currencyCode: job.currencyCode, locale: locale))
                        .font(AppTypography.metricValue)
                        .foregroundStyle(ThemeColors.textPrimary)
                }

                if storeManager.canUseTaxEstimator() {
                    breakdownRow(
                        label: L10n.tr("Est. Withholding (%.1f%%)", locale: locale, arguments: [job.totalTaxPercent]),
                        value: "-\(PayrollFormatting.currency(summary.estimatedTax, currencyCode: job.currencyCode, locale: locale))",
                        color: ThemeColors.statusBreak
                    )
                    HStack {
                        Text(L10n.tr("Estimated After-Tax Net", locale: locale))
                            .font(AppTypography.sectionHeader)
                        Spacer()
                        Text(PayrollFormatting.currency(summary.estimatedNetPay, currencyCode: job.currencyCode, locale: locale))
                            .font(AppTypography.payHero)
                            .foregroundStyle(ThemeColors.statusActive)
                    }
                } else {
                    Button {
                        router.presentPaywallSafely()
                    } label: {
                        HStack {
                            Image(systemName: "lock.fill")
                            Text(L10n.tr("Unlock After-Tax Net Pay Estimator (Pro)", locale: locale))
                                .font(AppTypography.captionBold)
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .padding(12)
                        .background(ThemeColors.brandPrimary.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func dailyPayChartCard(job: JobProfile, buckets: [DailyHoursBucket]) -> some View {
        let dateLabel = L10n.tr("Date", locale: locale)
        let grossLabel = L10n.tr("Gross", locale: locale)

        return CardSurface {
            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.tr("Daily Earnings", locale: locale))
                    .font(AppTypography.sectionHeader)
                Chart(buckets) { bucket in
                    BarMark(
                        x: .value(dateLabel, bucket.dayStart, unit: .day),
                        y: .value(grossLabel, bucket.grossPay)
                    )
                    .foregroundStyle(ThemeColors.fromHex(job.colorHex).gradient)
                    .cornerRadius(4)
                }
                .frame(height: 150)
            }
        }
    }

    private func exportActionsCard(job: JobProfile, window: PayPeriodWindow, summary: PeriodPayrollSummary) -> some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.tr("Payroll Reports", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Spacer()
                    if !storeManager.canExportReports() {
                        Text(L10n.tr("Pro", locale: locale))
                            .font(AppTypography.badge)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(ThemeColors.brandPrimary, in: Capsule())
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        runProExport {
                            try PayrollExportService.writeTimesheetPDFFile(
                                job: job,
                                shifts: jobShiftsInPeriod,
                                summary: summary,
                                periodTitle: window.formattedRange(locale: locale),
                                locale: locale
                            )
                        }
                    } label: {
                        Label(L10n.tr("PDF Timesheet", locale: locale), systemImage: "doc.richtext.fill")
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        runProExport {
                            try PayrollExportService.writeCSVFile(
                                jobs: allJobs,
                                shifts: jobShiftsInPeriod,
                                splitOvernightAtMidnight: preferences.splitOvernightAtMidnight,
                                locale: locale
                            )
                        }
                    } label: {
                        Label(L10n.tr("CSV Export", locale: locale), systemImage: "tablecells.fill")
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var jobsDirectoryCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.tr("Job Profiles (%lld)", locale: locale, arguments: [activeJobs.count]))
                        .font(AppTypography.sectionHeader)
                    Spacer()
                    Button(L10n.tr("Add Job", locale: locale)) {
                        handleCreateJobTap()
                    }
                    .font(AppTypography.captionBold)
                    .foregroundStyle(ThemeColors.brandPrimary)
                }

                ForEach(activeJobs) { job in
                    HStack(spacing: 12) {
                        JobColorDot(hex: job.colorHex, size: 12)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(job.name)
                                    .font(AppTypography.cardTitle)
                                if job.geofenceEnabled && job.hasValidGeofenceCoordinates {
                                    Image(systemName: "location.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(ThemeColors.statusActive)
                                }
                            }
                            Text("\(PayrollFormatting.currency(job.hourlyRate, currencyCode: job.currencyCode, locale: locale))/h · \(job.payPeriodFrequency.localizedTitle(locale: locale)) (\(job.payPeriodStartWeekday.shortLabel(locale: locale)))")
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Spacer()

                        Button {
                            editingJob = job
                        } label: {
                            Image(systemName: "slider.horizontal.3")
                                .foregroundStyle(ThemeColors.brandPrimary)
                                .padding(8)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.tr("Edit Job Profile", locale: locale))

                        if activeJobs.count > 1 {
                            Button(role: .destructive) {
                                pendingDeleteJob = job
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(ThemeColors.statusDanger)
                                    .padding(8)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L10n.tr("Delete Job Profile", locale: locale))
                        }
                    }
                    .padding(.vertical, 4)

                    if job.id != activeJobs.last?.id {
                        Divider()
                    }
                }
            }
        }
    }

    private func breakdownRow(label: String, value: String, color: Color) -> some View {
        HStack {
            Text(label)
                .font(AppTypography.body)
                .foregroundStyle(ThemeColors.textSecondary)
            Spacer()
            Text(value)
                .font(AppTypography.monoDigit)
                .foregroundStyle(color)
        }
    }

    @MainActor
    private func handleCreateJobTap() {
        HapticEngine.impact(.light)
        if storeManager.canAddJob(currentNonDemoJobCount: nonDemoJobCount) {
            showNewJobSheet = true
        } else {
            router.presentPaywallSafely()
        }
    }

    @MainActor
    private func deleteJob(_ job: JobProfile) {
        if let active = clockManager.activeShift, (active.job?.id ?? active.jobID) == job.id {
            clockManager.discardActiveShift(in: modelContext)
        }
        if selectedJobID == job.id {
            selectedJobID = nil
        }
        modelContext.delete(job)
        try? modelContext.save()
        if preferences.selectedJobID == job.id {
            preferences.selectedJobID = activeJobs.first(where: { $0.id != job.id })?.id
        }
        SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }

    @MainActor
    private func runProExport(_ builder: () throws -> URL) {
        guard storeManager.canExportReports() else {
            router.presentPaywallSafely()
            return
        }
        cleanupTempShareFile()
        do {
            shareFileURL = try builder()
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    @MainActor
    private func cleanupTempShareFile() {
        if let staleURL = shareFileURL {
            try? FileManager.default.removeItem(at: staleURL)
        }
        shareFileURL = nil
    }
}
