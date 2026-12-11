import XCTest
@testable import BloodPressureTracker

final class BPAnalyticsTests: XCTestCase {
    func testAHACategoryClassificationBoundaries() {
        XCTAssertEqual(BPCategory.classify(systolic: 110, diastolic: 70), .normal)
        XCTAssertEqual(BPCategory.classify(systolic: 119, diastolic: 79), .normal)

        XCTAssertEqual(BPCategory.classify(systolic: 120, diastolic: 79), .elevated)
        XCTAssertEqual(BPCategory.classify(systolic: 129, diastolic: 79), .elevated)

        // Diastolic 80-89 triggers Stage 1 even when systolic < 130
        XCTAssertEqual(BPCategory.classify(systolic: 120, diastolic: 80), .stage1)
        XCTAssertEqual(BPCategory.classify(systolic: 130, diastolic: 79), .stage1)
        XCTAssertEqual(BPCategory.classify(systolic: 139, diastolic: 89), .stage1)

        XCTAssertEqual(BPCategory.classify(systolic: 140, diastolic: 85), .stage2)
        XCTAssertEqual(BPCategory.classify(systolic: 135, diastolic: 90), .stage2)
        XCTAssertEqual(BPCategory.classify(systolic: 180, diastolic: 120), .stage2)

        // AHA Crisis: strictly > 180 and/or > 120
        XCTAssertEqual(BPCategory.classify(systolic: 181, diastolic: 110), .crisis)
        XCTAssertEqual(BPCategory.classify(systolic: 160, diastolic: 121), .crisis)
        XCTAssertEqual(BPCategory.classify(systolic: 195, diastolic: 130), .crisis)

        XCTAssertTrue(BPCategory.isLowBloodPressure(systolic: 88, diastolic: 68))
        XCTAssertTrue(BPCategory.isLowBloodPressure(systolic: 105, diastolic: 58))
        XCTAssertFalse(BPCategory.isLowBloodPressure(systolic: 118, diastolic: 76))
    }

    func testReadingPhysiologicalClampingAndHemodynamics() {
        let low = BPReading(systolic: 10, diastolic: 10, pulse: 5)
        XCTAssertEqual(low.systolic, AppConstants.minSystolic)
        XCTAssertEqual(low.diastolic, AppConstants.minDiastolic)
        XCTAssertEqual(low.pulse, AppConstants.minPulse)
        XCTAssertGreaterThan(low.systolic, low.diastolic)

        let inverted = BPReading(systolic: 50, diastolic: 60)
        XCTAssertEqual(inverted.systolic, 50)
        XCTAssertEqual(inverted.diastolic, 40)
        XCTAssertGreaterThan(inverted.systolic, inverted.diastolic)

        let extreme = BPReading(systolic: 400, diastolic: 260, pulse: 500)
        XCTAssertEqual(extreme.systolic, AppConstants.maxSystolic)
        XCTAssertEqual(extreme.diastolic, AppConstants.maxDiastolic)
        XCTAssertEqual(extreme.pulse, AppConstants.maxPulse)

        let standard = BPReading(systolic: 120, diastolic: 80, pulse: 72)
        XCTAssertEqual(standard.pulsePressure, 40)
        XCTAssertEqual(standard.meanArterialPressure, 93.3333, accuracy: 0.01)
    }

    func testStrictPositiveIntegerParsing() {
        XCTAssertEqual(BPFormatting.parseStrictPositiveInt("124"), 124)
        XCTAssertEqual(BPFormatting.parseStrictPositiveInt("  78  "), 78)
        XCTAssertNil(BPFormatting.parseStrictPositiveInt(""))
        XCTAssertNil(BPFormatting.parseStrictPositiveInt("0"))
        XCTAssertNil(BPFormatting.parseStrictPositiveInt("-120"))
        XCTAssertNil(BPFormatting.parseStrictPositiveInt("120.5"))
        XCTAssertNil(BPFormatting.parseStrictPositiveInt("12a"))
    }

    func testPeriodAnalyticsMorningEveningTrendAndWidgetSnapshot() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let profileID = UUID()

        let reference = calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12, minute: 0))!
        func makeDate(daysAgo: Int, hour: Int) -> Date {
            let base = calendar.date(byAdding: .day, value: -daysAgo, to: reference)!
            return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: base)!
        }

        // Current 7-day window: avg 120/78 (morning 124/80, evening 116/76)
        let r1 = BPReading(profileID: profileID, systolic: 124, diastolic: 80, pulse: 70, measuredAt: makeDate(daysAgo: 1, hour: 8))
        let r2 = BPReading(profileID: profileID, systolic: 116, diastolic: 76, pulse: 66, measuredAt: makeDate(daysAgo: 1, hour: 20))
        // Previous 7-day window (8–14 days ago): avg 132/86
        let r3 = BPReading(profileID: profileID, systolic: 132, diastolic: 86, pulse: 74, measuredAt: makeDate(daysAgo: 10, hour: 8))
        // Older than 30 days (hidden on Free tier)
        let r4 = BPReading(profileID: profileID, systolic: 142, diastolic: 92, pulse: 78, measuredAt: makeDate(daysAgo: 45, hour: 8))

        let all = [r1, r2, r3, r4]

        let summary7d = BPAnalytics.summarize(
            readings: all,
            profileID: profileID,
            range: .sevenDays,
            referenceDate: reference,
            calendar: calendar
        )
        XCTAssertEqual(summary7d.readingsCount, 2)
        XCTAssertEqual(summary7d.overall?.roundedSystolic, 120)
        XCTAssertEqual(summary7d.overall?.roundedDiastolic, 78)
        XCTAssertEqual(summary7d.overall?.roundedPulse, 68)
        XCTAssertEqual(summary7d.morningEvening.morning?.roundedSystolic, 124)
        XCTAssertEqual(summary7d.morningEvening.evening?.roundedSystolic, 116)
        XCTAssertEqual(summary7d.morningEvening.systolicMorningSurge ?? 0, 8.0, accuracy: 0.01)

        // Trend delta compares 7d current (120/78) vs prior 7d (132/86) -> -12 / -8 (improving)
        XCTAssertNotNil(summary7d.trendDelta)
        XCTAssertEqual(summary7d.trendDelta?.systolicDelta ?? 0, -12.0, accuracy: 0.01)
        XCTAssertEqual(summary7d.trendDelta?.diastolicDelta ?? 0, -8.0, accuracy: 0.01)
        XCTAssertEqual(summary7d.trendDelta?.isImproving, true)

        // Free 30-day history gating
        let freeAccessible = BPAnalytics.accessibleReadings(from: all, isPro: false, referenceDate: reference, calendar: calendar)
        XCTAssertEqual(freeAccessible.count, 3)
        XCTAssertEqual(BPAnalytics.hiddenHistoryCount(from: all, isPro: false, referenceDate: reference, calendar: calendar), 1)
        XCTAssertEqual(BPAnalytics.hiddenHistoryCount(from: all, isPro: true, referenceDate: reference, calendar: calendar), 0)

        // Widget snapshot generation
        let snapshot = BPAnalytics.makeWidgetSnapshot(
            readings: all,
            profileName: "Me",
            isPro: true,
            referenceDate: reference,
            calendar: calendar
        )
        XCTAssertEqual(snapshot.latestReading?.systolic, 116)
        XCTAssertEqual(snapshot.latestReading?.diastolic, 76)
        XCTAssertEqual(snapshot.sevenDayAvgSystolic, 120)
        XCTAssertEqual(snapshot.sevenDayAvgDiastolic, 78)
        XCTAssertEqual(snapshot.totalReadings7d, 2)
        XCTAssertEqual(snapshot.totalReadingsAll, 4)
    }

    func testMultiReadingCuffSampleAverager() {
        XCTAssertNil(BPAnalytics.averageSamples([BPCuffSample]()))
        XCTAssertNil(BPAnalytics.averageSamples([(systolic: 80, diastolic: 120, pulse: 70)]))

        let single = BPAnalytics.averageSamples([BPCuffSample(systolic: 126, diastolic: 82, pulse: 72)])
        XCTAssertEqual(single?.systolic, 126)
        XCTAssertEqual(single?.diastolic, 82)
        XCTAssertEqual(single?.pulse, 72)

        // 3 sequential cuff readings with one missing pulse -> rounds cleanly
        let three = BPAnalytics.averageSamples([
            BPCuffSample(systolic: 125, diastolic: 81, pulse: 70),
            BPCuffSample(systolic: 121, diastolic: 79, pulse: nil),
            BPCuffSample(systolic: 119, diastolic: 77, pulse: 67)
        ])
        XCTAssertEqual(three?.systolic, 122) // 365 / 3 = 121.66 -> 122
        XCTAssertEqual(three?.diastolic, 79) // 237 / 3 = 79
        XCTAssertEqual(three?.pulse, 69) // (70 + 67) / 2 = 68.5 -> 69
    }
}
