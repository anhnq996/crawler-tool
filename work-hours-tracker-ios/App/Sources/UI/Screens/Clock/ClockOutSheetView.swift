import SwiftData
import SwiftUI

public struct ClockOutSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(SLStoreManager.self) private var storeManager
    @Environment(TimeClockManager.self) private var clockManager

    @State private var clockOutDate: Date = Date()
    @State private var tipsAmount: Double = 0.0
    @State private var bonusAmount: Double = 0.0
    @State private var extraBreakMinutes: Int = 0
    @State private var tagsText: String = ""
    @State private var notesText: String = ""
    @State private var didInitialize = false

    public init() {}

    private var activeShift: WorkShift? {
        clockManager.activeShift
    }

    private var activeJob: JobProfile? {
        activeShift?.job
    }

    private var previewBreakdown: ShiftPayBreakdown? {
        guard let shift = activeShift else { return nil }
        let jobConfig = activeJob.map(PayrollJobConfig.init(from:)) ?? PayrollJobConfig()
        let safeEnd = max(shift.clockInAt, clockOutDate)
        let input = PayrollShiftInput(
            id: shift.id,
            jobID: shift.jobID,
            clockInAt: shift.clockInAt,
            clockOutAt: safeEnd,
            tipsAmount: max(0, tipsAmount),
            bonusAmount: max(0, bonusAmount),
            hourlyRateOverride: shift.hourlyRateOverride,
            manualUnpaidBreakMinutes: max(0, extraBreakMinutes),
            breaks: shift.sortedBreaks.map { br in
                PayrollBreakInput(
                    id: br.id,
                    startedAt: br.startedAt,
                    endedAt: br.endedAt ?? safeEnd,
                    isPaid: br.isPaid
                )
            }
        )
        return PayrollCalculator.singleShiftBreakdown(
            input,
            job: jobConfig,
            splitOvernightAtMidnight: preferences.splitOvernightAtMidnight,
            referenceDate: safeEnd
        )
    }

    public var body: some View {
        NavigationStack {
            Form {
                if let shift = activeShift {
                    Section(L10n.tr("Shift Timing", locale: locale)) {
                        LabeledContent(L10n.tr("Job", locale: locale)) {
                            Text(activeJob?.name ?? L10n.tr("Primary Job", locale: locale))
                                .fontWeight(.semibold)
                        }
                        LabeledContent(L10n.tr("Clocked In", locale: locale)) {
                            Text(PayrollFormatting.formattedDate(shift.clockInAt, dateStyle: .medium, timeStyle: .short, locale: locale))
                        }
                        DatePicker(
                            L10n.tr("Clock Out Time", locale: locale),
                            selection: $clockOutDate,
                            in: shift.clockInAt...,
                            displayedComponents: [.date, .hourAndMinute]
                        )
                        Stepper(
                            L10n.tr("Additional Unpaid Break: %lld min", locale: locale, arguments: [extraBreakMinutes]),
                            value: $extraBreakMinutes,
                            in: 0...240,
                            step: 5
                        )
                    }

                    Section(L10n.tr("Tips, Bonus & Notes", locale: locale)) {
                        HStack {
                            Text(L10n.tr("Tips", locale: locale))
                            Spacer()
                            TextField("0.00", value: $tipsAmount, format: .number.precision(.fractionLength(0...2)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 110)
                        }

                        HStack {
                            Text(L10n.tr("Bonus / Adjustment", locale: locale))
                            Spacer()
                            TextField("0.00", value: $bonusAmount, format: .number.precision(.fractionLength(0...2)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 110)
                        }

                        TextField(L10n.tr("Tags (comma separated)", locale: locale), text: $tagsText)
                        TextField(L10n.tr("Shift notes...", locale: locale), text: $notesText, axis: .vertical)
                            .lineLimit(2...4)
                    }

                    if let preview = previewBreakdown {
                        let currency = activeJob?.currencyCode ?? preferences.defaultCurrencyCode
                        Section(L10n.tr("Estimated Shift Summary", locale: locale)) {
                            LabeledContent(L10n.tr("Net Worked Time", locale: locale)) {
                                Text(PayrollFormatting.durationHM(seconds: preview.breakBreakdown.netWorkedSeconds))
                                    .fontWeight(.semibold)
                            }
                            LabeledContent(L10n.tr("Unpaid Break Deducted", locale: locale)) {
                                Text("\(preview.breakBreakdown.totalUnpaidBreakMinutes)m")
                            }
                            if preview.breakBreakdown.autoAppliedBreakSeconds > 0 {
                                Text(
                                    L10n.tr(
                                        "Includes %lldm automatic unpaid break deduction.",
                                        locale: locale,
                                        arguments: [Int((preview.breakBreakdown.autoAppliedBreakSeconds / 60.0).rounded())]
                                    )
                                )
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.statusBreak)
                            }
                            LabeledContent(L10n.tr("Estimated Gross Pay", locale: locale)) {
                                Text(PayrollFormatting.currency(preview.grossPay, currencyCode: currency, locale: locale))
                                    .fontWeight(.bold)
                                    .foregroundStyle(ThemeColors.statusActive)
                            }
                        }
                    }
                } else {
                    Text(L10n.tr("No active shift is currently running.", locale: locale))
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }
            .navigationTitle(L10n.tr("Clock Out & Save", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Save Shift", locale: locale)) {
                        HapticEngine.success()
                        _ = clockManager.clockOut(
                            tipsAmount: tipsAmount,
                            bonusAmount: bonusAmount,
                            manualUnpaidBreakMinutes: extraBreakMinutes,
                            notes: notesText,
                            tagsCSV: tagsText,
                            in: modelContext,
                            at: clockOutDate
                        )
                        SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(activeShift == nil)
                }
            }
            .onAppear {
                guard !didInitialize else { return }
                didInitialize = true
                if let shift = activeShift {
                    clockOutDate = max(shift.clockInAt, Date())
                } else {
                    clockOutDate = Date()
                }
            }
        }
    }
}
