import XCTest
@testable import SubscriptionTracker

final class ReceiptParserTests: XCTestCase {
    func testSingleUSReceiptParsing() {
        let lines = [
            "Netflix",
            "Standard Plan",
            "$15.49 / month",
            "Next billing date: January 15, 2027"
        ]
        let results = ReceiptParser.parse(lines: lines, defaultCurrency: "USD")
        XCTAssertEqual(results.count, 1)

        let candidate = results[0]
        XCTAssertEqual(candidate.matchedTemplateID, "netflix")
        XCTAssertEqual(candidate.merchantName, "Netflix")
        XCTAssertEqual(candidate.amount, Decimal(string: "15.49")!)
        XCTAssertEqual(candidate.currencyCode, "USD")
        XCTAssertEqual(candidate.billingCycle, .monthly)
        XCTAssertFalse(candidate.isTrial)
        XCTAssertNotNil(candidate.detectedDate)
    }

    func testEuropeanCommaDecimalReceipt() {
        let lines = [
            "Spotify Premium",
            "Facture mensuelle",
            "10,99 € / mois"
        ]
        let results = ReceiptParser.parse(lines: lines, defaultCurrency: "EUR")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].matchedTemplateID, "spotify")
        XCTAssertEqual(results[0].amount, Decimal(string: "10.99")!)
        XCTAssertEqual(results[0].currencyCode, "EUR")
        XCTAssertEqual(results[0].billingCycle, .monthly)
    }

    func testVietnameseZeroDecimalReceipt() {
        let lines = [
            "VieON VIP",
            "Gia hạn hàng tháng",
            "69.000 ₫"
        ]
        let results = ReceiptParser.parse(lines: lines, defaultCurrency: "VND")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].matchedTemplateID, "vieon-vn")
        XCTAssertEqual(results[0].amount, Decimal(69_000))
        XCTAssertEqual(results[0].currencyCode, "VND")
        XCTAssertEqual(results[0].billingCycle, .monthly)
    }

    func testJapaneseYenReceipt() {
        let lines = [
            "U-NEXT",
            "月額プラン",
            "¥2,189"
        ]
        let results = ReceiptParser.parse(lines: lines, defaultCurrency: "JPY")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].matchedTemplateID, "unext-jp")
        XCTAssertEqual(results[0].amount, Decimal(2189))
        XCTAssertEqual(results[0].currencyCode, "JPY")
    }

    func testFreeTrialDetection() {
        let lines = [
            "OPENAI *CHATGPT",
            "7-day free trial",
            "Then $20.00/mo",
            "Trial ends Dec 20, 2026"
        ]
        let results = ReceiptParser.parse(lines: lines, defaultCurrency: "USD")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].matchedTemplateID, "chatgpt-plus")
        XCTAssertTrue(results[0].isTrial)
        XCTAssertEqual(results[0].amount, Decimal(20))
    }

    func testMultiRowAppleSubscriptionsScreenshotBulkImport() {
        let lines = [
            "Subscriptions",
            "ACTIVE",
            "iCloud+",
            "200 GB Storage · $2.99/mo",
            "Renews Jan 15, 2027",
            "Perplexity Pro",
            "Free Trial · $20.00/mo",
            "Trial ends Dec 20, 2026",
            "Super Duolingo",
            "$83.99/yr",
            "Renews Feb 1, 2027",
            "INACTIVE",
            "Netflix",
            "Expired Nov 1, 2026"
        ]

        let results = ReceiptParser.parse(lines: lines, defaultCurrency: "USD")
        XCTAssertEqual(results.count, 3)

        // All rows from Apple Subscriptions screenshot auto-set appleAppStore
        XCTAssertTrue(results.allSatisfy { $0.billingPlatform == .appleAppStore })

        let ids = results.compactMap(\.matchedTemplateID)
        XCTAssertTrue(ids.contains("icloud-plus"))
        XCTAssertTrue(ids.contains("perplexity-pro"))
        XCTAssertTrue(ids.contains("duolingo"))
        // Inactive section should be ignored
        XCTAssertFalse(ids.contains("netflix"))

        let perplexity = results.first { $0.matchedTemplateID == "perplexity-pro" }
        XCTAssertEqual(perplexity?.isTrial, true)
        XCTAssertEqual(perplexity?.amount, Decimal(20))
    }

    func testCurrencyCodeWordBoundaryPreventsWordFalsePositives() {
        let audible = ReceiptParser.extractPriceAndCurrency(from: "Audible $14.95", defaultCurrency: "USD")
        XCTAssertEqual(audible?.currency, "USD")
        XCTAssertEqual(audible?.amount, Decimal(string: "14.95")!)

        let arcade = ReceiptParser.extractPriceAndCurrency(from: "Apple Arcade $6.99", defaultCurrency: "USD")
        XCTAssertEqual(arcade?.currency, "USD")
        XCTAssertEqual(arcade?.amount, Decimal(string: "6.99")!)

        let tryPro = ReceiptParser.extractPriceAndCurrency(from: "Try Pro free $9.99", defaultCurrency: "USD")
        XCTAssertEqual(tryPro?.currency, "USD")
        XCTAssertEqual(tryPro?.amount, Decimal(string: "9.99")!)

        let turkishLira = ReceiptParser.extractPriceAndCurrency(from: "199,99 TRY / month", defaultCurrency: "USD")
        XCTAssertEqual(turkishLira?.currency, "TRY")
        XCTAssertEqual(turkishLira?.amount, Decimal(string: "199.99")!)
    }

    func testShortCatalogAliasWordBoundaryGuards() {
        XCTAssertNil(ServiceCatalog.matchTemplate(forMerchantLine: "iPhone 15 Pro Max"))
        XCTAssertNil(ServiceCatalog.matchTemplate(forMerchantLine: "Maximum Storage"))
        XCTAssertEqual(ServiceCatalog.matchTemplate(forMerchantLine: "HBO Max")?.id, "max")
        XCTAssertEqual(ServiceCatalog.matchTemplate(forMerchantLine: "Max")?.id, "max")
    }
}
