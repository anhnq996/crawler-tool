import Foundation
import Observation
import SwiftData

@MainActor
@Observable
public final class TimeClockManager {
    public static let shared = TimeClockManager()

    public var activeShift: WorkShift? = nil
    public var now: Date = Date()
    public var lastErrorMessage: String? = nil

    private var tickerTask: Task<Void, Never>? = nil

    public init() {}

    public var clockState: ShiftClockState {
        guard let activeShift, !activeShift.isDeleted, !activeShift.isCompleted else { return .idle }
        return activeShift.isOnBreak ? .onBreak : .clockedIn
    }

    public var activeBreak: BreakInterval? {
        guard let activeShift, !activeShift.isDeleted else { return nil }
        return activeShift.activeBreak
    }

    public func currentWorkedSeconds(for job: JobProfile? = nil) -> TimeInterval {
        guard let shift = activeShift, !shift.isDeleted else { return 0 }
        let resolvedJob = job ?? shift.job
        let jobConfig = resolvedJob.map(PayrollJobConfig.init(from:)) ?? PayrollJobConfig()
        let input = PayrollShiftInput(from: shift)
        return PayrollCalculator.breakBreakdown(for: input, job: jobConfig, referenceDate: now).netWorkedSeconds
    }

    public func currentBreakSeconds() -> TimeInterval {
        guard let shift = activeShift, !shift.isDeleted else { return 0 }
        if let active = shift.activeBreak {
            return active.durationSeconds(at: now)
        }
        return 0
    }

    public func totalUnpaidBreakSecondsSoFar(for job: JobProfile? = nil) -> TimeInterval {
        guard let shift = activeShift, !shift.isDeleted else { return 0 }
        let resolvedJob = job ?? shift.job
        let jobConfig = resolvedJob.map(PayrollJobConfig.init(from:)) ?? PayrollJobConfig()
        let input = PayrollShiftInput(from: shift)
        return PayrollCalculator.breakBreakdown(for: input, job: jobConfig, referenceDate: now).totalUnpaidBreakSeconds
    }

    public func currentEstimatedPay(for job: JobProfile? = nil) -> Double {
        guard let shift = activeShift, !shift.isDeleted else { return 0 }
        let resolvedJob = job ?? shift.job
        let jobConfig = resolvedJob.map(PayrollJobConfig.init(from:)) ?? PayrollJobConfig()
        let rate = shift.hourlyRateOverride ?? jobConfig.hourlyRate
        let hours = currentWorkedSeconds(for: resolvedJob) / 3600.0
        return hours * rate
    }

    public func restoreActiveShift(from context: ModelContext) {
        let descriptor = FetchDescriptor<WorkShift>(
            predicate: #Predicate<WorkShift> { !$0.isCompleted },
            sortBy: [SortDescriptor(\.clockInAt, order: .reverse)]
        )
        let activeShifts = ((try? context.fetch(descriptor)) ?? []).filter { !$0.isDeleted }
        activeShift = activeShifts.first
        now = Date()
        if activeShift != nil {
            startTickerIfNeeded()
        } else {
            stopTicker()
        }
    }

    @discardableResult
    public func clockIn(
        job: JobProfile,
        in context: ModelContext,
        at timestamp: Date = Date(),
        preferences: AppPreferences = .shared
    ) -> WorkShift {
        if let existing = activeShift, !existing.isDeleted, !existing.isCompleted {
            return existing
        }

        let shift = WorkShift(
            jobID: job.id,
            clockInAt: timestamp,
            clockOutAt: nil,
            isCompleted: false,
            isDemo: false,
            job: job
        )
        context.insert(shift)
        job.shifts.append(shift)
        try? context.save()

        activeShift = shift
        now = timestamp
        preferences.selectedJobID = job.id
        startTickerIfNeeded()

        GeofenceReminderService.shared.scheduleLongShiftReminder(
            jobName: job.name,
            afterHours: preferences.longShiftReminderHours,
            enabled: preferences.clockRemindersEnabled,
            locale: preferences.effectiveLocale
        )
        return shift
    }

    @discardableResult
    public func startBreak(
        isPaid: Bool = false,
        label: String = "",
        in context: ModelContext,
        at timestamp: Date = Date(),
        locale: Locale = L10n.activeLocale
    ) -> BreakInterval? {
        guard let shift = activeShift, !shift.isDeleted, !shift.isCompleted else { return nil }
        if let existingBreak = shift.activeBreak {
            return existingBreak
        }

        let cleanLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let interval = BreakInterval(
            shiftID: shift.id,
            startedAt: max(shift.clockInAt, timestamp),
            endedAt: nil,
            isPaid: isPaid,
            label: cleanLabel.isEmpty ? L10n.tr("Meal / Rest Break", locale: locale) : cleanLabel,
            shift: shift
        )
        context.insert(interval)
        shift.breaks.append(interval)
        try? context.save()
        now = timestamp
        return interval
    }

    public func endBreak(
        in context: ModelContext,
        at timestamp: Date = Date()
    ) {
        guard let shift = activeShift, !shift.isDeleted, let openBreak = shift.activeBreak else { return }
        openBreak.endedAt = max(openBreak.startedAt, timestamp)
        try? context.save()
        now = timestamp
    }

    @discardableResult
    public func clockOut(
        tipsAmount: Double = 0.0,
        bonusAmount: Double = 0.0,
        manualUnpaidBreakMinutes: Int = 0,
        notes: String = "",
        tagsCSV: String = "",
        in context: ModelContext,
        at timestamp: Date = Date()
    ) -> WorkShift? {
        guard let shift = activeShift, !shift.isDeleted else {
            activeShift = nil
            stopTicker()
            return nil
        }
        let safeEnd = max(shift.clockInAt, timestamp)

        if let openBreak = shift.activeBreak {
            openBreak.endedAt = max(openBreak.startedAt, safeEnd)
        }

        shift.clockOutAt = safeEnd
        shift.isCompleted = true
        shift.tipsAmount = max(0.0, tipsAmount.isFinite ? tipsAmount : 0.0)
        shift.bonusAmount = max(0.0, bonusAmount.isFinite ? bonusAmount : 0.0)
        shift.manualUnpaidBreakMinutes = max(0, manualUnpaidBreakMinutes)
        shift.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        shift.tagsCSV = tagsCSV.trimmingCharacters(in: .whitespacesAndNewlines)
        try? context.save()

        activeShift = nil
        now = safeEnd
        stopTicker()
        GeofenceReminderService.shared.cancelLongShiftReminder()
        return shift
    }

    public func discardActiveShift(in context: ModelContext) {
        guard let shift = activeShift else { return }
        if !shift.isDeleted {
            context.delete(shift)
            try? context.save()
        }
        activeShift = nil
        stopTicker()
        GeofenceReminderService.shared.cancelLongShiftReminder()
    }

    private func startTickerIfNeeded() {
        guard tickerTask == nil else { return }
        tickerTask = Task { @MainActor [weak self] in
            defer { self?.tickerTask = nil }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self, let shift = self.activeShift, !shift.isDeleted, !shift.isCompleted else { break }
                self.now = Date()
            }
        }
    }

    private func stopTicker() {
        tickerTask?.cancel()
        tickerTask = nil
    }
}
