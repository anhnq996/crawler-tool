import Foundation

public struct PayPeriodWindow: Equatable, Hashable, Sendable {
    public let frequency: PayPeriodFrequency
    public let start: Date
    public let end: Date

    public init(frequency: PayPeriodFrequency, start: Date, end: Date) {
        self.frequency = frequency
        self.start = start
        self.end = end >= start ? end : start
    }

    public var inclusiveDisplayEnd: Date {
        max(start, end.addingTimeInterval(-1))
    }

    public func contains(_ date: Date) -> Bool {
        date >= start && date < end
    }

    public func formattedRange(locale: Locale = L10n.activeLocale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return "\(formatter.string(from: start)) – \(formatter.string(from: inclusiveDisplayEnd))"
    }
}

public struct PayrollBreakInput: Equatable, Hashable, Sendable {
    public let id: UUID
    public let startedAt: Date
    public let endedAt: Date?
    public let isPaid: Bool

    public init(id: UUID = UUID(), startedAt: Date, endedAt: Date?, isPaid: Bool = false) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.isPaid = isPaid
    }

    public init(from model: BreakInterval) {
        self.id = model.id
        self.startedAt = model.startedAt
        self.endedAt = model.endedAt
        self.isPaid = model.isPaid
    }
}

public struct PayrollJobConfig: Equatable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let employerName: String
    public let currencyCode: String
    public let hourlyRate: Double
    public let overtimeMode: OvertimeRuleMode
    public let dailyOvertimeThresholdHours: Double
    public let doubleTimeThresholdHours: Double
    public let weeklyOvertimeThresholdHours: Double
    public let overtimeMultiplier: Double
    public let doubleTimeMultiplier: Double
    public let autoBreakEnabled: Bool
    public let autoBreakTriggerHours: Double
    public let autoBreakMinutes: Int
    public let dailyExpenseStipend: Double
    public let payPeriodFrequency: PayPeriodFrequency
    public let payPeriodStartWeekday: PeriodStartWeekday
    public let payPeriodAnchorDate: Date
    public let federalTaxPercent: Double
    public let stateTaxPercent: Double
    public let payrollTaxPercent: Double

    public init(
        id: UUID = UUID(),
        name: String = "Primary Job",
        employerName: String = "",
        currencyCode: String = "USD",
        hourlyRate: Double = AppConstants.defaultHourlyRate,
        overtimeMode: OvertimeRuleMode = .dailyAndWeekly,
        dailyOvertimeThresholdHours: Double = AppConstants.defaultDailyOTThresholdHours,
        doubleTimeThresholdHours: Double = AppConstants.defaultDoubleTimeThresholdHours,
        weeklyOvertimeThresholdHours: Double = AppConstants.defaultWeeklyOTThresholdHours,
        overtimeMultiplier: Double = AppConstants.defaultOTMultiplier,
        doubleTimeMultiplier: Double = AppConstants.defaultDoubleTimeMultiplier,
        autoBreakEnabled: Bool = false,
        autoBreakTriggerHours: Double = AppConstants.defaultAutoBreakTriggerHours,
        autoBreakMinutes: Int = AppConstants.defaultAutoBreakMinutes,
        dailyExpenseStipend: Double = 0.0,
        payPeriodFrequency: PayPeriodFrequency = .biWeekly,
        payPeriodStartWeekday: PeriodStartWeekday = .monday,
        payPeriodAnchorDate: Date = Date(),
        federalTaxPercent: Double = AppConstants.defaultFederalTaxPercent,
        stateTaxPercent: Double = AppConstants.defaultStateTaxPercent,
        payrollTaxPercent: Double = AppConstants.defaultPayrollTaxPercent
    ) {
        self.id = id
        self.name = name
        self.employerName = employerName
        self.currencyCode = currencyCode
        let safeRate = hourlyRate.isFinite ? hourlyRate : AppConstants.defaultHourlyRate
        let safeDailyOT = dailyOvertimeThresholdHours.isFinite ? dailyOvertimeThresholdHours : AppConstants.defaultDailyOTThresholdHours
        let safeDoubleOT = doubleTimeThresholdHours.isFinite ? doubleTimeThresholdHours : AppConstants.defaultDoubleTimeThresholdHours
        let safeWeeklyOT = weeklyOvertimeThresholdHours.isFinite ? weeklyOvertimeThresholdHours : AppConstants.defaultWeeklyOTThresholdHours
        let safeOTMult = overtimeMultiplier.isFinite ? overtimeMultiplier : AppConstants.defaultOTMultiplier
        let safeDTMult = doubleTimeMultiplier.isFinite ? doubleTimeMultiplier : AppConstants.defaultDoubleTimeMultiplier
        let safeTrigger = autoBreakTriggerHours.isFinite ? autoBreakTriggerHours : AppConstants.defaultAutoBreakTriggerHours
        let safeStipend = dailyExpenseStipend.isFinite ? dailyExpenseStipend : 0.0
        let safeFed = federalTaxPercent.isFinite ? federalTaxPercent : AppConstants.defaultFederalTaxPercent
        let safeState = stateTaxPercent.isFinite ? stateTaxPercent : AppConstants.defaultStateTaxPercent
        let safePayroll = payrollTaxPercent.isFinite ? payrollTaxPercent : AppConstants.defaultPayrollTaxPercent

        self.hourlyRate = max(0, safeRate)
        self.overtimeMode = overtimeMode
        self.dailyOvertimeThresholdHours = max(1.0, safeDailyOT)
        self.doubleTimeThresholdHours = max(self.dailyOvertimeThresholdHours, safeDoubleOT)
        self.weeklyOvertimeThresholdHours = max(1.0, safeWeeklyOT)
        self.overtimeMultiplier = max(1.0, safeOTMult)
        self.doubleTimeMultiplier = max(self.overtimeMultiplier, safeDTMult)
        self.autoBreakEnabled = autoBreakEnabled
        self.autoBreakTriggerHours = max(1.0, safeTrigger)
        self.autoBreakMinutes = max(0, autoBreakMinutes)
        self.dailyExpenseStipend = max(0.0, safeStipend)
        self.payPeriodFrequency = payPeriodFrequency
        self.payPeriodStartWeekday = payPeriodStartWeekday
        self.payPeriodAnchorDate = payPeriodAnchorDate
        self.federalTaxPercent = max(0.0, safeFed)
        self.stateTaxPercent = max(0.0, safeState)
        self.payrollTaxPercent = max(0.0, safePayroll)
    }

    public init(from job: JobProfile) {
        self.init(
            id: job.id,
            name: job.name,
            employerName: job.employerName,
            currencyCode: job.currencyCode,
            hourlyRate: job.hourlyRate,
            overtimeMode: job.overtimeMode,
            dailyOvertimeThresholdHours: job.dailyOvertimeThresholdHours,
            doubleTimeThresholdHours: job.doubleTimeThresholdHours,
            weeklyOvertimeThresholdHours: job.weeklyOvertimeThresholdHours,
            overtimeMultiplier: job.overtimeMultiplier,
            doubleTimeMultiplier: job.doubleTimeMultiplier,
            autoBreakEnabled: job.autoBreakEnabled,
            autoBreakTriggerHours: job.autoBreakTriggerHours,
            autoBreakMinutes: job.autoBreakMinutes,
            dailyExpenseStipend: job.dailyExpenseStipend,
            payPeriodFrequency: job.payPeriodFrequency,
            payPeriodStartWeekday: job.payPeriodStartWeekday,
            payPeriodAnchorDate: job.payPeriodAnchorDate,
            federalTaxPercent: job.federalTaxPercent,
            stateTaxPercent: job.stateTaxPercent,
            payrollTaxPercent: job.payrollTaxPercent
        )
    }

    public var totalTaxPercent: Double {
        min(AppConstants.maxTotalTaxPercent, max(0.0, federalTaxPercent + stateTaxPercent + payrollTaxPercent))
    }
}

public struct PayrollShiftInput: Equatable, Hashable, Sendable {
    public let id: UUID
    public let jobID: UUID
    public let clockInAt: Date
    public let clockOutAt: Date?
    public let tipsAmount: Double
    public let bonusAmount: Double
    public let hourlyRateOverride: Double?
    public let manualUnpaidBreakMinutes: Int
    public let breaks: [PayrollBreakInput]

    public init(
        id: UUID = UUID(),
        jobID: UUID = UUID(),
        clockInAt: Date,
        clockOutAt: Date?,
        tipsAmount: Double = 0.0,
        bonusAmount: Double = 0.0,
        hourlyRateOverride: Double? = nil,
        manualUnpaidBreakMinutes: Int = 0,
        breaks: [PayrollBreakInput] = []
    ) {
        self.id = id
        self.jobID = jobID
        self.clockInAt = clockInAt
        self.clockOutAt = clockOutAt
        self.tipsAmount = max(0.0, tipsAmount)
        self.bonusAmount = max(0.0, bonusAmount)
        self.hourlyRateOverride = hourlyRateOverride.map { max(0.0, $0) }
        self.manualUnpaidBreakMinutes = max(0, manualUnpaidBreakMinutes)
        self.breaks = breaks
    }

    public init(from shift: WorkShift) {
        self.init(
            id: shift.id,
            jobID: shift.job?.id ?? shift.jobID,
            clockInAt: shift.clockInAt,
            clockOutAt: shift.clockOutAt,
            tipsAmount: shift.tipsAmount,
            bonusAmount: shift.bonusAmount,
            hourlyRateOverride: shift.hourlyRateOverride,
            manualUnpaidBreakMinutes: shift.manualUnpaidBreakMinutes,
            breaks: shift.sortedBreaks.map(PayrollBreakInput.init(from:))
        )
    }
}

public struct ShiftBreakBreakdown: Equatable, Hashable, Sendable {
    public let grossSpanSeconds: TimeInterval
    public let loggedUnpaidBreakSeconds: TimeInterval
    public let manualUnpaidBreakSeconds: TimeInterval
    public let autoAppliedBreakSeconds: TimeInterval
    public let totalUnpaidBreakSeconds: TimeInterval
    public let netWorkedSeconds: TimeInterval

    public var totalUnpaidBreakMinutes: Int {
        Int((totalUnpaidBreakSeconds / 60.0).rounded())
    }

    public var netWorkedHours: Double {
        netWorkedSeconds / 3600.0
    }
}

public struct ShiftPayBreakdown: Equatable, Hashable, Sendable {
    public let shiftID: UUID
    public let effectiveRate: Double
    public let breakBreakdown: ShiftBreakBreakdown
    public let regularHours: Double
    public let overtime15Hours: Double
    public let doubleTime20Hours: Double
    public let regularPay: Double
    public let overtimePay: Double
    public let doubleTimePay: Double
    public let tipsAmount: Double
    public let bonusAmount: Double
    public let stipendAmount: Double
    public let grossPay: Double
    public let estimatedTax: Double
    public let estimatedNetPay: Double

    public var totalWorkedHours: Double {
        regularHours + overtime15Hours + doubleTime20Hours
    }

    public var totalOvertimeHours: Double {
        overtime15Hours + doubleTime20Hours
    }
}

public struct DailyHoursBucket: Identifiable, Equatable, Hashable, Sendable {
    public let dayStart: Date
    public let regularHours: Double
    public let overtime15Hours: Double
    public let doubleTime20Hours: Double
    public let grossPay: Double

    public var id: Date { dayStart }

    public var totalHours: Double {
        regularHours + overtime15Hours + doubleTime20Hours
    }
}

public struct PeriodPayrollSummary: Equatable, Hashable, Sendable {
    public let window: PayPeriodWindow?
    public let totalWorkedSeconds: TimeInterval
    public let totalUnpaidBreakSeconds: TimeInterval
    public let regularHours: Double
    public let overtime15Hours: Double
    public let doubleTime20Hours: Double
    public let regularPay: Double
    public let overtimePay: Double
    public let doubleTimePay: Double
    public let tipsTotal: Double
    public let bonusTotal: Double
    public let stipendTotal: Double
    public let workedDaysCount: Int
    public let grossPay: Double
    public let estimatedTax: Double
    public let estimatedNetPay: Double
    public let shiftBreakdownsByID: [UUID: ShiftPayBreakdown]
    public let dailyBuckets: [DailyHoursBucket]

    public var totalWorkedHours: Double {
        totalWorkedSeconds / 3600.0
    }

    public var totalOvertimeHours: Double {
        overtime15Hours + doubleTime20Hours
    }
}

public struct DaySlice: Equatable, Hashable, Sendable {
    public let shiftID: UUID
    public let dayStart: Date
    public let sliceStart: Date
    public let sliceEnd: Date
    public let netWorkedSeconds: TimeInterval

    public var netWorkedHours: Double {
        netWorkedSeconds / 3600.0
    }
}

public enum PayrollCalculator {
    // MARK: - Break & Overnight Slice Calculations

    public static func breakBreakdown(
        for shift: PayrollShiftInput,
        job: PayrollJobConfig,
        referenceDate: Date = Date()
    ) -> ShiftBreakBreakdown {
        let effectiveEnd = max(shift.clockInAt, shift.clockOutAt ?? referenceDate)
        let grossSpanSeconds = max(0.0, effectiveEnd.timeIntervalSince(shift.clockInAt))

        let unpaidIntervals = mergedIntervals(
            shift.breaks
                .filter { !$0.isPaid }
                .compactMap { item -> (start: Date, end: Date)? in
                    let s = max(shift.clockInAt, item.startedAt)
                    let e = min(effectiveEnd, item.endedAt ?? referenceDate)
                    return e > s ? (s, e) : nil
                }
        )

        let loggedUnpaid = unpaidIntervals.reduce(0.0) { $0 + $1.end.timeIntervalSince($1.start) }
        let manualUnpaid = TimeInterval(max(0, shift.manualUnpaidBreakMinutes) * 60)
        let explicitUnpaid = min(grossSpanSeconds, loggedUnpaid + manualUnpaid)

        var autoApplied: TimeInterval = 0.0
        if job.autoBreakEnabled,
           grossSpanSeconds >= job.autoBreakTriggerHours * 3600.0,
           job.autoBreakMinutes > 0 {
            let targetAutoSeconds = TimeInterval(job.autoBreakMinutes * 60)
            if targetAutoSeconds > explicitUnpaid {
                autoApplied = min(grossSpanSeconds - explicitUnpaid, targetAutoSeconds - explicitUnpaid)
            }
        }

        let totalUnpaid = min(grossSpanSeconds, explicitUnpaid + autoApplied)
        let netWorked = max(0.0, grossSpanSeconds - totalUnpaid)

        return ShiftBreakBreakdown(
            grossSpanSeconds: grossSpanSeconds,
            loggedUnpaidBreakSeconds: loggedUnpaid,
            manualUnpaidBreakSeconds: manualUnpaid,
            autoAppliedBreakSeconds: autoApplied,
            totalUnpaidBreakSeconds: totalUnpaid,
            netWorkedSeconds: netWorked
        )
    }

    public static func splitShiftIntoCalendarDaySlices(
        _ shift: PayrollShiftInput,
        job: PayrollJobConfig,
        splitOvernightAtMidnight: Bool = true,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> [DaySlice] {
        let breakdown = breakBreakdown(for: shift, job: job, referenceDate: referenceDate)
        let effectiveEnd = max(shift.clockInAt, shift.clockOutAt ?? referenceDate)
        let startDay = calendar.startOfDay(for: shift.clockInAt)

        guard effectiveEnd > shift.clockInAt else {
            return [
                DaySlice(
                    shiftID: shift.id,
                    dayStart: startDay,
                    sliceStart: shift.clockInAt,
                    sliceEnd: effectiveEnd,
                    netWorkedSeconds: 0.0
                )
            ]
        }

        if !splitOvernightAtMidnight {
            return [
                DaySlice(
                    shiftID: shift.id,
                    dayStart: startDay,
                    sliceStart: shift.clockInAt,
                    sliceEnd: effectiveEnd,
                    netWorkedSeconds: breakdown.netWorkedSeconds
                )
            ]
        }

        let mergedUnpaid = mergedIntervals(
            shift.breaks
                .filter { !$0.isPaid }
                .compactMap { item -> (start: Date, end: Date)? in
                    let s = max(shift.clockInAt, item.startedAt)
                    let e = min(effectiveEnd, item.endedAt ?? referenceDate)
                    return e > s ? (s, e) : nil
                }
        )

        var rawSlices: [(dayStart: Date, start: Date, end: Date, afterLoggedSeconds: TimeInterval)] = []
        var cursor = shift.clockInAt

        while cursor < effectiveEnd {
            let dayStart = calendar.startOfDay(for: cursor)
            let nextMidnight = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? effectiveEnd
            let sliceEnd = min(effectiveEnd, nextMidnight)

            let sliceSpan = sliceEnd.timeIntervalSince(cursor)
            let sliceLoggedUnpaid = mergedUnpaid.reduce(0.0) { partial, interval in
                let overlapStart = max(cursor, interval.start)
                let overlapEnd = min(sliceEnd, interval.end)
                return partial + max(0.0, overlapEnd.timeIntervalSince(overlapStart))
            }
            let afterLogged = max(0.0, sliceSpan - sliceLoggedUnpaid)
            rawSlices.append((dayStart, cursor, sliceEnd, afterLogged))

            if sliceEnd <= cursor { break }
            cursor = sliceEnd
        }

        let totalAfterLogged = rawSlices.reduce(0.0) { $0 + $1.afterLoggedSeconds }
        let unattributedBreak = max(0.0, breakdown.totalUnpaidBreakSeconds - breakdown.loggedUnpaidBreakSeconds)

        return rawSlices.map { slice in
            let proportionalExtraBreak: TimeInterval
            if totalAfterLogged > 0 {
                proportionalExtraBreak = unattributedBreak * (slice.afterLoggedSeconds / totalAfterLogged)
            } else {
                proportionalExtraBreak = 0.0
            }
            let netSlice = max(0.0, slice.afterLoggedSeconds - proportionalExtraBreak)
            return DaySlice(
                shiftID: shift.id,
                dayStart: slice.dayStart,
                sliceStart: slice.start,
                sliceEnd: slice.end,
                netWorkedSeconds: netSlice
            )
        }
    }

    // MARK: - Pay Period & Workweek Windows

    public static func startOfWorkWeek(
        for date: Date,
        startWeekday: PeriodStartWeekday,
        calendar: Calendar = .current
    ) -> Date {
        let dayStart = calendar.startOfDay(for: date)
        let currentWeekday = calendar.component(.weekday, from: dayStart)
        let deltaDays = (currentWeekday - startWeekday.rawValue + 7) % 7
        return calendar.date(byAdding: .day, value: -deltaDays, to: dayStart) ?? dayStart
    }

    public static func payPeriodRange(
        for date: Date,
        frequency: PayPeriodFrequency,
        startWeekday: PeriodStartWeekday,
        anchorDate: Date = Date(),
        calendar: Calendar = .current
    ) -> PayPeriodWindow {
        switch frequency {
        case .weekly:
            let start = startOfWorkWeek(for: date, startWeekday: startWeekday, calendar: calendar)
            let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start.addingTimeInterval(7 * 86_400)
            return PayPeriodWindow(frequency: .weekly, start: start, end: end)

        case .biWeekly:
            let anchorWeekStart = startOfWorkWeek(for: anchorDate, startWeekday: startWeekday, calendar: calendar)
            let targetWeekStart = startOfWorkWeek(for: date, startWeekday: startWeekday, calendar: calendar)
            let daysBetween = calendar.dateComponents([.day], from: anchorWeekStart, to: targetWeekStart).day ?? 0
            let periodIndex = Int(floor(Double(daysBetween) / 14.0))
            let start = calendar.date(byAdding: .day, value: periodIndex * 14, to: anchorWeekStart) ?? targetWeekStart
            let end = calendar.date(byAdding: .day, value: 14, to: start) ?? start.addingTimeInterval(14 * 86_400)
            return PayPeriodWindow(frequency: .biWeekly, start: start, end: end)

        case .semiMonthly:
            let comps = calendar.dateComponents([.year, .month, .day], from: date)
            let year = comps.year ?? 2026
            let month = comps.month ?? 1
            let day = comps.day ?? 1

            let monthStart = calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? calendar.startOfDay(for: date)
            let midMonth = calendar.date(from: DateComponents(year: year, month: month, day: 16)) ?? monthStart
            let nextMonthStart = calendar.date(byAdding: .month, value: 1, to: monthStart) ?? midMonth

            if day <= 15 {
                return PayPeriodWindow(frequency: .semiMonthly, start: monthStart, end: midMonth)
            } else {
                return PayPeriodWindow(frequency: .semiMonthly, start: midMonth, end: nextMonthStart)
            }

        case .monthly:
            let comps = calendar.dateComponents([.year, .month], from: date)
            let monthStart = calendar.date(from: DateComponents(year: comps.year, month: comps.month, day: 1)) ?? calendar.startOfDay(for: date)
            let nextMonthStart = calendar.date(byAdding: .month, value: 1, to: monthStart) ?? monthStart.addingTimeInterval(30 * 86_400)
            return PayPeriodWindow(frequency: .monthly, start: monthStart, end: nextMonthStart)
        }
    }

    public static func shiftPayPeriod(
        from current: PayPeriodWindow,
        step: Int,
        startWeekday: PeriodStartWeekday,
        anchorDate: Date,
        calendar: Calendar = .current
    ) -> PayPeriodWindow {
        guard step != 0 else { return current }
        switch current.frequency {
        case .weekly:
            let targetDate = calendar.date(byAdding: .day, value: step * 7, to: current.start) ?? current.start
            return payPeriodRange(for: targetDate, frequency: .weekly, startWeekday: startWeekday, anchorDate: anchorDate, calendar: calendar)
        case .biWeekly:
            let targetDate = calendar.date(byAdding: .day, value: step * 14, to: current.start) ?? current.start
            return payPeriodRange(for: targetDate, frequency: .biWeekly, startWeekday: startWeekday, anchorDate: anchorDate, calendar: calendar)
        case .semiMonthly:
            var cursor = current
            let direction = step > 0 ? 1 : -1
            for _ in 0..<abs(step) {
                let probe = direction > 0
                    ? cursor.end.addingTimeInterval(3600)
                    : cursor.start.addingTimeInterval(-3600)
                cursor = payPeriodRange(for: probe, frequency: .semiMonthly, startWeekday: startWeekday, anchorDate: anchorDate, calendar: calendar)
            }
            return cursor
        case .monthly:
            let targetDate = calendar.date(byAdding: .month, value: step, to: current.start) ?? current.start
            return payPeriodRange(for: targetDate, frequency: .monthly, startWeekday: startWeekday, anchorDate: anchorDate, calendar: calendar)
        }
    }

    // MARK: - Full Overtime & Payroll Aggregation

    public static func calculatePayroll(
        shifts: [PayrollShiftInput],
        job: PayrollJobConfig,
        window: PayPeriodWindow? = nil,
        splitOvernightAtMidnight: Bool = true,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> PeriodPayrollSummary {
        let sortedShifts = shifts.sorted { $0.clockInAt < $1.clockInAt }
        var shiftBreaks: [UUID: ShiftBreakBreakdown] = [:]
        var allSlices: [(slice: DaySlice, inWindow: Bool)] = []

        for shift in sortedShifts {
            let fullBreak = breakBreakdown(for: shift, job: job, referenceDate: referenceDate)
            shiftBreaks[shift.id] = fullBreak
            let slices = splitShiftIntoCalendarDaySlices(
                shift,
                job: job,
                splitOvernightAtMidnight: splitOvernightAtMidnight,
                referenceDate: referenceDate,
                calendar: calendar
            )
            for slice in slices {
                let inWindow = window.map { $0.contains(slice.dayStart) || $0.contains(slice.sliceStart) } ?? true
                allSlices.append((slice, inWindow))
            }
        }

        // Accumulate worked hours chronologically across full workweeks so mid-week pay period boundaries
        // (e.g. Semi-Monthly or Monthly) preserve accurate weekly >40h overtime without double-counting.
        var slicesByWeek: [Date: [(slice: DaySlice, inWindow: Bool)]] = [:]
        for item in allSlices {
            let weekStart = startOfWorkWeek(for: item.slice.dayStart, startWeekday: job.payPeriodStartWeekday, calendar: calendar)
            slicesByWeek[weekStart, default: []].append(item)
        }

        var shiftHoursAcc: [UUID: (reg: Double, ot15: Double, dt20: Double, workedSec: TimeInterval)] = [:]
        var dailyHoursAcc: [Date: (reg: Double, ot15: Double, dt20: Double)] = [:]
        var distinctWorkedDays = Set<Date>()

        for weekStart in slicesByWeek.keys.sorted() {
            let weekSlices = slicesByWeek[weekStart] ?? []
            var slicesByDay: [Date: [(slice: DaySlice, inWindow: Bool)]] = [:]
            for item in weekSlices {
                slicesByDay[item.slice.dayStart, default: []].append(item)
            }

            var weeklyRegularConsumed = 0.0

            for dayStart in slicesByDay.keys.sorted() {
                let dayItems = (slicesByDay[dayStart] ?? []).sorted { $0.slice.sliceStart < $1.slice.sliceStart }
                let dayHours = dayItems.reduce(0.0) { $0 + $1.slice.netWorkedHours }
                let dayHasWindowSlice = dayItems.contains(where: \.inWindow)
                if dayHasWindowSlice && dayHours > 0.0001 {
                    distinctWorkedDays.insert(dayStart)
                }

                let dayReg: Double
                let dayOT15: Double
                let dayDT20: Double

                switch job.overtimeMode {
                case .none:
                    dayReg = dayHours
                    dayOT15 = 0.0
                    dayDT20 = 0.0

                case .dailyOnly:
                    dayReg = min(dayHours, job.dailyOvertimeThresholdHours)
                    dayOT15 = max(0.0, min(dayHours, job.doubleTimeThresholdHours) - job.dailyOvertimeThresholdHours)
                    dayDT20 = max(0.0, dayHours - job.doubleTimeThresholdHours)

                case .weeklyOnly:
                    let remainingWeekReg = max(0.0, job.weeklyOvertimeThresholdHours - weeklyRegularConsumed)
                    dayReg = min(dayHours, remainingWeekReg)
                    dayOT15 = max(0.0, dayHours - dayReg)
                    dayDT20 = 0.0
                    weeklyRegularConsumed += dayReg

                case .dailyAndWeekly:
                    let candReg = min(dayHours, job.dailyOvertimeThresholdHours)
                    let dailyOT = max(0.0, min(dayHours, job.doubleTimeThresholdHours) - job.dailyOvertimeThresholdHours)
                    let dailyDT = max(0.0, dayHours - job.doubleTimeThresholdHours)

                    let remainingWeekReg = max(0.0, job.weeklyOvertimeThresholdHours - weeklyRegularConsumed)
                    dayReg = min(candReg, remainingWeekReg)
                    let weeklyExcessFromReg = max(0.0, candReg - dayReg)
                    dayOT15 = dailyOT + weeklyExcessFromReg
                    dayDT20 = dailyDT
                    weeklyRegularConsumed += dayReg
                }

                // Allocate day's (reg, ot15, dt20) chronologically across slices on that day.
                var remReg = dayReg
                var remOT = dayOT15
                var remDT = dayDT20
                var windowDayReg = 0.0
                var windowDayOT15 = 0.0
                var windowDayDT20 = 0.0

                for item in dayItems {
                    let slice = item.slice
                    var remSlice = slice.netWorkedHours
                    let takeReg = min(remSlice, remReg)
                    remReg -= takeReg
                    remSlice -= takeReg

                    let takeOT = min(remSlice, remOT)
                    remOT -= takeOT
                    remSlice -= takeOT

                    let takeDT = min(remSlice, remDT)
                    remDT -= takeDT

                    guard item.inWindow else { continue }

                    windowDayReg += takeReg
                    windowDayOT15 += takeOT
                    windowDayDT20 += takeDT

                    var existing = shiftHoursAcc[slice.shiftID] ?? (0, 0, 0, 0)
                    existing.reg += takeReg
                    existing.ot15 += takeOT
                    existing.dt20 += takeDT
                    existing.workedSec += slice.netWorkedSeconds
                    shiftHoursAcc[slice.shiftID] = existing
                }

                if dayHasWindowSlice {
                    dailyHoursAcc[dayStart] = (windowDayReg, windowDayOT15, windowDayDT20)
                }
            }
        }

        // Build per-shift breakdowns for shifts with slices in the requested window
        let windowSlices = allSlices.filter(\.inWindow).map(\.slice)
        let includedShiftIDs = Set(windowSlices.map(\.shiftID))
        var shiftBreakdownsByID: [UUID: ShiftPayBreakdown] = [:]
        var shiftFirstDay: [UUID: Date] = [:]
        for slice in windowSlices {
            if let existing = shiftFirstDay[slice.shiftID] {
                shiftFirstDay[slice.shiftID] = min(existing, slice.dayStart)
            } else {
                shiftFirstDay[slice.shiftID] = slice.dayStart
            }
        }

        // Allocate daily expense stipend once per distinct worked calendar day to the first shift on that day
        var stipendByShiftID: [UUID: Double] = [:]
        if job.dailyExpenseStipend > 0 {
            for dayStart in distinctWorkedDays.sorted() {
                if let firstSlice = windowSlices
                    .filter({ $0.dayStart == dayStart && $0.netWorkedSeconds > 0 })
                    .sorted(by: { $0.sliceStart < $1.sliceStart })
                    .first {
                    stipendByShiftID[firstSlice.shiftID, default: 0.0] += job.dailyExpenseStipend
                }
            }
        }

        var totalWorkedSeconds: TimeInterval = 0
        var totalUnpaidBreakSeconds: TimeInterval = 0
        var totalRegHours = 0.0
        var totalOT15Hours = 0.0
        var totalDT20Hours = 0.0
        var totalRegPay = 0.0
        var totalOTPay = 0.0
        var totalDTPay = 0.0
        var totalTips = 0.0
        var totalBonus = 0.0
        var totalStipend = 0.0
        var totalGross = 0.0
        var totalTax = 0.0
        var totalNet = 0.0
        var dailyPayAcc: [Date: Double] = [:]

        let taxFactor = job.totalTaxPercent / 100.0

        for shift in sortedShifts where includedShiftIDs.contains(shift.id) {
            let hours = shiftHoursAcc[shift.id] ?? (0, 0, 0, 0)
            let fullBreak = shiftBreaks[shift.id] ?? breakBreakdown(for: shift, job: job, referenceDate: referenceDate)
            let sliceBreakPortion: ShiftBreakBreakdown
            if abs(hours.workedSec - fullBreak.netWorkedSeconds) < 1.0 {
                sliceBreakPortion = fullBreak
            } else {
                sliceBreakPortion = ShiftBreakBreakdown(
                    grossSpanSeconds: hours.workedSec + fullBreak.totalUnpaidBreakSeconds,
                    loggedUnpaidBreakSeconds: fullBreak.loggedUnpaidBreakSeconds,
                    manualUnpaidBreakSeconds: fullBreak.manualUnpaidBreakSeconds,
                    autoAppliedBreakSeconds: fullBreak.autoAppliedBreakSeconds,
                    totalUnpaidBreakSeconds: fullBreak.totalUnpaidBreakSeconds,
                    netWorkedSeconds: hours.workedSec
                )
            }

            let rate = shift.hourlyRateOverride ?? job.hourlyRate
            let regPay = hours.reg * rate
            let otPay = hours.ot15 * rate * job.overtimeMultiplier
            let dtPay = hours.dt20 * rate * job.doubleTimeMultiplier

            let shiftWithinWindow = window == nil || window!.contains(shift.clockInAt)
            let tips = shiftWithinWindow ? shift.tipsAmount : 0.0
            let bonus = shiftWithinWindow ? shift.bonusAmount : 0.0
            let stipend = stipendByShiftID[shift.id] ?? 0.0

            let taxableGross = regPay + otPay + dtPay + tips + bonus
            let tax = taxableGross * taxFactor
            let gross = taxableGross + stipend
            let net = gross - tax

            let breakdown = ShiftPayBreakdown(
                shiftID: shift.id,
                effectiveRate: rate,
                breakBreakdown: sliceBreakPortion,
                regularHours: hours.reg,
                overtime15Hours: hours.ot15,
                doubleTime20Hours: hours.dt20,
                regularPay: regPay,
                overtimePay: otPay,
                doubleTimePay: dtPay,
                tipsAmount: tips,
                bonusAmount: bonus,
                stipendAmount: stipend,
                grossPay: gross,
                estimatedTax: tax,
                estimatedNetPay: net
            )
            shiftBreakdownsByID[shift.id] = breakdown

            totalWorkedSeconds += hours.workedSec
            if shiftWithinWindow {
                totalUnpaidBreakSeconds += fullBreak.totalUnpaidBreakSeconds
            }
            totalRegHours += hours.reg
            totalOT15Hours += hours.ot15
            totalDT20Hours += hours.dt20
            totalRegPay += regPay
            totalOTPay += otPay
            totalDTPay += dtPay
            totalTips += tips
            totalBonus += bonus
            totalStipend += stipend
            totalGross += gross
            totalTax += tax
            totalNet += net

            if let day = shiftFirstDay[shift.id] {
                dailyPayAcc[day, default: 0.0] += gross
            }
        }

        let dailyBuckets = dailyHoursAcc.keys.sorted().map { dayStart in
            let d = dailyHoursAcc[dayStart] ?? (0, 0, 0)
            return DailyHoursBucket(
                dayStart: dayStart,
                regularHours: d.reg,
                overtime15Hours: d.ot15,
                doubleTime20Hours: d.dt20,
                grossPay: dailyPayAcc[dayStart] ?? 0.0
            )
        }

        return PeriodPayrollSummary(
            window: window,
            totalWorkedSeconds: totalWorkedSeconds,
            totalUnpaidBreakSeconds: totalUnpaidBreakSeconds,
            regularHours: totalRegHours,
            overtime15Hours: totalOT15Hours,
            doubleTime20Hours: totalDT20Hours,
            regularPay: totalRegPay,
            overtimePay: totalOTPay,
            doubleTimePay: totalDTPay,
            tipsTotal: totalTips,
            bonusTotal: totalBonus,
            stipendTotal: totalStipend,
            workedDaysCount: distinctWorkedDays.count,
            grossPay: totalGross,
            estimatedTax: totalTax,
            estimatedNetPay: totalNet,
            shiftBreakdownsByID: shiftBreakdownsByID,
            dailyBuckets: dailyBuckets
        )
    }

    public static func singleShiftBreakdown(
        _ shift: PayrollShiftInput,
        job: PayrollJobConfig,
        splitOvernightAtMidnight: Bool = true,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> ShiftPayBreakdown {
        let summary = calculatePayroll(
            shifts: [shift],
            job: job,
            window: nil,
            splitOvernightAtMidnight: splitOvernightAtMidnight,
            referenceDate: referenceDate,
            calendar: calendar
        )
        return summary.shiftBreakdownsByID[shift.id] ?? ShiftPayBreakdown(
            shiftID: shift.id,
            effectiveRate: shift.hourlyRateOverride ?? job.hourlyRate,
            breakBreakdown: breakBreakdown(for: shift, job: job, referenceDate: referenceDate),
            regularHours: 0,
            overtime15Hours: 0,
            doubleTime20Hours: 0,
            regularPay: 0,
            overtimePay: 0,
            doubleTimePay: 0,
            tipsAmount: shift.tipsAmount,
            bonusAmount: shift.bonusAmount,
            stipendAmount: 0,
            grossPay: shift.tipsAmount + shift.bonusAmount,
            estimatedTax: 0,
            estimatedNetPay: shift.tipsAmount + shift.bonusAmount
        )
    }

    // MARK: - Private Interval Merger

    private static func mergedIntervals(_ intervals: [(start: Date, end: Date)]) -> [(start: Date, end: Date)] {
        guard !intervals.isEmpty else { return [] }
        let sorted = intervals.sorted { $0.start < $1.start }
        var result: [(start: Date, end: Date)] = [sorted[0]]
        for item in sorted.dropFirst() {
            let lastIndex = result.count - 1
            if item.start <= result[lastIndex].end {
                if item.end > result[lastIndex].end {
                    result[lastIndex] = (result[lastIndex].start, item.end)
                }
            } else {
                result.append(item)
            }
        }
        return result
    }
}
