import XCTest
@testable import BabyTracker

final class WHOGrowthCalculatorTests: XCTestCase {
    func testWHOMedianPercentilesMatchReferenceValues() {
        // 3-month-old girl median weight ~5.846 kg -> ~P50
        let pWeightGirl = WHOGrowthCalculator.percentile(
            value: 5.8458,
            metric: .weightKg,
            sex: .girl,
            ageMonths: 3.0
        )
        XCTAssertEqual(pWeightGirl, 50.0, accuracy: 1.0)

        // 6-month-old boy median length ~67.62 cm -> ~P50
        let pLengthBoy = WHOGrowthCalculator.percentile(
            value: 67.6236,
            metric: .lengthCm,
            sex: .boy,
            ageMonths: 6.0
        )
        XCTAssertEqual(pLengthBoy, 50.0, accuracy: 1.0)

        // Monotonic ordering across low -> median -> high measurements
        let pLow = WHOGrowthCalculator.percentile(value: 4.5, metric: .weightKg, sex: .boy, ageMonths: 3.0)
        let pMid = WHOGrowthCalculator.percentile(value: 6.4, metric: .weightKg, sex: .boy, ageMonths: 3.0)
        let pHigh = WHOGrowthCalculator.percentile(value: 8.2, metric: .weightKg, sex: .boy, ageMonths: 3.0)
        XCTAssertLessThan(pLow, pMid)
        XCTAssertLessThan(pMid, pHigh)
        XCTAssertGreaterThan(pHigh, 90.0)
    }

    func testWakeWindowsAndDailyDiaperExpectationsScaleByAge() {
        let newbornWindow = WHOGrowthCalculator.wakeWindowMinutes(ageDays: 10)
        let infantWindow = WHOGrowthCalculator.wakeWindowMinutes(ageDays: 90)
        let toddlerWindow = WHOGrowthCalculator.wakeWindowMinutes(ageDays: 400)

        XCTAssertEqual(newbornWindow.min, 45)
        XCTAssertEqual(newbornWindow.max, 60)
        XCTAssertLessThan(newbornWindow.max, infantWindow.max)
        XCTAssertLessThan(infantWindow.max, toddlerWindow.max)

        let day0 = WHOGrowthCalculator.expectedDailyDiapers(ageDays: 0)
        let day10 = WHOGrowthCalculator.expectedDailyDiapers(ageDays: 10)
        XCTAssertEqual(day0.minWet, 1)
        XCTAssertEqual(day10.minWet, 6)
    }

    func testDailySummarySplitsOvernightSleepAtDayBoundary() {
        let calendar = Calendar(identifier: .gregorian)
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 6
        comps.day = 15
        comps.hour = 22
        comps.minute = 0
        let sleepStart = calendar.date(from: comps)!
        // 10h overnight sleep: 2h on June 15, 8h on June 16
        let sleepEnd = sleepStart.addingTimeInterval(10 * 3600)
        let session = SleepSession(startedAt: sleepStart, endedAt: sleepEnd, sleepType: .night, durationSeconds: 36_000)

        let june16 = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: sleepStart))!
        let summaryJune15 = WHOGrowthCalculator.dailySummary(feedings: [], sleeps: [session], diapers: [], pumpings: [], on: sleepStart, calendar: calendar)
        let summaryJune16 = WHOGrowthCalculator.dailySummary(feedings: [], sleeps: [session], diapers: [], pumpings: [], on: june16, calendar: calendar)

        XCTAssertEqual(summaryJune15.nightSleepSeconds, 2 * 3600)
        XCTAssertEqual(summaryJune16.nightSleepSeconds, 8 * 3600)
    }

    func testDailySummaryUsesEffectiveDurationWhenSleepWasPaused() {
        let calendar = Calendar(identifier: .gregorian)
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 6
        comps.day = 15
        comps.hour = 13
        comps.minute = 0
        let sleepStart = calendar.date(from: comps)!
        // 80m wall-clock window with 20m paused gap -> 60m (3600s) actual sleep
        let sleepEnd = sleepStart.addingTimeInterval(80 * 60)
        let session = SleepSession(startedAt: sleepStart, endedAt: sleepEnd, sleepType: .nap, durationSeconds: 3_600)

        let summary = WHOGrowthCalculator.dailySummary(feedings: [], sleeps: [session], diapers: [], pumpings: [], on: sleepStart, calendar: calendar)
        XCTAssertEqual(summary.napSeconds, 3_600)
        XCTAssertEqual(summary.totalSleepSeconds, 3_600)
    }
}
