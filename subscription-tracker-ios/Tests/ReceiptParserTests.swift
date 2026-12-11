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

    func testElevenLabsStripeReceiptMergedLinesPromoRenewal() {
        let lines = [
            "Receipt from Eleven Labs Inc.",
            "$1.10",
            "Paid on November 26, 2026 with © ) - 9707",
            "Receipt #2573-7464-1148",
            "Nov 26–Dec 26, 2026",
            "Starter (per subscription) $6.00",
            "Qty 1",
            "Subtotal $6.00",
            "Starter First Month Promo ($5.00 off) -$5.00",
            "Total excluding tax $1.00",
            "VAT - Vietnam (10%) $0.10",
            "(₫2,583)",
            "Total $1.10"
        ]

        let results = ReceiptParser.parse(lines: lines, defaultCurrency: "USD")
        XCTAssertEqual(results.count, 1)

        let candidate = results[0]
        XCTAssertEqual(candidate.matchedTemplateID, "elevenlabs")
        XCTAssertEqual(candidate.merchantName, "ElevenLabs")
        XCTAssertEqual(candidate.currencyCode, "USD")
        XCTAssertEqual(candidate.amount, Decimal(string: "6.60")!)
        XCTAssertEqual(candidate.billingCycle, .monthly)
        XCTAssertFalse(candidate.isTrial)
        XCTAssertEqual(candidate.billingPlatform, .directWeb)

        let date = try? XCTUnwrap(candidate.detectedDate)
        XCTAssertNotNil(date)
        if let date {
            let comps = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
            XCTAssertEqual(comps.year, 2026)
            XCTAssertEqual(comps.month, 12)
            XCTAssertEqual(comps.day, 26)
        }

        XCTAssertTrue(candidate.paymentMethodHint?.contains("9707") == true)
        XCTAssertTrue(candidate.notesHint?.lowercased().contains("promo") == true)
        XCTAssertTrue(candidate.notesHint?.contains("$1.10") == true)
        XCTAssertTrue(candidate.notesHint?.contains("$6.60") == true)
    }

    func testElevenLabsStripeReceiptUnmergedLinesPromoRenewal() {
        let lines = [
            "Receipt from Eleven Labs Inc.",
            "$1.10",
            "Paid on November 26, 2026 with ••",
            "- 9707",
            "Receipt #2573-7464-1148",
            "Nov 26-Dec 26, 2026",
            "Starter (per subscription)",
            "$6.00",
            "Qty 1",
            "Subtotal",
            "$6.00",
            "Starter First Month Promo ($5.00 off)",
            "-$5.00",
            "Total excluding tax",
            "$1.00",
            "VAT - Vietnam (10%)",
            "$0.10",
            "(₫2,583)",
            "Total",
            "$1.10"
        ]

        let results = ReceiptParser.parse(lines: lines, defaultCurrency: "USD")
        XCTAssertEqual(results.count, 1)

        let candidate = results[0]
        XCTAssertEqual(candidate.matchedTemplateID, "elevenlabs")
        XCTAssertEqual(candidate.merchantName, "ElevenLabs")
        XCTAssertEqual(candidate.currencyCode, "USD")
        XCTAssertEqual(candidate.amount, Decimal(string: "6.60")!)
        XCTAssertEqual(candidate.billingCycle, .monthly)

        if let date = candidate.detectedDate {
            let comps = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
            XCTAssertEqual(comps.year, 2026)
            XCTAssertEqual(comps.month, 12)
            XCTAssertEqual(comps.day, 26)
        } else {
            XCTFail("Expected Dec 26, 2026 renewal date")
        }

        XCTAssertTrue(candidate.paymentMethodHint?.contains("9707") == true)
        XCTAssertTrue(candidate.notesHint?.lowercased().contains("promo") == true)
    }

    func testSingleReceiptNonPromoHeaderMerchantAndLegalSuffixStripping() {
        let lines = [
            "Receipt from SuperCloud Labs LLC",
            "$24.00",
            "Paid on November 10, 2026 with Visa •••• 4242",
            "Receipt #9988-1122",
            "Nov 10–Dec 10, 2026",
            "Pro Plan (per subscription) $20.00",
            "Qty 1",
            "Subtotal $20.00",
            "VAT (20%) $4.00",
            "Total $24.00"
        ]

        let results = ReceiptParser.parse(lines: lines, defaultCurrency: "USD")
        XCTAssertEqual(results.count, 1)

        let candidate = results[0]
        XCTAssertNil(candidate.matchedTemplateID)
        XCTAssertEqual(candidate.merchantName, "SuperCloud Labs")
        XCTAssertEqual(candidate.currencyCode, "USD")
        XCTAssertEqual(candidate.amount, Decimal(string: "24.00")!)
        XCTAssertEqual(candidate.billingCycle, .monthly)
        XCTAssertEqual(candidate.paymentMethodHint, "Visa •••• 4242")
        XCTAssertNil(candidate.notesHint)

        if let date = candidate.detectedDate {
            let comps = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
            XCTAssertEqual(comps.year, 2026)
            XCTAssertEqual(comps.month, 12)
            XCTAssertEqual(comps.day, 10)
        } else {
            XCTFail("Expected Dec 10, 2026 renewal date")
        }
    }

    func testOCRVisualRowClusteringMergesTwoColumnRows() {
        let tokens: [ReceiptOCRService.RecognizedToken] = [
            .init(midY: 0.9106, height: 0.0244, minX: 0.1054, text: "Receipt from Eleven Labs Inc."),
            .init(midY: 0.5399, height: 0.0237, minX: 0.1054, text: "Starter (per subscription)"),
            .init(midY: 0.5420, height: 0.0280, minX: 0.8297, text: "$6.00"),
            .init(midY: 0.5041, height: 0.0219, minX: 0.1054, text: "Qty 1"),
            .init(midY: 0.0905, height: 0.0216, minX: 0.1054, text: "Total"),
            .init(midY: 0.0884, height: 0.0345, minX: 0.8297, text: "$1.10")
        ]

        let merged = ReceiptOCRService.clusterIntoVisualRows(tokens)
        XCTAssertEqual(merged, [
            "Receipt from Eleven Labs Inc.",
            "Starter (per subscription) $6.00",
            "Qty 1",
            "Total $1.10"
        ])
    }
}
