import Charts
import SwiftData
import SwiftUI

public struct TimeClockView: View {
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

    @State private var showJobEditor = false
    @State private var showDiscardConfirm = false
    @State private var showBreakTypeSheet = false
    @State private var selectedInspectShift: WorkShift? = nil

    public init() {}

    private var activeJobs: [JobProfile] {
        allJobs.filter { !$0.isArchived }
    }

    private var nonDemoJobCount: Int {
        allJobs.filter { !$0.isDemo }.count
    }

    private var selectedJob: JobProfile? {
        if let activeJob = clockManager.activeShift?.job, !activeJob.isArchived {
            return activeJob
        }
        if let id = preferences.selectedJobID,
           let matched = activeJobs.first(where: { $0.id == id }) {
            return matched
        }
        return activeJobs.first
    }

    private var periodWindow: PayPeriodWindow? {
        guard let job = selectedJob else { return nil }
        return PayrollCalculator.payPeriodRange(
            for: Date(),
            frequency: job.payPeriodFrequency,
            startWeekday: job.payPeriodStartWeekday,
            anchorDate: job.payPeriodAnchorDate
        )
    }

    private var periodSummary: PeriodPayrollSummary? {
        guard let job = selectedJob, let window = periodWindow else { return nil }
        let config = PayrollJobConfig(from: job)
        let jobShifts = allShifts
            .filter { $0.isCompleted && ($0.job?.id ?? $0.jobID) == job.id }
            .map(PayrollShiftInput.init(from:))
        return PayrollCalculator.calculatePayroll(
            shifts: jobShifts,
            job: config,
            window: window,
            splitOvernightAtMidnight: preferences.splitOvernightAtMidnight,
            referenceDate: clockManager.now
        )
    }

    private var recentCompletedShifts: [WorkShift] {
        guard let job = selectedJob else { return [] }
        return allShifts
            .filter { $0.isCompleted && ($0.job?.id ?? $0.jobID) == job.id }
            .prefix(3)
            .map { $0 }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        jobSelectorStrip
                        if let job = selectedJob {
                            chronometerCard(job: job)
                            periodSummaryCard(job: job)
                            if !recentCompletedShifts.isEmpty {
                                recentShiftsCard(job: job)
                            }
                        } else {
                            noJobEmptyCard
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L10n.tr("Time Clock", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        HapticEngine.impact(.light)
                        router.showNewShiftSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .accessibilityLabel(L10n.tr("Log Past Shift", locale: locale))
                }
            }
            .sheet(isPresented: $showJobEditor) {
                JobEditorSheetView(existingJob: nil)
            }
            .sheet(item: $selectedInspectShift) { shift in
                ShiftDetailView(shift: shift)
            }
            .confirmationDialog(
                L10n.tr("Start Break", locale: locale),
                isPresented: $showBreakTypeSheet,
                titleVisibility: .visible
            ) {
                Button(L10n.tr("Unpaid Meal / Rest Break", locale: locale)) {
                    HapticEngine.impact(.medium)
                    _ = clockManager.startBreak(isPaid: false, label: L10n.tr("Unpaid Break", locale: locale), in: modelContext, locale: locale)
                    SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                }
                Button(L10n.tr("Paid Short Break", locale: locale)) {
                    HapticEngine.impact(.medium)
                    _ = clockManager.startBreak(isPaid: true, label: L10n.tr("Paid Break", locale: locale), in: modelContext, locale: locale)
                    SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            }
            .alert(L10n.tr("Discard Active Shift?", locale: locale), isPresented: $showDiscardConfirm) {
                Button(L10n.tr("Discard Shift", locale: locale), role: .destructive) {
                    HapticEngine.warning()
                    clockManager.discardActiveShift(in: modelContext)
                    SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This removes the currently running shift without saving it to your timesheet.", locale: locale))
            }
        }
    }

    private var jobSelectorStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(activeJobs) { job in
                    let isSelected = selectedJob?.id == job.id
                    let isLockedByActiveShift = clockManager.activeShift != nil && clockManager.activeShift?.job?.id != job.id
                    Button {
                        guard !isLockedByActiveShift else { return }
                        HapticEngine.selection()
                        preferences.selectedJobID = job.id
                    } label: {
                        HStack(spacing: 8) {
                            JobColorDot(hex: job.colorHex, size: 9)
                            Text(job.name)
                                .font(AppTypography.cardTitle)
                                .lineLimit(1)
                            Text("\(PayrollFormatting.currency(job.hourlyRate, currencyCode: job.currencyCode, locale: locale))/h")
                                .font(AppTypography.caption)
                                .foregroundStyle(isSelected ? .white.opacity(0.88) : ThemeColors.textSecondary)
                        }
                        .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            Capsule()
                                .fill(isSelected ? ThemeColors.fromHex(job.colorHex) : ThemeColors.cardBackground)
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(isSelected ? Color.clear : ThemeColors.subtleBorder, lineWidth: 1)
                        )
                        .opacity(isLockedByActiveShift ? 0.5 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .disabled(isLockedByActiveShift)
                }

                Button {
                    HapticEngine.impact(.light)
                    if storeManager.canAddJob(currentNonDemoJobCount: nonDemoJobCount) {
                        showJobEditor = true
                    } else {
                        router.presentPaywallSafely()
                    }
                } label: {
                    Label(L10n.tr("New Job", locale: locale), systemImage: "plus")
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(ThemeColors.cardBackground, in: Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(ThemeColors.brandPrimary.opacity(0.35), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    private func chronometerCard(job: JobProfile) -> some View {
        let state = clockManager.clockState
        let stateColor = ThemeColors.color(for: state)
        let workedSeconds = clockManager.currentWorkedSeconds(for: job)
        let activeBreakSeconds = clockManager.currentBreakSeconds()
        let unpaidBreakTotal = clockManager.totalUnpaidBreakSecondsSoFar(for: job)
        let liveGross = clockManager.currentEstimatedPay(for: job)

        return CardSurface(padding: 20, cornerRadius: 22, borderColor: state == .idle ? nil : stateColor.opacity(0.45)) {
            VStack(spacing: 18) {
                HStack {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(stateColor)
                            .frame(width: 8, height: 8)
                        Text(state.localizedTitle(locale: locale))
                            .font(AppTypography.badge)
                            .foregroundStyle(stateColor)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(stateColor.opacity(0.14), in: Capsule())

                    Spacer()

                    if let active = clockManager.activeShift {
                        Text(L10n.tr("In %@", locale: locale, arguments: [formatTime(active.clockInAt)]))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.textSecondary)
                    } else {
                        Text(job.payPeriodFrequency.localizedTitle(locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                VStack(spacing: 6) {
                    Text(PayrollFormatting.timerHMS(seconds: workedSeconds))
                        .font(AppTypography.timerHero)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .contentTransition(.numericText())

                    if state == .onBreak {
                        Text(L10n.tr("Break elapsed: %@", locale: locale, arguments: [PayrollFormatting.timerHMS(seconds: activeBreakSeconds)]))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.statusBreak)
                    } else if state == .clockedIn {
                        HStack(spacing: 14) {
                            Text(L10n.tr("Est. %@", locale: locale, arguments: [PayrollFormatting.currency(liveGross, currencyCode: job.currencyCode, locale: locale)]))
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(ThemeColors.statusActive)
                            if unpaidBreakTotal > 0 {
                                Text("· \(L10n.tr("Break %@", locale: locale, arguments: [PayrollFormatting.durationHM(seconds: unpaidBreakTotal)]))")
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                        }
                    } else {
                        Text(L10n.tr("Ready to clock in at %@", locale: locale, arguments: [job.name]))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                if state == .idle {
                    VStack(spacing: 10) {
                        Button {
                            HapticEngine.success()
                            _ = clockManager.clockIn(job: job, in: modelContext, preferences: preferences)
                            SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                        } label: {
                            Label(L10n.tr("Clock In", locale: locale), systemImage: "play.circle.fill")
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            HapticEngine.impact(.light)
                            router.showNewShiftSheet = true
                        } label: {
                            Label(L10n.tr("Add Manual Shift", locale: locale), systemImage: "calendar.badge.plus")
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(ThemeColors.brandPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    VStack(spacing: 10) {
                        HStack(spacing: 12) {
                            if state == .onBreak {
                                Button {
                                    HapticEngine.success()
                                    clockManager.endBreak(in: modelContext)
                                    SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                                } label: {
                                    Label(L10n.tr("Resume Shift", locale: locale), systemImage: "play.fill")
                                        .font(AppTypography.cardTitle)
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 15)
                                        .background(ThemeColors.statusActive, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            } else {
                                Button {
                                    HapticEngine.impact(.light)
                                    showBreakTypeSheet = true
                                } label: {
                                    Label(L10n.tr("Take Break", locale: locale), systemImage: "cup.and.saucer.fill")
                                        .font(AppTypography.cardTitle)
                                        .foregroundStyle(ThemeColors.statusBreak)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 15)
                                        .background(ThemeColors.statusBreak.opacity(0.14), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }

                            Button {
                                HapticEngine.impact(.medium)
                                router.showClockOutSheet = true
                            } label: {
                                Label(L10n.tr("Clock Out", locale: locale), systemImage: "stop.circle.fill")
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 15)
                                    .background(ThemeColors.statusDanger, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }

                        Button(L10n.tr("Discard Active Shift", locale: locale), role: .destructive) {
                            showDiscardConfirm = true
                        }
                        .font(AppTypography.caption)
                    }
                }

                if job.autoBreakEnabled {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.caption2)
                            .foregroundStyle(ThemeColors.brandPrimary)
                        Text(
                            L10n.tr(
                                "Auto-deducts %lldm unpaid break after %.0fh shift",
                                locale: locale,
                                arguments: [job.autoBreakMinutes, job.autoBreakTriggerHours]
                            )
                        )
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
            }
        }
    }

    private func periodSummaryCard(job: JobProfile) -> some View {
        let summary = periodSummary
        let window = periodWindow

        return CardSurface {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("Current Pay Period", locale: locale))
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(ThemeColors.textPrimary)
                        if let window {
                            Text(window.formattedRange(locale: locale))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                    Spacer()
                    Text(job.payPeriodStartWeekday.shortLabel(locale: locale))
                        .font(AppTypography.badge)
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                }

                HStack(spacing: 10) {
                    kpiTile(
                        title: L10n.tr("Worked", locale: locale),
                        value: PayrollFormatting.durationHM(seconds: summary?.totalWorkedSeconds ?? 0),
                        subtitle: L10n.tr("OT %.1fh", locale: locale, arguments: [summary?.totalOvertimeHours ?? 0]),
                        accent: ThemeColors.brandPrimary
                    )
                    kpiTile(
                        title: L10n.tr("Gross Pay", locale: locale),
                        value: PayrollFormatting.currency(summary?.grossPay ?? 0, currencyCode: job.currencyCode, locale: locale),
                        subtitle: L10n.tr("%lld shifts", locale: locale, arguments: [summary?.shiftBreakdownsByID.count ?? 0]),
                        accent: ThemeColors.statusActive
                    )
                    if preferences.showNetPayEstimate {
                        if storeManager.canUseTaxEstimator() {
                            kpiTile(
                                title: L10n.tr("Est. Net", locale: locale),
                                value: PayrollFormatting.currency(summary?.estimatedNetPay ?? 0, currencyCode: job.currencyCode, locale: locale),
                                subtitle: String(format: "-%.1f%%", locale: locale, job.totalTaxPercent),
                                accent: ThemeColors.statusBreak
                            )
                        } else {
                            Button {
                                router.presentPaywallSafely()
                            } label: {
                                kpiTile(
                                    title: L10n.tr("Est. Net", locale: locale),
                                    value: L10n.tr("Pro", locale: locale),
                                    subtitle: L10n.tr("Tax estimator", locale: locale),
                                    accent: ThemeColors.brandPrimary
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if let buckets = summary?.dailyBuckets, !buckets.isEmpty {
                    let dayLabel = L10n.tr("Day", locale: locale)
                    let baseLabel = L10n.tr("Base", locale: locale)
                    let regularLabel = L10n.tr("Regular", locale: locale)
                    let otStartLabel = L10n.tr("OT Start", locale: locale)
                    let otEndLabel = L10n.tr("OT End", locale: locale)
                    let dtStartLabel = L10n.tr("DT Start", locale: locale)
                    let dtEndLabel = L10n.tr("DT End", locale: locale)

                    Chart(buckets) { day in
                        BarMark(
                            x: .value(dayLabel, day.dayStart, unit: .day),
                            yStart: .value(baseLabel, 0),
                            yEnd: .value(regularLabel, day.regularHours)
                        )
                        .foregroundStyle(ThemeColors.brandPrimary)

                        if day.overtime15Hours > 0 {
                            BarMark(
                                x: .value(dayLabel, day.dayStart, unit: .day),
                                yStart: .value(otStartLabel, day.regularHours),
                                yEnd: .value(otEndLabel, day.regularHours + day.overtime15Hours)
                            )
                            .foregroundStyle(ThemeColors.statusBreak)
                        }

                        if day.doubleTime20Hours > 0 {
                            BarMark(
                                x: .value(dayLabel, day.dayStart, unit: .day),
                                yStart: .value(dtStartLabel, day.regularHours + day.overtime15Hours),
                                yEnd: .value(dtEndLabel, day.totalHours)
                            )
                            .foregroundStyle(ThemeColors.statusDanger)
                        }
                    }
                    .frame(height: 120)
                    .chartYAxis {
                        AxisMarks(position: .leading)
                    }
                }
            }
        }
    }

    private func recentShiftsCard(job: JobProfile) -> some View {
        let config = PayrollJobConfig(from: job)
        return CardSurface {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.tr("Recent Shifts", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    Button(L10n.tr("See All", locale: locale)) {
                        router.selectedTab = .timesheets
                    }
                    .font(AppTypography.captionBold)
                    .foregroundStyle(ThemeColors.brandPrimary)
                }

                ForEach(recentCompletedShifts) { shift in
                    let bd = periodSummary?.shiftBreakdownsByID[shift.id]
                        ?? PayrollCalculator.singleShiftBreakdown(PayrollShiftInput(from: shift), job: config, splitOvernightAtMidnight: preferences.splitOvernightAtMidnight)

                    Button {
                        selectedInspectShift = shift
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(formatDate(shift.clockInAt))
                                        .font(AppTypography.cardTitle)
                                        .foregroundStyle(ThemeColors.textPrimary)
                                    if shift.crossesMidnight() {
                                        Text(L10n.tr("Overnight", locale: locale))
                                            .font(AppTypography.badge)
                                            .foregroundStyle(ThemeColors.statusBreak)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(ThemeColors.statusBreak.opacity(0.14), in: Capsule())
                                    }
                                }
                                Text("\(formatTime(shift.clockInAt)) – \(shift.clockOutAt.map(formatTime) ?? "")")
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 3) {
                                Text(PayrollFormatting.currency(bd.grossPay, currencyCode: job.currencyCode, locale: locale))
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text(PayrollFormatting.durationHM(seconds: bd.breakBreakdown.netWorkedSeconds))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)

                    if shift.id != recentCompletedShifts.last?.id {
                        Divider()
                    }
                }
            }
        }
    }

    private var noJobEmptyCard: some View {
        CardSurface(padding: 24) {
            VStack(spacing: 14) {
                Image(systemName: "briefcase.fill")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandPrimary)
                Text(L10n.tr("Create Your First Job Profile", locale: locale))
                    .font(AppTypography.sectionHeader)
                Text(L10n.tr("Set your hourly rate, overtime rules, and pay period start weekday to start tracking shifts.", locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)
                Button {
                    showJobEditor = true
                } label: {
                    Text(L10n.tr("Add Job Profile", locale: locale))
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(ThemeColors.brandPrimary, in: Capsule())
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func kpiTile(title: String, value: String, subtitle: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
                .lineLimit(1)
            Text(value)
                .font(AppTypography.cardTitle)
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(ThemeColors.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}
