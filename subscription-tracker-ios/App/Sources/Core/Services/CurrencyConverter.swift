import Foundation

public struct CurrencyInfo: Identifiable, Hashable, Sendable {
    public var id: String { code }
    public let code: String
    public let name: String
    public let symbol: String
    public let isZeroDecimal: Bool

    public init(code: String, name: String, symbol: String, isZeroDecimal: Bool) {
        self.code = code
        self.name = name
        self.symbol = symbol
        self.isZeroDecimal = isZeroDecimal
    }
}

public final class CurrencyConverter: Sendable {
    public static let shared = CurrencyConverter()
    public static let ratesAsOfDateString = "2026-12-09"

    /// Units of target currency per 1 USD (bundled offline snapshot as of 2026-12-09).
    public static let bundledRatesPerUSD: [String: Decimal] = [
        "USD": Decimal(string: "1.00")!,
        "EUR": Decimal(string: "0.92")!,
        "GBP": Decimal(string: "0.79")!,
        "JPY": Decimal(string: "152.00")!,
        "KRW": Decimal(string: "1395.00")!,
        "VND": Decimal(string: "25400.00")!,
        "CAD": Decimal(string: "1.39")!,
        "AUD": Decimal(string: "1.53")!,
        "CHF": Decimal(string: "0.88")!,
        "SEK": Decimal(string: "10.65")!,
        "NOK": Decimal(string: "10.95")!,
        "DKK": Decimal(string: "6.86")!,
        "PLN": Decimal(string: "4.02")!,
        "CZK": Decimal(string: "23.40")!,
        "TRY": Decimal(string: "34.80")!,
        "CNY": Decimal(string: "7.24")!,
        "TWD": Decimal(string: "32.30")!,
        "THB": Decimal(string: "34.50")!,
        "IDR": Decimal(string: "15850.00")!,
        "BRL": Decimal(string: "5.78")!,
        "MXN": Decimal(string: "20.10")!,
        "INR": Decimal(string: "84.40")!,
        "SGD": Decimal(string: "1.34")!,
        "HKD": Decimal(string: "7.78")!,
        "NZD": Decimal(string: "1.68")!,
        "PHP": Decimal(string: "58.20")!,
        "MYR": Decimal(string: "4.45")!,
        "HUF": Decimal(string: "380.00")!,
        "CLP": Decimal(string: "970.00")!,
        "ISK": Decimal(string: "138.00")!,
        "ZAR": Decimal(string: "18.10")!,
        "AED": Decimal(string: "3.67")!
    ]

    public static let supportedCurrencies: [CurrencyInfo] = [
        CurrencyInfo(code: "USD", name: "US Dollar", symbol: "$", isZeroDecimal: false),
        CurrencyInfo(code: "EUR", name: "Euro", symbol: "€", isZeroDecimal: false),
        CurrencyInfo(code: "GBP", name: "British Pound", symbol: "£", isZeroDecimal: false),
        CurrencyInfo(code: "JPY", name: "Japanese Yen", symbol: "¥", isZeroDecimal: true),
        CurrencyInfo(code: "KRW", name: "South Korean Won", symbol: "₩", isZeroDecimal: true),
        CurrencyInfo(code: "VND", name: "Vietnamese Dong", symbol: "₫", isZeroDecimal: true),
        CurrencyInfo(code: "CAD", name: "Canadian Dollar", symbol: "CA$", isZeroDecimal: false),
        CurrencyInfo(code: "AUD", name: "Australian Dollar", symbol: "A$", isZeroDecimal: false),
        CurrencyInfo(code: "CHF", name: "Swiss Franc", symbol: "CHF", isZeroDecimal: false),
        CurrencyInfo(code: "SEK", name: "Swedish Krona", symbol: "kr", isZeroDecimal: false),
        CurrencyInfo(code: "NOK", name: "Norwegian Krone", symbol: "kr", isZeroDecimal: false),
        CurrencyInfo(code: "DKK", name: "Danish Krone", symbol: "kr", isZeroDecimal: false),
        CurrencyInfo(code: "PLN", name: "Polish Zloty", symbol: "zł", isZeroDecimal: false),
        CurrencyInfo(code: "CZK", name: "Czech Koruna", symbol: "Kč", isZeroDecimal: false),
        CurrencyInfo(code: "TRY", name: "Turkish Lira", symbol: "₺", isZeroDecimal: false),
        CurrencyInfo(code: "CNY", name: "Chinese Yuan", symbol: "¥", isZeroDecimal: false),
        CurrencyInfo(code: "TWD", name: "New Taiwan Dollar", symbol: "NT$", isZeroDecimal: true),
        CurrencyInfo(code: "THB", name: "Thai Baht", symbol: "฿", isZeroDecimal: false),
        CurrencyInfo(code: "IDR", name: "Indonesian Rupiah", symbol: "Rp", isZeroDecimal: true),
        CurrencyInfo(code: "BRL", name: "Brazilian Real", symbol: "R$", isZeroDecimal: false),
        CurrencyInfo(code: "MXN", name: "Mexican Peso", symbol: "MX$", isZeroDecimal: false),
        CurrencyInfo(code: "INR", name: "Indian Rupee", symbol: "₹", isZeroDecimal: false),
        CurrencyInfo(code: "SGD", name: "Singapore Dollar", symbol: "S$", isZeroDecimal: false),
        CurrencyInfo(code: "HKD", name: "Hong Kong Dollar", symbol: "HK$", isZeroDecimal: false),
        CurrencyInfo(code: "NZD", name: "New Zealand Dollar", symbol: "NZ$", isZeroDecimal: false),
        CurrencyInfo(code: "PHP", name: "Philippine Peso", symbol: "₱", isZeroDecimal: false),
        CurrencyInfo(code: "MYR", name: "Malaysian Ringgit", symbol: "RM", isZeroDecimal: false),
        CurrencyInfo(code: "HUF", name: "Hungarian Forint", symbol: "Ft", isZeroDecimal: true),
        CurrencyInfo(code: "CLP", name: "Chilean Peso", symbol: "CLP$", isZeroDecimal: true),
        CurrencyInfo(code: "ISK", name: "Icelandic Króna", symbol: "kr", isZeroDecimal: true),
        CurrencyInfo(code: "ZAR", name: "South African Rand", symbol: "R", isZeroDecimal: false),
        CurrencyInfo(code: "AED", name: "UAE Dirham", symbol: "AED", isZeroDecimal: false)
    ]

    public init() {}

    public static func currencyInfo(for code: String) -> CurrencyInfo? {
        let normalized = code.uppercased()
        return supportedCurrencies.first { $0.code == normalized }
    }

    public func defaultRatePerUSD(for code: String) -> Decimal {
        Self.bundledRatesPerUSD[code.uppercased()] ?? Decimal(1)
    }

    public func rate(
        from: String,
        to: String,
        overrides: [String: Decimal] = [:]
    ) -> Decimal {
        let fromCode = from.uppercased()
        let toCode = to.uppercased()
        if fromCode == toCode {
            return Decimal(1)
        }

        let fromPerUSD = resolvedRatePerUSD(for: fromCode, overrides: overrides)
        let toPerUSD = resolvedRatePerUSD(for: toCode, overrides: overrides)
        guard fromPerUSD > 0 else { return Decimal(1) }
        return toPerUSD / fromPerUSD
    }

    public func convert(
        _ amount: Decimal,
        from: String,
        to: String,
        overrides: [String: Decimal] = [:]
    ) -> Decimal {
        let fromCode = from.uppercased()
        let toCode = to.uppercased()
        let scale = CurrencyFormatting.fractionDigits(for: toCode)
        if fromCode == toCode {
            return CurrencyFormatting.rounded(amount, scale: scale)
        }
        let fxRate = rate(from: fromCode, to: toCode, overrides: overrides)
        return CurrencyFormatting.rounded(amount * fxRate, scale: scale)
    }

    public func hasConversion(items: [SubscriptionItem], baseCurrency: String) -> Bool {
        let base = baseCurrency.uppercased()
        return items.contains { item in
            (item.status == .active || item.status == .trial)
                && item.currencyCode.uppercased() != base
        }
    }

    private func resolvedRatePerUSD(for code: String, overrides: [String: Decimal]) -> Decimal {
        if let override = overrides[code], override > 0 {
            return override
        }
        return Self.bundledRatesPerUSD[code] ?? Decimal(1)
    }
}
