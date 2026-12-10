import SwiftData
import SwiftUI

public struct TimesheetsView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(SLStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\JobProfile.createdAt, order: .forward)])
    private var allJobs: [JobProfile]

    @Query(sort: [SortDescriptor(\WorkShift.clockInAt, order: .reverse)])
    private var allShifts: [WorkShift]

    @State private var selectedFilterJobID: UUID? = nil
    @State private var periodOffset: Int = 0
    @State private var searchText: String = ""
    @State private var selectedShift: WorkShift? = nil
    @State private var editingShift: WorkShift? = nil
    @State private var pendingDeleteShift: WorkShift? = nil
    @State private var shareFileURL: URL? = nil
    @State private var exportAlertMessage: String? = nil

    public init() {}

    private var activeJobs: [JobProfile] {
        allJobs.filter { !$0.isArchived }
    }

    private var activeFilterJob: JobProfile? {
        if let selectedFilterJobID,
           let matched = activeJobs.first(where: { $0.id == selectedFilterJobID }) {
            return matched
        }
        if let prefID = preferences.selectedJobID,
           let matched = activeJobs.first(where: { $0.id == prefID }) {
            return matched
        }
        return activeJobs.first
    }

    private var currentPeriodWindow: PayPeriodWindow? {
        guard let job = activeFilterJob else { return nil }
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
        guard let job = activeFilterJob, let window = currentPeriodWindow else { return [] }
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
        guard let job = activeFilterJob, let window = currentPeriodWindow else { return nil }
        let config = PayrollJobConfig(from: job)
        let allJobShifts = allShifts
            .filter { $0.isCompleted && ($0.job?.id ?? $0.jobID) == job.id }
            .map(PayrollShiftInput.init(from:))
        return PayrollCalculator.calculatePayroll(
            shifts: allJobShifts,
            job: config,
            window: window,
            splitOvernightAtMidnight: preferences.splitOvernightAtMidnight
        )
    }

    private var filteredShifts: [WorkShift] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = jobShiftsInPeriod
        guard !trimmed.isEmpty else { return base }
        return base.filter { shift in
            shift.notes.lowercased().contains(trimmed)
                || shift.tagsCSV.lowercased().contains(trimmed)
                || (shift.job?.name.lowercased().contains(trimmed) ?? false)
        }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    if !activeJobs.isEmpty {
                        headerControls
                    }

                    List {
                        if let job = activeFilterJob, let summary = periodSummary {
                            Section {
                                periodOverviewBanner(job: job, summary: summary)
                                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                                    .listRowBackground(Color.clear)
                                    .listRowSeparator(.hidden)
                            }
                        }

                        if filteredShifts.isEmpty {
                            Section {
                                emptyTimesheetCard
                                    .listRowBackground(Color.clear)
                                    .listRowSeparator(.hidden)
                            }
                        } else if let job = activeFilterJob {
                            Section(L10n.tr("Shifts (%lld)", locale: locale, arguments: [filteredShifts.count])) {
                                ForEach(filteredShifts) { shift in
                                    shiftRow(shift: shift, job: job)
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            selectedShift = shift
                                        }
                                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                            Button(L10n.tr("Delete", locale: locale), role: .destructive) {
                                                pendingDeleteShift = shift
                                            }
                                            Button(L10n.tr("Edit", locale: locale)) {
                                                editingShift = shift
                                            }
                                            .tint(ThemeColors.brandPrimary)
                                        }
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle(L10n.tr("Timesheets", locale: locale))
            .searchable(text: $searchText, prompt: L10n.tr("Search notes, tags, or shifts", locale: locale))
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            exportPeriodPDF()
                        } label: {
                            Label(L10n.tr("Export PDF Timesheet", locale: locale), systemImage: "doc.richtext")
                        }
                        Button {
                            exportPeriodCSV()
                        } label: {
                            Label(L10n.tr("Export CSV Spreadsheet", locale: locale), systemImage: "tablecells")
                        }
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel(L10n.tr("Export Timesheet", locale: locale))
                    .disabled(activeFilterJob == nil || jobShiftsInPeriod.isEmpty)

                    Button {
                        router.showNewShiftSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .accessibilityLabel(L10n.tr("Add Manual Shift", locale: locale))
                }
            }
            .sheet(item: $selectedShift) { shift in
                ShiftDetailView(shift: shift)
            }
            .sheet(item: $editingShift) { shift in
                ShiftEditorSheetView(existingShift: shift)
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
                L10n.tr("Delete Shift Entry?", locale: locale),
                isPresented: Binding(
                    get: { pendingDeleteShift != nil },
                    set: { if !$0 { pendingDeleteShift = nil } }
                )
            ) {
                Button(L10n.tr("Delete", locale: locale), role: .destructive) {
                    if let target = pendingDeleteShift {
                        deleteShift(target)
                    }
                    pendingDeleteShift = nil
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {
                    pendingDeleteShift = nil
                }
            } message: {
                Text(L10n.tr("Are you sure you want to permanently remove this shift from your ledger?", locale: locale))
            }
            .alert(
                L10n.tr("ShiftLedger", locale: locale),
                isPresented: Binding(
                    get: { exportAlertMessage != nil },
                    set: { if !$0 { exportAlertMessage = nil } }
                )
            ) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(exportAlertMessage ?? "")
            }
            .onAppear {
                handlePendingDeepLinkIfNeeded()
            }
            .onChange(of: router.pendingShiftID) { _, _ in
                handlePendingDeepLinkIfNeeded()
            }
        }
    }

    private var headerControls: some View {
        VStack(spacing: 8) {
            if activeJobs.count > 1 {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(activeJobs) { job in
                            let isSelected = activeFilterJob?.id == job.id
                            Button {
                                HapticEngine.selection()
                                selectedFilterJobID = job.id
                                periodOffset = 0
                            } label: {
                                HStack(spacing: 6) {
                                    JobColorDot(hex: job.colorHex, size: 8)
                                    Text(job.name)
                                        .font(AppTypography.captionBold)
                                }
                                .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? ThemeColors.fromHex(job.colorHex) : ThemeColors.cardBackground)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .scrollIndicators(.hidden)
            }

            if let window = currentPeriodWindow {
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
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                        if periodOffset != 0 {
                            Button(L10n.tr("Jump to Current Period", locale: locale)) {
                                periodOffset = 0
                            }
                            .font(.caption2)
                            .foregroundStyle(ThemeColors.brandPrimary)
                        }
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
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(ThemeColors.cardBackground)
            }
        }
    }

    private func periodOverviewBanner(job: JobProfile, summary: PeriodPayrollSummary) -> some View {
        CardSurface(padding: 14, cornerRadius: 16) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(PayrollFormatting.durationHM(seconds: summary.totalWorkedSeconds))
                        .font(AppTypography.metricValue)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(
                        L10n.tr(
                            "Reg %.1fh · OT %.1fh",
                            locale: locale,
                            arguments: [summary.regularHours, summary.totalOvertimeHours]
                        )
                    )
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text(PayrollFormatting.currency(summary.grossPay, currencyCode: job.currencyCode, locale: locale))
                        .font(AppTypography.metricValue)
                        .foregroundStyle(ThemeColors.statusActive)
                    if preferences.showNetPayEstimate && storeManager.canUseTaxEstimator() {
                        Text(
                            L10n.tr(
                                "Net %@",
                                locale: locale,
                                arguments: [PayrollFormatting.currency(summary.estimatedNetPay, currencyCode: job.currencyCode, locale: locale)]
                            )
                        )
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.textSecondary)
                    } else {
                        Text(L10n.tr("Gross Pay", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
            }
        }
    }

    private func shiftRow(shift: WorkShift, job: JobProfile) -> some View {
        let config = PayrollJobConfig(from: job)
        let bd = periodSummary?.shiftBreakdownsByID[shift.id]
            ?? PayrollCalculator.singleShiftBreakdown(PayrollShiftInput(from: shift), job: config, splitOvernightAtMidnight: preferences.splitOvernightAtMidnight)

        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3)
                .fill(ThemeColors.fromHex(job.colorHex))
                .frame(width: 4, height: 42)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(PayrollFormatting.formattedDate(shift.clockInAt, dateStyle: .medium, timeStyle: .none, locale: locale))
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)

                    if shift.crossesMidnight() {
                        Text(L10n.tr("Overnight", locale: locale))
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(ThemeColors.statusBreak.opacity(0.15), in: Capsule())
                            .foregroundStyle(ThemeColors.statusBreak)
                    }

                    if bd.totalOvertimeHours > 0 {
                        Text(L10n.tr("OT", locale: locale))
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(ThemeColors.statusOvertime.opacity(0.15), in: Capsule())
                            .foregroundStyle(ThemeColors.statusOvertime)
                    }
                }

                let timeIn = PayrollFormatting.formattedDate(shift.clockInAt, dateStyle: .none, timeStyle: .short, locale: locale)
                let timeOut = shift.clockOutAt.map { PayrollFormatting.formattedDate($0, dateStyle: .none, timeStyle: .short, locale: locale) } ?? ""
                let timeRange = "\(timeIn) – \(timeOut)"
                Text("\(timeRange) · \(L10n.tr("Break %lldm", locale: locale, arguments: [bd.breakBreakdown.totalUnpaidBreakMinutes]))")
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(PayrollFormatting.currency(bd.grossPay, currencyCode: job.currencyCode, locale: locale))
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Text(PayrollFormatting.decimalHours(bd.totalWorkedHours, locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var emptyTimesheetCard: some View {
        CardSurface(padding: 20) {
            VStack(spacing: 10) {
                Image(systemName: "calendar.badge.exclamationmark")
                    .font(.largeTitle)
                    .foregroundStyle(ThemeColors.textSecondary)
                Text(L10n.tr("No Shifts in This Pay Period", locale: locale))
                    .font(AppTypography.sectionHeader)
                Text(L10n.tr("Clock in from the Time Clock tab or tap + to log a past shift.", locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }

    @MainActor
    private func handlePendingDeepLinkIfNeeded() {
        guard let targetID = router.pendingShiftID else { return }
        if let matched = allShifts.first(where: { $0.id == targetID }) {
            selectedShift = matched
            router.pendingShiftID = nil
        }
    }

    @MainActor
    private func deleteShift(_ shift: WorkShift) {
        modelContext.delete(shift)
        try? modelContext.save()
        SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }

    @MainActor
    private func exportPeriodPDF() {
        guard storeManager.canExportReports() else {
            router.presentPaywallSafely()
            return
        }
        guard let job = activeFilterJob, let summary = periodSummary, let window = currentPeriodWindow else { return }
        cleanupTempShareFile()
        do {
            shareFileURL = try PayrollExportService.writeTimesheetPDFFile(
                job: job,
                shifts: jobShiftsInPeriod,
                summary: summary,
                periodTitle: window.formattedRange(locale: locale),
                locale: locale
            )
        } catch {
            exportAlertMessage = error.localizedDescription
        }
    }

    @MainActor
    private func exportPeriodCSV() {
        guard storeManager.canExportReports() else {
            router.presentPaywallSafely()
            return
        }
        cleanupTempShareFile()
        do {
            shareFileURL = try PayrollExportService.writeCSVFile(
                jobs: allJobs,
                shifts: jobShiftsInPeriod,
                splitOvernightAtMidnight: preferences.splitOvernightAtMidnight,
                locale: locale
            )
        } catch {
            exportAlertMessage = error.localizedDescription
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
