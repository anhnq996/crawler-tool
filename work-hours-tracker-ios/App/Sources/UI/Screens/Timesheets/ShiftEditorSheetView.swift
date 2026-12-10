import SwiftData
import SwiftUI

public struct ShiftEditorSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(SLStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\JobProfile.createdAt, order: .forward)])
    private var allJobs: [JobProfile]

    public let existingShift: WorkShift?

    @State private var selectedJobID: UUID? = nil
    @State private var clockInAt: Date = Date().addingTimeInterval(-8 * 3600)
    @State private var clockOutAt: Date = Date()
    @State private var manualBreakMinutes: Int = 30
    @State private var tipsAmount: Double = 0.0
    @State private var bonusAmount: Double = 0.0
    @State private var useRateOverride: Bool = false
    @State private var customHourlyRate: Double = AppConstants.defaultHourlyRate
    @State private var tagsCSV: String = ""
    @State private var notes: String = ""
    @State private var didInitialize = false

    public init(existingShift: WorkShift? = nil) {
        self.existingShift = existingShift
    }

    private var activeJobs: [JobProfile] {
        allJobs.filter { !$0.isArchived }
    }

    private var selectedJob: JobProfile? {
        if let selectedJobID, let match = activeJobs.first(where: { $0.id == selectedJobID }) {
            return match
        }
        if let prefID = preferences.selectedJobID, let match = activeJobs.first(where: { $0.id == prefID }) {
            return match
        }
        return activeJobs.first
    }

    private var previewBreakdown: ShiftPayBreakdown? {
        guard let job = selectedJob else { return nil }
        let safeOut = max(clockInAt, clockOutAt)
        let config = PayrollJobConfig(from: job)
        let input = PayrollShiftInput(
            id: existingShift?.id ?? UUID(),
            jobID: job.id,
            clockInAt: clockInAt,
            clockOutAt: safeOut,
            tipsAmount: max(0, tipsAmount),
            bonusAmount: max(0, bonusAmount),
            hourlyRateOverride: useRateOverride ? max(0, customHourlyRate) : nil,
            manualUnpaidBreakMinutes: max(0, manualBreakMinutes),
            breaks: existingShift?.sortedBreaks.map(PayrollBreakInput.init(from:)) ?? []
        )
        return PayrollCalculator.singleShiftBreakdown(
            input,
            job: config,
            splitOvernightAtMidnight: preferences.splitOvernightAtMidnight,
            referenceDate: safeOut
        )
    }

    public var body: some View {
        NavigationStack {
            Form {
                if !activeJobs.isEmpty {
                    Section(L10n.tr("Job & Schedule", locale: locale)) {
                        Picker(L10n.tr("Job Profile", locale: locale), selection: Binding(
                            get: { selectedJob?.id ?? activeJobs.first?.id ?? UUID() },
                            set: { selectedJobID = $0 }
                        )) {
                            ForEach(activeJobs) { job in
                                Text(job.name).tag(job.id)
                            }
                        }

                        DatePicker(
                            L10n.tr("Clock In", locale: locale),
                            selection: $clockInAt,
                            displayedComponents: [.date, .hourAndMinute]
                        )

                        DatePicker(
                            L10n.tr("Clock Out", locale: locale),
                            selection: $clockOutAt,
                            in: clockInAt...,
                            displayedComponents: [.date, .hourAndMinute]
                        )

                        Stepper(
                            L10n.tr("Unpaid Break: %lld min", locale: locale, arguments: [manualBreakMinutes]),
                            value: $manualBreakMinutes,
                            in: 0...240,
                            step: 5
                        )
                    }

                    Section(L10n.tr("Pay & Adjustments", locale: locale)) {
                        Toggle(L10n.tr("Custom Rate for This Shift", locale: locale), isOn: $useRateOverride)
                        if useRateOverride {
                            HStack {
                                Text(L10n.tr("Override Rate", locale: locale))
                                Spacer()
                                TextField("24.00", value: $customHourlyRate, format: .number.precision(.fractionLength(0...2)))
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .frame(width: 110)
                            }
                        }

                        HStack {
                            Text(L10n.tr("Tips", locale: locale))
                            Spacer()
                            TextField("0.00", value: $tipsAmount, format: .number.precision(.fractionLength(0...2)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 110)
                        }

                        HStack {
                            Text(L10n.tr("Bonus / Differential", locale: locale))
                            Spacer()
                            TextField("0.00", value: $bonusAmount, format: .number.precision(.fractionLength(0...2)))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 110)
                        }
                    }

                    Section(L10n.tr("Tags & Notes", locale: locale)) {
                        TextField(L10n.tr("Tags (comma separated)", locale: locale), text: $tagsCSV)
                        TextField(L10n.tr("Shift notes...", locale: locale), text: $notes, axis: .vertical)
                            .lineLimit(2...4)
                    }

                    if let preview = previewBreakdown, let job = selectedJob {
                        Section(L10n.tr("Preview", locale: locale)) {
                            LabeledContent(L10n.tr("Worked Hours", locale: locale)) {
                                Text(PayrollFormatting.durationHM(seconds: preview.breakBreakdown.netWorkedSeconds))
                                    .fontWeight(.semibold)
                            }
                            LabeledContent(L10n.tr("Gross Pay", locale: locale)) {
                                Text(PayrollFormatting.currency(preview.grossPay, currencyCode: job.currencyCode, locale: locale))
                                    .fontWeight(.bold)
                                    .foregroundStyle(ThemeColors.statusActive)
                            }
                        }
                    }
                } else {
                    Text(L10n.tr("Create a job profile before adding shifts.", locale: locale))
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }
            .navigationTitle(existingShift == nil ? L10n.tr("Add Manual Shift", locale: locale) : L10n.tr("Edit Shift", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Save", locale: locale)) {
                        saveShift()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(selectedJob == nil || clockOutAt < clockInAt)
                }
            }
            .onAppear {
                guard !didInitialize else { return }
                didInitialize = true
                if let shift = existingShift {
                    selectedJobID = shift.job?.id ?? shift.jobID
                    clockInAt = shift.clockInAt
                    clockOutAt = shift.clockOutAt ?? Date()
                    manualBreakMinutes = shift.manualUnpaidBreakMinutes
                    tipsAmount = shift.tipsAmount
                    bonusAmount = shift.bonusAmount
                    if let override = shift.hourlyRateOverride {
                        useRateOverride = true
                        customHourlyRate = override
                    } else {
                        customHourlyRate = shift.job?.hourlyRate ?? AppConstants.defaultHourlyRate
                    }
                    tagsCSV = shift.tagsCSV
                    notes = shift.notes
                } else if let job = selectedJob {
                    selectedJobID = job.id
                    customHourlyRate = job.hourlyRate
                    manualBreakMinutes = job.autoBreakEnabled ? job.autoBreakMinutes : 0
                }
            }
        }
    }

    @MainActor
    private func saveShift() {
        guard let job = selectedJob else { return }
        let safeOut = max(clockInAt, clockOutAt)

        if let shift = existingShift {
            shift.job = job
            shift.jobID = job.id
            shift.clockInAt = clockInAt
            shift.clockOutAt = safeOut
            shift.isCompleted = true
            shift.manualUnpaidBreakMinutes = max(0, manualBreakMinutes)
            shift.tipsAmount = max(0, tipsAmount)
            shift.bonusAmount = max(0, bonusAmount)
            shift.hourlyRateOverride = useRateOverride ? max(0, customHourlyRate) : nil
            shift.tagsCSV = tagsCSV.trimmingCharacters(in: .whitespacesAndNewlines)
            shift.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            let newShift = WorkShift(
                jobID: job.id,
                clockInAt: clockInAt,
                clockOutAt: safeOut,
                isCompleted: true,
                tipsAmount: max(0, tipsAmount),
                bonusAmount: max(0, bonusAmount),
                hourlyRateOverride: useRateOverride ? max(0, customHourlyRate) : nil,
                manualUnpaidBreakMinutes: max(0, manualBreakMinutes),
                notes: notes,
                tagsCSV: tagsCSV,
                isDemo: false,
                job: job
            )
            modelContext.insert(newShift)
            job.shifts.append(newShift)
        }

        try? modelContext.save()
        SLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }
}
