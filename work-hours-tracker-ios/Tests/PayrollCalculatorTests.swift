import XCTest
@testable import WorkHoursTracker

final class PayrollCalculatorTests: XCTestCase {
    private var utcCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func makeUTCDate(year: Int, month: Int, day: Int, hour: Int = 0, minute: Int = 0) -> Date {
        let comps = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return utcCalendar.date(from: comps)!
    }

    func testOvernightShiftSplitsCleanlyAcrossMidnightWithBreaks() {
        let job = PayrollJobConfig(
            hourlyRate: 30.0,
            overtimeMode: .dailyOnly,
            dailyOvertimeThresholdHours: 8.0,
            doubleTimeThresholdHours: 12.0,
            autoBreakEnabled: false
        )

        // 22:00 Day 1 -> 06:00 Day 2 (8h span) with 30m unpaid break from 01:00 to 01:30 on Day 2
        let clockIn = makeUTCDate(year: 2026, month: 12, day: 10, hour: 22, minute: 0)
        let clockOut = makeUTCDate(year: 2026, month: 12, day: 11, hour: 6, minute: 0)
        let breakStart = makeUTCDate(year: 2026, month: 12, day: 11, hour: 1, minute: 0)
        let breakEnd = makeUTCDate(year: 2026, month: 12, day: 11, hour: 1, minute: 30)

        let shift = PayrollShiftInput(
            clockInAt: clockIn,
            clockOutAt: clockOut,
            breaks: [PayrollBreakInput(startedAt: breakStart, endedAt: breakEnd, isPaid: false)]
        )

        let slices = PayrollCalculator.splitShiftIntoCalendarDaySlices(
            shift,
            job: job,
            splitOvernightAtMidnight: true,
            referenceDate: clockOut,
            calendar: utcCalendar
        )

        XCTAssertEqual(slices.count, 2)
        XCTAssertEqual(slices[0].netWorkedHours, 2.0, accuracy: 1e-4)
        XCTAssertEqual(slices[1].netWorkedHours, 5.5, accuracy: 1e-4)
        XCTAssertEqual(slices.reduce(0.0) { $0 + $1.netWorkedHours }, 7.5, accuracy: 1e-4)
    }

    func testAutoUnpaidBreakDeductionRespectsTriggerAndAvoidsDoubleDeduction() {
        let job = PayrollJobConfig(
            hourlyRate: 20.0,
            overtimeMode: .none,
            autoBreakEnabled: true,
            autoBreakTriggerHours: 6.0,
            autoBreakMinutes: 30
        )

        // 7h shift with no logged breaks -> automatically deducts 30m -> 6.5h paid
        let start1 = makeUTCDate(year: 2026, month: 12, day: 10, hour: 9, minute: 0)
        let end1 = makeUTCDate(year: 2026, month: 12, day: 10, hour: 16, minute: 0)
        let noBreakShift = PayrollShiftInput(clockInAt: start1, clockOutAt: end1)
        let bd1 = PayrollCalculator.breakBreakdown(for: noBreakShift, job: job, referenceDate: end1)
        XCTAssertEqual(bd1.autoAppliedBreakSeconds, 1800, accuracy: 1e-3)
        XCTAssertEqual(bd1.netWorkedHours, 6.5, accuracy: 1e-4)

        // 7h shift with 45m actual logged break -> keeps 45m (autoApplied = 0) -> 6.25h paid
        let brStart = makeUTCDate(year: 2026, month: 12, day: 10, hour: 12, minute: 0)
        let brEnd = makeUTCDate(year: 2026, month: 12, day: 10, hour: 12, minute: 45)
        let longBreakShift = PayrollShiftInput(
            clockInAt: start1,
            clockOutAt: end1,
            breaks: [PayrollBreakInput(startedAt: brStart, endedAt: brEnd, isPaid: false)]
        )
        let bd2 = PayrollCalculator.breakBreakdown(for: longBreakShift, job: job, referenceDate: end1)
        XCTAssertEqual(bd2.autoAppliedBreakSeconds, 0, accuracy: 1e-3)
        XCTAssertEqual(bd2.totalUnpaidBreakMinutes, 45)
        XCTAssertEqual(bd2.netWorkedHours, 6.25, accuracy: 1e-4)
    }

    func testCustomThursdayStartWeekdayAndBiWeeklySemiMonthlyPayPeriods() {
        // Dec 10, 2026 is a Thursday
        let thursdayDec10 = makeUTCDate(year: 2026, month: 12, day: 10, hour: 10, minute: 0)
        let wednesdayDec16 = makeUTCDate(year: 2026, month: 12, day: 16, hour: 18, minute: 0)

        let weeklyRange = PayrollCalculator.payPeriodRange(
            for: wednesdayDec16,
            frequency: .weekly,
            startWeekday: .thursday,
            anchorDate: thursdayDec10,
            calendar: utcCalendar
        )
        XCTAssertEqual(weeklyRange.start, makeUTCDate(year: 2026, month: 12, day: 10, hour: 0))
        XCTAssertEqual(weeklyRange.end, makeUTCDate(year: 2026, month: 12, day: 17, hour: 0))
        XCTAssertTrue(weeklyRange.contains(wednesdayDec16))

        let semiFirstHalf = PayrollCalculator.payPeriodRange(
            for: thursdayDec10,
            frequency: .semiMonthly,
            startWeekday: .monday,
            calendar: utcCalendar
        )
        XCTAssertEqual(semiFirstHalf.start, makeUTCDate(year: 2026, month: 12, day: 1))
        XCTAssertEqual(semiFirstHalf.end, makeUTCDate(year: 2026, month: 12, day: 16))

        let semiSecondHalf = PayrollCalculator.payPeriodRange(
            for: wednesdayDec16,
            frequency: .semiMonthly,
            startWeekday: .monday,
            calendar: utcCalendar
        )
        XCTAssertEqual(semiSecondHalf.start, makeUTCDate(year: 2026, month: 12, day: 16))
        XCTAssertEqual(semiSecondHalf.end, makeUTCDate(year: 2027, month: 1, day: 1))
    }

    func testDailyAndWeeklyOvertimeNeverDoubleCountsAndComputesStipendTipsNetPay() {
        let job = PayrollJobConfig(
            hourlyRate: 20.0,
            overtimeMode: .dailyAndWeekly,
            dailyOvertimeThresholdHours: 8.0,
            doubleTimeThresholdHours: 12.0,
            weeklyOvertimeThresholdHours: 40.0,
            overtimeMultiplier: 1.5,
            doubleTimeMultiplier: 2.0,
            dailyExpenseStipend: 20.0,
            payPeriodFrequency: .weekly,
            payPeriodStartWeekday: .monday,
            federalTaxPercent: 10.0,
            stateTaxPercent: 5.0,
            payrollTaxPercent: 5.0
        )

        // Monday-Friday: 5 days x 10h = 50h; plus Saturday 6h = 56h total
        // Daily breakdown Mon-Fri: each day has 8h Reg + 2h Daily OT -> after 5 days, weeklyReg = 40h, dailyOT = 10h
        // Saturday 6h: weekly regular cap (40h) already reached -> all 6h become weekly OT 1.5x!
        // Totals: 40h Reg ($800) + 16h OT 1.5x ($480) + 6 days * $20 stipend ($120) + $50 tips = $1450 Gross
        // Taxable gross = $800 + $480 + $50 = $1330 -> 20% tax = $266 -> Net = $1450 - $266 = $1184
        var shifts: [PayrollShiftInput] = []
        for offset in 0..<5 {
            let day = 7 + offset // Mon Dec 7 .. Fri Dec 11, 2026
            shifts.append(
                PayrollShiftInput(
                    clockInAt: makeUTCDate(year: 2026, month: 12, day: day, hour: 8),
                    clockOutAt: makeUTCDate(year: 2026, month: 12, day: day, hour: 18),
                    tipsAmount: offset == 0 ? 50.0 : 0.0
                )
            )
        }
        shifts.append(
            PayrollShiftInput(
                clockInAt: makeUTCDate(year: 2026, month: 12, day: 12, hour: 8),
                clockOutAt: makeUTCDate(year: 2026, month: 12, day: 12, hour: 14)
            )
        )

        let window = PayrollCalculator.payPeriodRange(
            for: makeUTCDate(year: 2026, month: 12, day: 7),
            frequency: .weekly,
            startWeekday: .monday,
            calendar: utcCalendar
        )

        let summary = PayrollCalculator.calculatePayroll(
            shifts: shifts,
            job: job,
            window: window,
            splitOvernightAtMidnight: true,
            calendar: utcCalendar
        )

        XCTAssertEqual(summary.totalWorkedHours, 56.0, accuracy: 1e-4)
        XCTAssertEqual(summary.regularHours, 40.0, accuracy: 1e-4)
        XCTAssertEqual(summary.overtime15Hours, 16.0, accuracy: 1e-4)
        XCTAssertEqual(summary.doubleTime20Hours, 0.0, accuracy: 1e-4)
        XCTAssertEqual(summary.workedDaysCount, 6)
        XCTAssertEqual(summary.stipendTotal, 120.0, accuracy: 1e-4)
        XCTAssertEqual(summary.grossPay, 1450.0, accuracy: 1e-4)
        XCTAssertEqual(summary.estimatedTax, 266.0, accuracy: 1e-4)
        XCTAssertEqual(summary.estimatedNetPay, 1184.0, accuracy: 1e-4)
    }

    func testSemiMonthlyMidWeekWeeklyOvertimeBoundary() {
        let job = PayrollJobConfig(
            hourlyRate: 20.0,
            overtimeMode: .weeklyOnly,
            weeklyOvertimeThresholdHours: 40.0,
            overtimeMultiplier: 1.5,
            payPeriodFrequency: .semiMonthly,
            payPeriodStartWeekday: .monday,
            federalTaxPercent: 0.0,
            stateTaxPercent: 0.0,
            payrollTaxPercent: 0.0
        )

        // Workweek Mon Dec 14 .. Fri Dec 18, 2026 straddles the Dec 15 / Dec 16 semi-monthly cutoff:
        // Mon 14 (10h) + Tue 15 (10h) fall in Dec 1-15 -> 20h weekly regular consumed.
        // Wed 16 (10h) + Thu 17 (10h) + Fri 18 (8h) fall in Dec 16-31 -> Wed+Thu complete 40h regular,
        // so all 8h on Fri Dec 18 must accrue as 1.5x weekly overtime inside the Dec 16-31 window.
        let shifts = [
            PayrollShiftInput(clockInAt: makeUTCDate(year: 2026, month: 12, day: 14, hour: 8), clockOutAt: makeUTCDate(year: 2026, month: 12, day: 14, hour: 18)),
            PayrollShiftInput(clockInAt: makeUTCDate(year: 2026, month: 12, day: 15, hour: 8), clockOutAt: makeUTCDate(year: 2026, month: 12, day: 15, hour: 18)),
            PayrollShiftInput(clockInAt: makeUTCDate(year: 2026, month: 12, day: 16, hour: 8), clockOutAt: makeUTCDate(year: 2026, month: 12, day: 16, hour: 18)),
            PayrollShiftInput(clockInAt: makeUTCDate(year: 2026, month: 12, day: 17, hour: 8), clockOutAt: makeUTCDate(year: 2026, month: 12, day: 17, hour: 18)),
            PayrollShiftInput(clockInAt: makeUTCDate(year: 2026, month: 12, day: 18, hour: 8), clockOutAt: makeUTCDate(year: 2026, month: 12, day: 18, hour: 16))
        ]

        let firstHalfWindow = PayrollCalculator.payPeriodRange(
            for: makeUTCDate(year: 2026, month: 12, day: 15),
            frequency: .semiMonthly,
            startWeekday: .monday,
            calendar: utcCalendar
        )
        let firstHalfSummary = PayrollCalculator.calculatePayroll(
            shifts: shifts,
            job: job,
            window: firstHalfWindow,
            splitOvernightAtMidnight: true,
            calendar: utcCalendar
        )
        XCTAssertEqual(firstHalfSummary.totalWorkedHours, 20.0, accuracy: 1e-4)
        XCTAssertEqual(firstHalfSummary.regularHours, 20.0, accuracy: 1e-4)
        XCTAssertEqual(firstHalfSummary.overtime15Hours, 0.0, accuracy: 1e-4)
        XCTAssertEqual(firstHalfSummary.grossPay, 400.0, accuracy: 1e-4)

        let secondHalfWindow = PayrollCalculator.payPeriodRange(
            for: makeUTCDate(year: 2026, month: 12, day: 16),
            frequency: .semiMonthly,
            startWeekday: .monday,
            calendar: utcCalendar
        )
        let secondHalfSummary = PayrollCalculator.calculatePayroll(
            shifts: shifts,
            job: job,
            window: secondHalfWindow,
            splitOvernightAtMidnight: true,
            calendar: utcCalendar
        )
        XCTAssertEqual(secondHalfSummary.totalWorkedHours, 28.0, accuracy: 1e-4)
        XCTAssertEqual(secondHalfSummary.regularHours, 20.0, accuracy: 1e-4)
        XCTAssertEqual(secondHalfSummary.overtime15Hours, 8.0, accuracy: 1e-4)
        XCTAssertEqual(secondHalfSummary.doubleTime20Hours, 0.0, accuracy: 1e-4)
        XCTAssertEqual(secondHalfSummary.grossPay, 640.0, accuracy: 1e-4)
    }
}
