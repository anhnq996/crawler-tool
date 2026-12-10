import Foundation

public enum CurrencyFormatting {
    public static let supportedCurrencyCodes: [String] = [
        "USD", "VND", "EUR", "GBP", "JPY", "KRW", "CAD", "AUD", "SGD", "CHF", "THB", "TWD", "IDR"
    ]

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

    /// Strict decimal parser for user-entered garment prices across EN/VI/EU formats.
    /// Returns `nil` for invalid or negative inputs rather than silently converting to `0`.
    public static func parseDecimal(
        _ rawText: String,
        currencyCode: String = "USD",
        locale: Locale = L10n.activeLocale
    ) -> Decimal? {
        var cleaned = rawText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: " ", with: "")

        guard !cleaned.isEmpty else { return nil }

        // Strip known currency symbols & ISO code prefix/suffix
        let upperCode = currencyCode.uppercased()
        if cleaned.uppercased().hasPrefix(upperCode) {
            cleaned = String(cleaned.dropFirst(upperCode.count))
        } else if cleaned.uppercased().hasSuffix(upperCode) {
            cleaned = String(cleaned.dropLast(upperCode.count))
        }
        // Strip multi-character symbols before single-character symbols so "NT$"/"CA$" don't leave "NT"/"CA"
        let multiCharSymbols = ["CA$", "NT$", "A$", "S$", "R$", "CHF", "Rp", "RM", "zł", "Kč"]
        let singleCharSymbols = ["$", "€", "£", "¥", "₩", "₫", "฿", "₹", "₺", "₱"]
        for sym in multiCharSymbols + singleCharSymbols {
            cleaned = cleaned.replacingOccurrences(of: sym, with: "")
        }
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleaned.isEmpty, !cleaned.hasPrefix("-") else { return nil }

        // Only digits, dots, and commas are allowed after stripping currency symbols
        let allowed = CharacterSet(charactersIn: "0123456789.,")
        guard cleaned.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            return nil
        }

        let dotCount = cleaned.filter { $0 == "." }.count
        let commaCount = cleaned.filter { $0 == "," }.count

        let normalized: String
        if isZeroDecimalInput(upperCode) {
            // For VND/JPY/KRW etc., treat dots and commas as thousands separators when followed by 3 digits
            if dotCount > 0 && commaCount == 0 {
                let parts = cleaned.split(separator: ".", omittingEmptySubsequences: false)
                if parts.dropFirst().allSatisfy({ $0.count == 3 }) {
                    normalized = cleaned.replacingOccurrences(of: ".", with: "")
                } else {
                    return nil
                }
            } else if commaCount > 0 && dotCount == 0 {
                let parts = cleaned.split(separator: ",", omittingEmptySubsequences: false)
                if parts.dropFirst().allSatisfy({ $0.count == 3 }) {
                    normalized = cleaned.replacingOccurrences(of: ",", with: "")
                } else {
                    return nil
                }
            } else if dotCount == 0 && commaCount == 0 {
                normalized = cleaned
            } else {
                return nil
            }
        } else if dotCount > 0 && commaCount > 0 {
            guard let lastDot = cleaned.lastIndex(of: "."),
                  let lastComma = cleaned.lastIndex(of: ",") else {
                return nil
            }
            if lastDot > lastComma {
                // US/UK style: 1,299.99
                let withoutCommas = cleaned.replacingOccurrences(of: ",", with: "")
                guard withoutCommas.filter({ $0 == "." }).count == 1 else { return nil }
                normalized = withoutCommas
            } else {
                // EU/VI style: 1.299,99
                let withoutDots = cleaned.replacingOccurrences(of: ".", with: "")
                guard withoutDots.filter({ $0 == "," }).count == 1 else { return nil }
                normalized = withoutDots.replacingOccurrences(of: ",", with: ".")
            }
        } else if commaCount == 1 && dotCount == 0 {
            let parts = cleaned.split(separator: ",", omittingEmptySubsequences: false)
            if parts.count == 2 && parts[1].count == 3 && !parts[0].isEmpty && parts[0].count <= 3 {
                // Ambiguous 1,200 — interpret as thousands separator when locale grouping is comma
                let decimalSep = locale.decimalSeparator ?? "."
                if decimalSep == "," {
                    normalized = cleaned.replacingOccurrences(of: ",", with: ".")
                } else {
                    normalized = cleaned.replacingOccurrences(of: ",", with: "")
                }
            } else if parts.count == 2 && parts[1].count <= 2 {
                // 49,95 -> 49.95
                normalized = cleaned.replacingOccurrences(of: ",", with: ".")
            } else {
                return nil
            }
        } else if commaCount > 1 && dotCount == 0 {
            // Multiple commas: must be valid thousands grouping (1,200,000)
            let parts = cleaned.split(separator: ",", omittingEmptySubsequences: false)
            guard parts.dropFirst().allSatisfy({ $0.count == 3 }) else { return nil }
            normalized = cleaned.replacingOccurrences(of: ",", with: "")
        } else if dotCount > 1 && commaCount == 0 {
            // Multiple dots: must be valid thousands grouping (1.200.000)
            let parts = cleaned.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.dropFirst().allSatisfy({ $0.count == 3 }) else { return nil }
            normalized = cleaned.replacingOccurrences(of: ".", with: "")
        } else {
            normalized = cleaned
        }

        guard let decimal = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")),
              !decimal.isNaN,
              decimal >= 0 else {
            return nil
        }

        return rounded(decimal, scale: fractionDigits(for: upperCode))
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
        "SGD": "S$",
        "AUD": "A$",
        "CAD": "CA$"
    ]
}
