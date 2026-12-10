import Foundation
import SwiftData

public enum DemoDataSeeder {
    @MainActor
    @discardableResult
    public static func seedIfNeeded(
        into context: ModelContext,
        locale: Locale = L10n.activeLocale,
        forceReset: Bool = false
    ) -> Int {
        if forceReset {
            let existingJobs = (try? context.fetch(FetchDescriptor<JobProfile>())) ?? []
            for job in existingJobs where job.isDemo && !job.isDeleted {
                context.delete(job)
            }
            let existingShifts = (try? context.fetch(FetchDescriptor<WorkShift>())) ?? []
            for shift in existingShifts where shift.isDemo && !shift.isDeleted {
                context.delete(shift)
            }
            try? context.save()
        }

        let currentJobs = (try? context.fetch(FetchDescriptor<JobProfile>())) ?? []
        if !forceReset && currentJobs.contains(where: \.isDemo) {
            return 0
        }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // Primary Demo Job: Hospital Ward RN (Daily + Weekly OT, Bi-Weekly Thu-Wed pay period, $20/day meal stipend)
        let nurseJob = JobProfile(
            name: L10n.tr("Hospital Ward RN", locale: locale),
            employerName: L10n.tr("Mercy Regional Medical", locale: locale),
            colorHex: JobColorPalette.ledgerTeal.rawValue,
            currencyCode: "USD",
            hourlyRate: 42.0,
            overtimeMode: .dailyAndWeekly,
            dailyOvertimeThresholdHours: 8.0,
            doubleTimeThresholdHours: 12.0,
            weeklyOvertimeThresholdHours: 40.0,
            overtimeMultiplier: 1.5,
            doubleTimeMultiplier: 2.0,
            autoBreakEnabled: true,
            autoBreakTriggerHours: 6.0,
            autoBreakMinutes: 30,
            dailyExpenseStipend: 15.0,
            payPeriodFrequency: .biWeekly,
            payPeriodStartWeekday: .thursday,
            payPeriodAnchorDate: calendar.date(byAdding: .day, value: -7, to: today) ?? today,
            taxPreset: .standardW2,
            federalTaxPercent: 12.0,
            stateTaxPercent: 4.5,
            payrollTaxPercent: 7.65,
            isDemo: true
        )
        context.insert(nurseJob)

        // Secondary Demo Job: Weekend Coffee Roastery (Weekly OT, Tips tracked)
        let baristaJob = JobProfile(
            name: L10n.tr("Roastery Barista", locale: locale),
            employerName: L10n.tr("Oak & Ember Coffee", locale: locale),
            colorHex: JobColorPalette.amberGold.rawValue,
            currencyCode: "USD",
            hourlyRate: 21.5,
            overtimeMode: .weeklyOnly,
            dailyOvertimeThresholdHours: 8.0,
            doubleTimeThresholdHours: 12.0,
            weeklyOvertimeThresholdHours: 40.0,
            overtimeMultiplier: 1.5,
            doubleTimeMultiplier: 2.0,
            autoBreakEnabled: false,
            autoBreakTriggerHours: 6.0,
            autoBreakMinutes: 30,
            dailyExpenseStipend: 0.0,
            payPeriodFrequency: .weekly,
            payPeriodStartWeekday: .monday,
            payPeriodAnchorDate: today,
            taxPreset: .standardW2,
            federalTaxPercent: 10.0,
            stateTaxPercent: 3.5,
            payrollTaxPercent: 7.65,
            isDemo: true
        )
        context.insert(baristaJob)

        let shiftSpecs: [(
            job: JobProfile,
            daysAgo: Int,
            startHour: Int,
            durationHours: Double,
            breakMinutes: Int,
            tips: Double,
            tags: String,
            notes: String
        )] = [
            (
                nurseJob, 6, 7, 10.5, 30, 0,
                L10n.tr("Day Shift", locale: locale),
                L10n.tr("Busy ICU coverage + 2h daily overtime.", locale: locale)
            ),
            (
                nurseJob, 5, 7, 9.0, 30, 0,
                L10n.tr("Day Shift", locale: locale),
                L10n.tr("Completed patient handoff cleanly.", locale: locale)
            ),
            (
                nurseJob, 3, 21, 10.0, 30, 0,
                L10n.tr("Overnight", locale: locale),
                L10n.tr("Overnight shift crossing midnight into next day.", locale: locale)
            ),
            (
                nurseJob, 1, 7, 12.5, 30, 0,
                L10n.tr("Double Time", locale: locale),
                L10n.tr("Extended emergency shift with daily OT and 2.0x tier.", locale: locale)
            ),
            (
                baristaJob, 4, 6, 6.5, 0, 48.50,
                L10n.tr("Morning Bar", locale: locale),
                L10n.tr("Weekend rush espresso bar + cash & card tips.", locale: locale)
            ),
            (
                baristaJob, 2, 8, 7.0, 30, 62.00,
                L10n.tr("Roast & Counter", locale: locale),
                L10n.tr("Morning roast batch and counter shift.", locale: locale)
            )
        ]

        var insertedShifts = 0
        for spec in shiftSpecs {
            let dayBase = calendar.date(byAdding: .day, value: -spec.daysAgo, to: today) ?? today
            let clockIn = calendar.date(byAdding: .hour, value: spec.startHour, to: dayBase) ?? dayBase
            let clockOut = clockIn.addingTimeInterval(spec.durationHours * 3600.0)

            let shift = WorkShift(
                jobID: spec.job.id,
                clockInAt: clockIn,
                clockOutAt: clockOut,
                isCompleted: true,
                tipsAmount: spec.tips,
                bonusAmount: 0,
                manualUnpaidBreakMinutes: 0,
                notes: spec.notes,
                tagsCSV: spec.tags,
                isDemo: true,
                job: spec.job
            )
            context.insert(shift)

            if spec.breakMinutes > 0 {
                let breakStart = clockIn.addingTimeInterval(4.0 * 3600.0)
                let breakEnd = breakStart.addingTimeInterval(TimeInterval(spec.breakMinutes * 60))
                let br = BreakInterval(
                    shiftID: shift.id,
                    startedAt: breakStart,
                    endedAt: breakEnd,
                    isPaid: false,
                    label: L10n.tr("Lunch Break", locale: locale),
                    shift: shift
                )
                context.insert(br)
                shift.breaks.append(br)
            }
            spec.job.shifts.append(shift)
            insertedShifts += 1
        }

        try? context.save()
        return insertedShifts
    }
}
