import SwiftData
import SwiftUI

public struct ShiftDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(SLStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\JobProfile.createdAt, order: .forward)])
    private var allJobs: [JobProfile]

    public let shift: WorkShift

    @State private var showEditSheet = false
    @State private var showDeleteConfirm = false
    @State private var shareFileURL: URL? = nil
    @State private var exportAlertMessage: String? = nil

    public init(shift: WorkShift) {
        self.shift = shift
    }

    private var resolvedJob: JobProfile? {
        shift.job ?? allJobs.first(where: { $0.id == shift.jobID })
    }

    private var jobConfig: PayrollJobConfig {
        resolvedJob.map(PayrollJobConfig.init(from:)) ?? PayrollJobConfig()
    }

    private var currencyCode: String {
        resolvedJob?.currencyCode ?? preferences.defaultCurrencyCode
    }

    private var breakdown: ShiftPayBreakdown {
        PayrollCalculator.singleShiftBreakdown(
            PayrollShiftInput(from: shift),
            job: jobConfig,
            splitOvernightAtMidnight: preferences.splitOvernightAtMidnight
        )
    }

    private var daySlices: [DaySlice] {
        PayrollCalculator.splitShiftIntoCalendarDaySlices(
            PayrollShiftInput(from: shift),
            job: jobConfig,
            splitOvernightAtMidnight: true
        )
    }

    public var body: some View {
        NavigationStack {
            List {
                if !shift.isDeleted {
                    shiftDetailsSections
                }
            }
            .navigationTitle(L10n.tr("Shift Details", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Close", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Edit", locale: locale)) {
                        showEditSheet = true
                    }
                    .disabled(shift.isDeleted)
                }
            }
            .sheet(isPresented: $showEditSheet) {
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
            .alert(L10n.tr("Delete Shift Entry?", locale: locale), isPresented: $showDeleteConfirm) {
                Button(L10n.tr("Delete", locale: locale), role: .destructive) {
                    if !shift.isDeleted {
                        modelContext.delete(shift)
                        try? modelContext.save()
                        SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                    }
                    dismiss()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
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
        }
    }

    @ViewBuilder
    private var shiftDetailsSections: some View {
        Section(L10n.tr("Shift Overview", locale: locale)) {
            LabeledContent(L10n.tr("Job", locale: locale)) {
                Text(resolvedJob?.name ?? L10n.tr("Primary Job", locale: locale))
                    .fontWeight(.semibold)
            }
            LabeledContent(L10n.tr("Clock In", locale: locale)) {
                Text(PayrollFormatting.formattedDate(shift.clockInAt, dateStyle: .medium, timeStyle: .short, locale: locale))
            }
            LabeledContent(L10n.tr("Clock Out", locale: locale)) {
                Text(shift.clockOutAt.map { PayrollFormatting.formattedDate($0, dateStyle: .medium, timeStyle: .short, locale: locale) } ?? L10n.tr("Active", locale: locale))
            }
            LabeledContent(L10n.tr("Net Worked Time", locale: locale)) {
                Text(PayrollFormatting.durationHM(seconds: breakdown.breakBreakdown.netWorkedSeconds))
                    .fontWeight(.bold)
            }
            LabeledContent(L10n.tr("Hourly Rate", locale: locale)) {
                Text("\(PayrollFormatting.currency(breakdown.effectiveRate, currencyCode: currencyCode, locale: locale))/h")
            }
        }

        if daySlices.count > 1 {
            Section(L10n.tr("Overnight Midnight Split", locale: locale)) {
                ForEach(daySlices, id: \.dayStart) { slice in
                    LabeledContent(PayrollFormatting.formattedDate(slice.dayStart, dateStyle: .medium, timeStyle: .none, locale: locale)) {
                        Text(PayrollFormatting.durationHM(seconds: slice.netWorkedSeconds))
                    }
                }
            }
        }

        Section(L10n.tr("Breaks & Deductions", locale: locale)) {
            LabeledContent(L10n.tr("Total Unpaid Break", locale: locale)) {
                Text("\(breakdown.breakBreakdown.totalUnpaidBreakMinutes)m")
            }
            if breakdown.breakBreakdown.autoAppliedBreakSeconds > 0 {
                LabeledContent(L10n.tr("Auto-Deducted Break", locale: locale)) {
                    Text("\(Int((breakdown.breakBreakdown.autoAppliedBreakSeconds / 60.0).rounded()))m")
                        .foregroundStyle(ThemeColors.statusBreak)
                }
            }
            ForEach(shift.sortedBreaks) { br in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(br.label.isEmpty ? L10n.tr("Break", locale: locale) : br.label)
                            .font(AppTypography.cardTitle)
                        let brStart = PayrollFormatting.formattedDate(br.startedAt, dateStyle: .none, timeStyle: .short, locale: locale)
                        let brEnd = br.endedAt.map { PayrollFormatting.formattedDate($0, dateStyle: .none, timeStyle: .short, locale: locale) } ?? L10n.tr("Active", locale: locale)
                        Text("\(brStart) – \(brEnd)")
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                    Text(br.isPaid ? L10n.tr("Paid", locale: locale) : L10n.tr("Unpaid", locale: locale))
                        .font(AppTypography.badge)
                        .foregroundStyle(br.isPaid ? ThemeColors.statusActive : ThemeColors.statusBreak)
                }
            }
        }

        Section(L10n.tr("Earnings Breakdown", locale: locale)) {
            LabeledContent(L10n.tr("Regular (%@)", locale: locale, arguments: [PayrollFormatting.decimalHours(breakdown.regularHours, locale: locale)])) {
                Text(PayrollFormatting.currency(breakdown.regularPay, currencyCode: currencyCode, locale: locale))
            }
            if breakdown.overtime15Hours > 0 {
                LabeledContent(L10n.tr("Overtime (%@)", locale: locale, arguments: [PayrollFormatting.decimalHours(breakdown.overtime15Hours, locale: locale)])) {
                    Text(PayrollFormatting.currency(breakdown.overtimePay, currencyCode: currencyCode, locale: locale))
                        .foregroundStyle(ThemeColors.statusBreak)
                }
            }
            if breakdown.doubleTime20Hours > 0 {
                LabeledContent(L10n.tr("Double Time (%@)", locale: locale, arguments: [PayrollFormatting.decimalHours(breakdown.doubleTime20Hours, locale: locale)])) {
                    Text(PayrollFormatting.currency(breakdown.doubleTimePay, currencyCode: currencyCode, locale: locale))
                        .foregroundStyle(ThemeColors.statusDanger)
                }
            }
            if breakdown.tipsAmount > 0 {
                LabeledContent(L10n.tr("Tips", locale: locale)) {
                    Text(PayrollFormatting.currency(breakdown.tipsAmount, currencyCode: currencyCode, locale: locale))
                }
            }
            if breakdown.bonusAmount > 0 {
                LabeledContent(L10n.tr("Bonus", locale: locale)) {
                    Text(PayrollFormatting.currency(breakdown.bonusAmount, currencyCode: currencyCode, locale: locale))
                }
            }
            if breakdown.stipendAmount > 0 {
                LabeledContent(L10n.tr("Daily Stipend", locale: locale)) {
                    Text(PayrollFormatting.currency(breakdown.stipendAmount, currencyCode: currencyCode, locale: locale))
                }
            }
            LabeledContent(L10n.tr("Gross Pay", locale: locale)) {
                Text(PayrollFormatting.currency(breakdown.grossPay, currencyCode: currencyCode, locale: locale))
                    .fontWeight(.bold)
                    .foregroundStyle(ThemeColors.statusActive)
            }
            if storeManager.canUseTaxEstimator() {
                LabeledContent(L10n.tr("Est. After-Tax Net", locale: locale)) {
                    Text(PayrollFormatting.currency(breakdown.estimatedNetPay, currencyCode: currencyCode, locale: locale))
                        .fontWeight(.semibold)
                }
            }
        }

        if !shift.notes.isEmpty || !shift.tagsCSV.isEmpty {
            Section(L10n.tr("Notes & Tags", locale: locale)) {
                if !shift.tagsCSV.isEmpty {
                    LabeledContent(L10n.tr("Tags", locale: locale)) {
                        Text(shift.tagsCSV)
                    }
                }
                if !shift.notes.isEmpty {
                    Text(shift.notes)
                        .font(AppTypography.body)
                }
            }
        }

        Section {
            Button {
                exportShiftPDF()
            } label: {
                Label(L10n.tr("Export Shift PDF", locale: locale), systemImage: "doc.richtext")
            }

            Button(L10n.tr("Delete Shift", locale: locale), role: .destructive) {
                showDeleteConfirm = true
            }
        }
    }

    @MainActor
    private func exportShiftPDF() {
        guard !shift.isDeleted else { return }
        guard storeManager.canExportReports() else {
            let appRouter = router
            dismiss()
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                appRouter.presentPaywallSafely()
            }
            return
        }
        guard let job = resolvedJob else { return }
        cleanupTempShareFile()
        let summary = PayrollCalculator.calculatePayroll(
            shifts: [PayrollShiftInput(from: shift)],
            job: PayrollJobConfig(from: job),
            splitOvernightAtMidnight: preferences.splitOvernightAtMidnight
        )
        do {
            shareFileURL = try PayrollExportService.writeTimesheetPDFFile(
                job: job,
                shifts: [shift],
                summary: summary,
                periodTitle: PayrollFormatting.formattedDate(shift.clockInAt, dateStyle: .medium, timeStyle: .none, locale: locale),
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
