import Foundation

public enum CurrencyFormatting {
    public static let zeroDecimalInputCurrencies: Set<String> = [
        "JPY", "KRW", "VND", "CLP", "ISK", "HUF", "TWD", "IDR"
    ]

    public static let zeroDecimalDisplayCurrencies: Set<String> = [
        "JPY", "KRW", "VND", "CLP", "ISK", "HUF", "TWD", "IDR"
    ]

    public static func isZeroDecimalDisplay(_ code: String) -> Bool {
        zeroDecimalDisplayCurrencies.contains(code.uppercased())
    }

    public static func isZeroDecimalInput(_ code: String) -> Bool {
        zeroDecimalInputCurrencies.contains(code.uppercased())
    }

    public static func fractionDigits(for code: String) -> Int {
        isZeroDecimalDisplay(code) ? 0 : 2
    }

    public static func format(
        _ amount: Decimal,
        currencyCode: String,
        locale: Locale = L10n.activeLocale
    ) -> String {
        let code = currencyCode.uppercased()
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        formatter.locale = locale

        let digits = fractionDigits(for: code)
        formatter.minimumFractionDigits = digits
        formatter.maximumFractionDigits = digits

        if let explicitSymbol = explicitSymbolOverrides[code] {
            formatter.currencySymbol = explicitSymbol
        }

        let number = NSDecimalNumber(decimal: rounded(amount, scale: digits))
        if let formatted = formatter.string(from: number) {
            return formatted
        }
        return "\(symbol(for: code, locale: locale))\(number.stringValue)"
    }

    public static func symbol(for currencyCode: String, locale: Locale = L10n.activeLocale) -> String {
        let code = currencyCode.uppercased()
        if let override = explicitSymbolOverrides[code] {
            return override
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        formatter.locale = locale
        return formatter.currencySymbol ?? code
    }

    public static func rounded(_ amount: Decimal, scale: Int) -> Decimal {
        var value = amount
        var result = Decimal()
        NSDecimalRound(&result, &value, scale, .plain)
        return result
    }

    private static let explicitSymbolOverrides: [String: String] = [
        "VND": "₫",
        "JPY": "¥",
        "KRW": "₩",
        "TWD": "NT$",
        "THB": "฿",
        "IDR": "Rp",
        "PLN": "zł",
        "CZK": "Kč",
        "TRY": "₺",
        "INR": "₹",
        "PHP": "₱",
        "MYR": "RM",
        "BRL": "R$",
        "CHF": "CHF",
        "SEK": "kr",
        "NOK": "kr",
        "DKK": "kr"
    ]
}
