import XCTest
@testable import SubscriptionTracker

final class SubscriptionMathTests: XCTestCase {
    func testDecimalPrecisionAndBillingNormalization() {
        let usdMonthly = SubscriptionItem(
            name: "Netflix",
            amount: Decimal(string: "15.49")!,
            currencyCode: "USD",
            billingCycle: .monthly
        )
        XCTAssertEqual(usdMonthly.amount, Decimal(string: "15.49")!)
        XCTAssertEqual(usdMonthly.monthlyNormalizedAmount, Decimal(string: "15.49")!)
        XCTAssertEqual(usdMonthly.yearlyNormalizedAmount, Decimal(string: "185.88")!)

        let vndYearly = SubscriptionItem(
            name: "VieON",
            amount: Decimal(2_990_000),
            currencyCode: "VND",
            billingCycle: .yearly
        )
        XCTAssertEqual(vndYearly.amount, Decimal(2_990_000))
        XCTAssertEqual(vndYearly.yearlyNormalizedAmount, Decimal(2_990_000))

        let weekly = SubscriptionItem(
            name: "Weekly Plan",
            amount: Decimal(10),
            currencyCode: "USD",
            billingCycle: .weekly
        )
        XCTAssertEqual(weekly.yearlyNormalizedAmount, Decimal(520))

        let quarterly = SubscriptionItem(
            name: "Quarterly Plan",
            amount: Decimal(30),
            currencyCode: "USD",
            billingCycle: .quarterly
        )
        XCTAssertEqual(quarterly.monthlyNormalizedAmount, Decimal(10))
        XCTAssertEqual(quarterly.yearlyNormalizedAmount, Decimal(120))

        let semiAnnual = SubscriptionItem(
            name: "SemiAnnual Plan",
            amount: Decimal(60),
            currencyCode: "USD",
            billingCycle: .semiAnnual
        )
        XCTAssertEqual(semiAnnual.monthlyNormalizedAmount, Decimal(10))
        XCTAssertEqual(semiAnnual.yearlyNormalizedAmount, Decimal(120))
    }

    func testDeadlineAwareTrialMathForStorePlatforms() {
        let now = Date(timeIntervalSince1970: 1_796_800_000)
        let trialEnd = now.addingTimeInterval(40 * 3600) // 40 hours from now

        let appleTrial = SubscriptionItem(
            name: "Perplexity Pro",
            amount: Decimal(20),
            status: .trial,
            billingPlatform: .appleAppStore,
            nextRenewalDate: trialEnd,
            trialEndDate: trialEnd
        )
        // App Store requires 24h early cancel -> deadline is 16h from now
        XCTAssertEqual(
            appleTrial.cancelDeadlineDate.timeIntervalSince1970,
            trialEnd.addingTimeInterval(-24 * 3600).timeIntervalSince1970,
            accuracy: 0.5
        )
        XCTAssertEqual(appleTrial.hoursUntilDeadline(relativeTo: now), 16)
        XCTAssertEqual(appleTrial.urgencyLevel(relativeTo: now), .critical)

        let googleTrial = SubscriptionItem(
            name: "Google Play Trial",
            amount: Decimal(10),
            status: .trial,
            billingPlatform: .googlePlay,
            nextRenewalDate: trialEnd,
            trialEndDate: trialEnd
        )
        XCTAssertTrue(googleTrial.billingPlatform.requires24HourEarlyCancel)
        XCTAssertEqual(
            googleTrial.cancelDeadlineDate.timeIntervalSince1970,
            trialEnd.addingTimeInterval(-24 * 3600).timeIntervalSince1970,
            accuracy: 0.5
        )

        let webTrial = SubscriptionItem(
            name: "Direct Web Trial",
            amount: Decimal(10),
            status: .trial,
            billingPlatform: .directWeb,
            nextRenewalDate: trialEnd,
            trialEndDate: trialEnd
        )
        XCTAssertFalse(webTrial.billingPlatform.requires24HourEarlyCancel)
        XCTAssertEqual(webTrial.cancelDeadlineDate.timeIntervalSince1970, trialEnd.timeIntervalSince1970, accuracy: 0.5)
        XCTAssertEqual(webTrial.urgencyLevel(relativeTo: now), .warning)
    }

    func testTrialConversionAndRenewalAdvancement() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let start = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 12))!
        let trialEnd = calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 12))!
        let reference = calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 12))!

        let trialItem = SubscriptionItem(
            name: "Claude Pro",
            amount: Decimal(20),
            billingCycle: .monthly,
            status: .trial,
            startDate: start,
            nextRenewalDate: trialEnd,
            trialEndDate: trialEnd
        )

        let changed = trialItem.advanceOrConvertIfNeeded(referenceDate: reference, calendar: calendar)
        XCTAssertTrue(changed)
        XCTAssertEqual(trialItem.status, .active)
        XCTAssertEqual(trialItem.trialConvertedAt, trialEnd)
        XCTAssertGreaterThan(trialItem.nextRenewalDate, reference)
    }

    func testMarkAsCanceledRecordsAnnualSavings() {
        let item = SubscriptionItem(
            name: "Audible",
            amount: Decimal(string: "14.95")!,
            billingCycle: .monthly,
            status: .active
        )
        let cancelDate = Date(timeIntervalSince1970: 1_796_800_000)
        item.markAsCanceled(at: cancelDate)

        XCTAssertEqual(item.status, .canceled)
        XCTAssertEqual(item.canceledAt, cancelDate)
        XCTAssertEqual(item.savedAnnualAmount, Decimal(string: "179.40")!)
    }

    func testServiceCatalogCountAndRegionalSorting() {
        XCTAssertGreaterThanOrEqual(ServiceCatalog.all.count, 60)

        let jpSorted = ServiceCatalog.sortedForCurrentRegion(Locale(identifier: "ja_JP"))
        XCTAssertTrue(jpSorted.prefix(6).contains { $0.id == "unext-jp" })

        let vnSorted = ServiceCatalog.sortedForCurrentRegion(Locale(identifier: "vi_VN"))
        XCTAssertTrue(vnSorted.prefix(6).contains { $0.id == "vieon-vn" })

        let krSorted = ServiceCatalog.sortedForCurrentRegion(Locale(identifier: "ko_KR"))
        XCTAssertTrue(krSorted.prefix(6).contains { $0.id == "coupang-wow-kr" })

        let searchResults = ServiceCatalog.search("openai")
        XCTAssertEqual(searchResults.first?.id, "chatgpt-plus")
    }

    func testRevenueCatPlaceholderGuard() {
        XCTAssertTrue(AppConstants.isPlaceholderRevenueCatKey(""))
        XCTAssertTrue(AppConstants.isPlaceholderRevenueCatKey(AppConstants.revenueCatPlaceholderKey))
        XCTAssertTrue(AppConstants.isPlaceholderRevenueCatKey("appl_PLACEHOLDER_KEY"))
        XCTAssertTrue(AppConstants.isPlaceholderRevenueCatKey("$(REVENUECAT_API_KEY)"))
        XCTAssertFalse(AppConstants.isPlaceholderRevenueCatKey("appl_aBcDeFgHiJkLmNoPqRsTuVwX"))
    }

    @MainActor
    func testFallbackPricingMatchesTenDollarAnnualAndFifteenDollarLifetime() {
        let packages = RevenueCatManager.deterministicFallbackPackages()
        XCTAssertEqual(packages.count, 2)
        XCTAssertTrue(packages[0].isLifetime)
        XCTAssertEqual(packages[0].localizedPriceString, "$14.99")
        XCTAssertFalse(packages[1].isLifetime)
        XCTAssertEqual(packages[1].localizedPriceString, "$10.00")
    }

    func testNegativeAmountClampedInInitAndSameDayRenewalNotPrematurelyAdvanced() {
        let negative = SubscriptionItem(name: "Test", amount: Decimal(-25))
        XCTAssertEqual(negative.amount, 0)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 8))!
        let afternoon = calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 17))!
        let nextDay = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 1))!

        let item = SubscriptionItem(
            name: "Netflix",
            amount: Decimal(15),
            billingCycle: .monthly,
            status: .active,
            nextRenewalDate: morning
        )
        // Same calendar day should NOT prematurely jump to next month
        XCTAssertFalse(item.advanceOrConvertIfNeeded(referenceDate: afternoon, calendar: calendar))
        // Next calendar day SHOULD advance
        XCTAssertTrue(item.advanceOrConvertIfNeeded(referenceDate: nextDay, calendar: calendar))
        XCTAssertGreaterThan(item.nextRenewalDate, nextDay)
    }

    func testZeroDecimalInputMatchesDisplayCurrencies() {
        XCTAssertEqual(CurrencyFormatting.zeroDecimalInputCurrencies, CurrencyFormatting.zeroDecimalDisplayCurrencies)
        XCTAssertTrue(CurrencyFormatting.isZeroDecimalInput("HUF"))
        XCTAssertTrue(CurrencyFormatting.isZeroDecimalInput("TWD"))
        XCTAssertTrue(CurrencyFormatting.isZeroDecimalInput("IDR"))
    }
}
