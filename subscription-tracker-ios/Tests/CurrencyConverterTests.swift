import XCTest
@testable import SubscriptionTracker

final class CurrencyConverterTests: XCTestCase {
    func testAllSupportedCurrenciesHaveBundledRates() {
        XCTAssertGreaterThanOrEqual(CurrencyConverter.supportedCurrencies.count, 32)
        for info in CurrencyConverter.supportedCurrencies {
            XCTAssertNotNil(
                CurrencyConverter.bundledRatesPerUSD[info.code],
                "Missing bundled FX rate for \(info.code)"
            )
        }
    }

    func testIdentityAndCrossCurrencyConversion() {
        let converter = CurrencyConverter.shared

        XCTAssertEqual(converter.convert(Decimal(string: "19.99")!, from: "USD", to: "USD"), Decimal(string: "19.99")!)

        // USD -> EUR (bundled 0.92)
        let eur = converter.convert(Decimal(100), from: "USD", to: "EUR")
        XCTAssertEqual(eur, Decimal(92))

        // USD -> JPY (zero decimal, bundled 152.00)
        let jpy = converter.convert(Decimal(string: "9.99")!, from: "USD", to: "JPY")
        XCTAssertEqual(jpy, Decimal(1518))

        // USD -> VND (zero decimal, bundled 25400.00)
        let vnd = converter.convert(Decimal(10), from: "USD", to: "VND")
        XCTAssertEqual(vnd, Decimal(254_000))
    }

    func testManualFXOverrides() {
        let converter = CurrencyConverter.shared
        let overrides: [String: Decimal] = [
            "EUR": Decimal(string: "0.80")!,
            "JPY": Decimal(160)
        ]

        let converted = converter.convert(Decimal(100), from: "USD", to: "EUR", overrides: overrides)
        XCTAssertEqual(converted, Decimal(80))

        // EUR -> JPY with overrides: 100 EUR = 125 USD = 20,000 JPY
        let cross = converter.convert(Decimal(100), from: "EUR", to: "JPY", overrides: overrides)
        XCTAssertEqual(cross, Decimal(20_000))
    }

    func testZeroDecimalFormattingRules() {
        XCTAssertTrue(CurrencyFormatting.isZeroDecimalDisplay("JPY"))
        XCTAssertTrue(CurrencyFormatting.isZeroDecimalDisplay("KRW"))
        XCTAssertTrue(CurrencyFormatting.isZeroDecimalDisplay("VND"))
        XCTAssertTrue(CurrencyFormatting.isZeroDecimalDisplay("IDR"))
        XCTAssertTrue(CurrencyFormatting.isZeroDecimalDisplay("TWD"))
        XCTAssertFalse(CurrencyFormatting.isZeroDecimalDisplay("USD"))
        XCTAssertFalse(CurrencyFormatting.isZeroDecimalDisplay("EUR"))

        let jpyFormatted = CurrencyFormatting.format(Decimal(1200), currencyCode: "JPY", locale: Locale(identifier: "en_US"))
        XCTAssertTrue(jpyFormatted.contains("1,200"))
        XCTAssertFalse(jpyFormatted.contains(".00"))

        let usdFormatted = CurrencyFormatting.format(Decimal(string: "14.99")!, currencyCode: "USD", locale: Locale(identifier: "en_US"))
        XCTAssertTrue(usdFormatted.contains("14.99"))
    }

    func testHasConversionDetection() {
        let converter = CurrencyConverter.shared
        let usdItem = SubscriptionItem(name: "Netflix", amount: Decimal(15), currencyCode: "USD", status: .active)
        let eurItem = SubscriptionItem(name: "1Password", amount: Decimal(35), currencyCode: "EUR", status: .active)
        let canceledJpy = SubscriptionItem(name: "U-NEXT", amount: Decimal(2189), currencyCode: "JPY", status: .canceled)

        XCTAssertFalse(converter.hasConversion(items: [usdItem, canceledJpy], baseCurrency: "USD"))
        XCTAssertTrue(converter.hasConversion(items: [usdItem, eurItem], baseCurrency: "USD"))
    }
}
