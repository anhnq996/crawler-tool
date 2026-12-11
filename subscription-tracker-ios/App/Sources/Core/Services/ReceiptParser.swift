import Foundation

public struct ParsedSubscriptionCandidate: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let merchantName: String
    public let matchedTemplateID: String?
    public let amount: Decimal?
    public let currencyCode: String
    public let billingCycle: BillingCycle
    public let detectedDate: Date?
    public let isTrial: Bool
    public let billingPlatform: BillingPlatform
    public let confidence: Double
    public let rawExcerpt: String
    public let paymentMethodHint: String?
    public let notesHint: String?

    public init(
        id: UUID = UUID(),
        merchantName: String,
        matchedTemplateID: String? = nil,
        amount: Decimal? = nil,
        currencyCode: String = "USD",
        billingCycle: BillingCycle = .monthly,
        detectedDate: Date? = nil,
        isTrial: Bool = false,
        billingPlatform: BillingPlatform = .directWeb,
        confidence: Double = 0.5,
        rawExcerpt: String = "",
        paymentMethodHint: String? = nil,
        notesHint: String? = nil
    ) {
        self.id = id
        self.merchantName = merchantName
        self.matchedTemplateID = matchedTemplateID
        self.amount = amount
        self.currencyCode = currencyCode
        self.billingCycle = billingCycle
        self.detectedDate = detectedDate
        self.isTrial = isTrial
        self.billingPlatform = billingPlatform
        self.confidence = confidence
        self.rawExcerpt = rawExcerpt
        self.paymentMethodHint = paymentMethodHint
        self.notesHint = notesHint
    }
}

public struct ReceiptParser {
    public init() {}

    public static func parse(
        lines: [String],
        defaultCurrency: String = "USD",
        referenceDate: Date = .now
    ) -> [ParsedSubscriptionCandidate] {
        let cleanedLines = lines
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !cleanedLines.isEmpty else { return [] }

        let isAppleSubscriptionsList = detectAppleSubscriptionsScreenshot(cleanedLines)
        let isSingleReceiptDocument = detectSingleReceiptDocument(cleanedLines) && !isAppleSubscriptionsList

        if isAppleSubscriptionsList {
            let multi = parseMultiRowBlocks(
                cleanedLines,
                defaultCurrency: defaultCurrency,
                defaultPlatform: .appleAppStore,
                referenceDate: referenceDate
            )
            if multi.count >= 2 {
                return multi
            }
        }

        // Only allow heuristic multi-row segmentation when NOT a single receipt document AND
        // multiple distinct catalog merchants or multiple renewal metadata lines exist.
        if !isSingleReceiptDocument {
            let distinctCatalogMatches = Set(
                cleanedLines.compactMap { ServiceCatalog.matchTemplate(forMerchantLine: $0)?.id }
            ).count
            let renewalMetadataLines = cleanedLines.filter { isRenewalMetadataLine($0) }.count

            if distinctCatalogMatches >= 2 || renewalMetadataLines >= 2 {
                let heuristicMulti = parseMultiRowBlocks(
                    cleanedLines,
                    defaultCurrency: defaultCurrency,
                    defaultPlatform: isAppleSubscriptionsList ? .appleAppStore : nil,
                    referenceDate: referenceDate
                )
                if heuristicMulti.count >= 2 {
                    return heuristicMulti
                }
            }
        }

        if let single = parseSingleReceipt(
            cleanedLines,
            defaultCurrency: defaultCurrency,
            forcedPlatform: isAppleSubscriptionsList ? .appleAppStore : nil,
            referenceDate: referenceDate
        ) {
            return [single]
        }

        return []
    }

    // MARK: - Single Receipt Document Guard

    private static func detectSingleReceiptDocument(_ lines: [String]) -> Bool {
        let joined = lines.joined(separator: "\n").lowercased()
        let substringMarkers = [
            "receipt from",
            "receipt #",
            "invoice #",
            "invoice from",
            "subtotal",
            "total excluding tax",
            "amount paid",
            "paid on",
            "payment method",
            "bill to",
            "qty ",
            "order #",
            "transaction id"
        ]
        if substringMarkers.contains(where: { joined.contains($0) }) {
            return true
        }
        // Word-boundary check for VAT so words like "private" or "activation" never false-trigger
        if joined.range(of: #"(?<![\p{L}])vat(?![\p{L}])"#, options: .regularExpression) != nil {
            return true
        }
        return false
    }

    // MARK: - Apple Subscriptions Multi-Row Detection

    private static func detectAppleSubscriptionsScreenshot(_ lines: [String]) -> Bool {
        let joined = lines.joined(separator: "\n").lowercased()
        let hasSubscriptionsHeader = lines.prefix(6).contains { line in
            let low = line.lowercased()
            return low == "subscriptions"
                || low == "active"
                || low == "apple account"
                || low == "subskrypcje"
                || low == "abonnements"
                || low == "abonnements actifs"
                || low == "abos"
                || low == "suscripciones"
                || low == "サブスクリプション"
                || low == "구독"
                || low == "đăng ký"
        }
        let renewLineCount = lines.filter { isRenewalMetadataLine($0) }.count
        return (hasSubscriptionsHeader && renewLineCount >= 1)
            || renewLineCount >= 2
            || (joined.contains("apple account") && joined.contains("subscriptions"))
    }

    private static func parseMultiRowBlocks(
        _ lines: [String],
        defaultCurrency: String,
        defaultPlatform: BillingPlatform?,
        referenceDate: Date
    ) -> [ParsedSubscriptionCandidate] {
        var filtered: [String] = []
        var reachedInactiveSection = false

        for line in lines {
            let low = line.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            if low == "inactive"
                || low == "expired"
                || low == "inactif"
                || low == "inaktiv"
                || low == "inactivo"
                || low == "inattivo"
                || low == "không hoạt động"
                || low == "hết hạn"
                || low == "非アクティブ"
                || low == "有効期限切れ"
                || low == "만료됨" {
                reachedInactiveSection = true
                continue
            }
            if reachedInactiveSection {
                continue
            }
            if isScreenChromeLine(low) {
                continue
            }
            filtered.append(line)
        }

        guard !filtered.isEmpty else { return [] }

        // Split into candidate entry blocks whenever we hit a new merchant header after an existing block already has a renewal/price line.
        var blocks: [[String]] = []
        var currentBlock: [String] = []

        for line in filtered {
            let hasPrice = extractPriceAndCurrency(from: line, defaultCurrency: defaultCurrency) != nil
            let isRenewal = isRenewalMetadataLine(line)
            let isTemplateMatch = ServiceCatalog.matchTemplate(forMerchantLine: line) != nil

            let blockHasMetadata = currentBlock.contains {
                isRenewalMetadataLine($0) || extractPriceAndCurrency(from: $0, defaultCurrency: defaultCurrency) != nil
            }

            if !currentBlock.isEmpty && blockHasMetadata && !isRenewal && (!hasPrice || isTemplateMatch) {
                blocks.append(currentBlock)
                currentBlock = [line]
            } else if !currentBlock.isEmpty && isTemplateMatch && !isRenewal && !hasPrice {
                // New recognizable merchant started
                let currentAlreadyHasMerchant = currentBlock.contains { ServiceCatalog.matchTemplate(forMerchantLine: $0) != nil }
                if currentAlreadyHasMerchant {
                    blocks.append(currentBlock)
                    currentBlock = [line]
                } else {
                    currentBlock.append(line)
                }
            } else {
                currentBlock.append(line)
            }
        }
        if !currentBlock.isEmpty {
            blocks.append(currentBlock)
        }

        var results: [ParsedSubscriptionCandidate] = []
        var seenKeys: Set<String> = []

        for block in blocks {
            guard let candidate = parseSingleReceipt(
                block,
                defaultCurrency: defaultCurrency,
                forcedPlatform: defaultPlatform,
                referenceDate: referenceDate
            ) else { continue }

            let hasMeaningfulSignal = candidate.matchedTemplateID != nil
                || candidate.amount != nil
                || candidate.detectedDate != nil
            guard hasMeaningfulSignal else { continue }

            let dedupeKey = candidate.merchantName.lowercased()
            if !seenKeys.contains(dedupeKey) {
                seenKeys.insert(dedupeKey)
                results.append(candidate)
            }
        }

        return results
    }

    // MARK: - Single Receipt Parsing

    private static func parseSingleReceipt(
        _ rawLines: [String],
        defaultCurrency: String,
        forcedPlatform: BillingPlatform?,
        referenceDate: Date
    ) -> ParsedSubscriptionCandidate? {
        guard !rawLines.isEmpty else { return nil }
        let lines = pairSplitLabelAndPriceLines(rawLines, defaultCurrency: defaultCurrency)
        let fullText = lines.joined(separator: "\n")

        // 1. Merchant & Catalog Match
        var matchedTemplate: ServiceTemplate?
        for line in lines {
            if let match = ServiceCatalog.matchTemplate(forMerchantLine: line) {
                matchedTemplate = match
                break
            }
        }

        let merchantName: String
        if let template = matchedTemplate {
            merchantName = template.name
        } else {
            merchantName = inferFallbackMerchantName(from: lines) ?? L10n.tr("Subscription")
        }

        // 2. Billing Period Date Range & Date Detection (needed before promo notes so cycle suffix is accurate)
        let billingPeriod = extractBillingPeriodRange(in: lines)
        let detectedDate = detectBestDate(in: lines, billingPeriod: billingPeriod, referenceDate: referenceDate)

        // 3. Billing Cycle
        let explicitCycle = detectBillingCycle(in: fullText)
        let rangeCycle = billingPeriod.flatMap { inferBillingCycle(fromStart: $0.start, toEnd: $0.end) }
        let cycle = explicitCycle ?? rangeCycle ?? matchedTemplate?.defaultCycle ?? .monthly

        // 4. Price & Currency (2-column aware, skips discounts/tax/FX, promo-aware regular renewal calculation)
        let priceOutcome = extractBestPriceAndPromoNote(
            from: lines,
            defaultCurrency: defaultCurrency,
            billingCycle: cycle
        )

        let detectedCurrency = priceOutcome.currency
            ?? matchedTemplate?.defaultCurrency
            ?? defaultCurrency.uppercased()

        // 5. Trial Detection
        let isTrial = detectIsTrial(in: fullText)

        // 6. Platform Detection
        let platform: BillingPlatform
        if let forcedPlatform {
            platform = forcedPlatform
        } else if let detectedPlatform = detectBillingPlatform(in: fullText) {
            platform = detectedPlatform
        } else {
            platform = matchedTemplate?.defaultPlatform ?? .directWeb
        }

        // 7. Payment Method Hint (e.g. Card •••• 9707)
        let paymentMethodHint = extractPaymentMethodHint(from: lines)

        // 8. Confidence score
        var confidence = 0.25
        if matchedTemplate != nil { confidence += 0.30 }
        if priceOutcome.amount != nil { confidence += 0.25 }
        if detectedDate != nil { confidence += 0.15 }
        if isTrial || explicitCycle != nil || rangeCycle != nil { confidence += 0.05 }
        confidence = min(0.99, confidence)

        return ParsedSubscriptionCandidate(
            merchantName: merchantName,
            matchedTemplateID: matchedTemplate?.id,
            amount: priceOutcome.amount,
            currencyCode: detectedCurrency,
            billingCycle: cycle,
            detectedDate: detectedDate,
            isTrial: isTrial,
            billingPlatform: platform,
            confidence: confidence,
            rawExcerpt: lines.prefix(4).joined(separator: " · "),
            paymentMethodHint: paymentMethodHint,
            notesHint: priceOutcome.notesHint
        )
    }

    // MARK: - 2-Column Line Pairing & Promo-Aware Price Resolution

    private static func pairSplitLabelAndPriceLines(
        _ lines: [String],
        defaultCurrency: String
    ) -> [String] {
        guard lines.count >= 2 else { return lines }
        var paired: [String] = []
        var index = 0

        while index < lines.count {
            let current = lines[index]
            if index + 1 < lines.count {
                let next = lines[index + 1]
                if isStandalonePriceLine(next, defaultCurrency: defaultCurrency)
                    && !isParentheticalFXLine(next)
                    && isPairableReceiptLabelLine(current, nextIsNegative: isNegativePriceLine(next), defaultCurrency: defaultCurrency) {
                    paired.append("\(current) \(next)")
                    index += 2
                    continue
                }
            }
            paired.append(current)
            index += 1
        }

        return paired
    }

    private static func isStandalonePriceLine(_ line: String, defaultCurrency: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 24 else { return false }
        // Must have a monetary amount (positive or negative) and essentially no descriptive words
        guard extractPriceAndCurrency(from: trimmed, defaultCurrency: defaultCurrency) != nil else {
            return false
        }
        // Strip currency tokens, signs, punctuation, whitespace, and digits — if significant letters remain, it's not standalone
        let stripped = trimmed.replacingOccurrences(
            of: #"(?i)(?:NT\$|US\$|CA\$|A\$|HK\$|S\$|MX\$|NZ\$|R\$|VNĐ|USD|EUR|GBP|JPY|KRW|CNY|TWD|THB|IDR|PLN|CZK|TRY|SEK|NOK|DKK|CAD|AUD|SGD|INR|BRL|MXN|CHF|VND|Rp|RM|zł|Kč|Ft|kr|[$€£¥￥₩₫đ₺฿₹₱]|[0-9.,\s+\-−–()])"#,
            with: "",
            options: .regularExpression
        )
        return stripped.isEmpty
    }

    private static func isPairableReceiptLabelLine(
        _ line: String,
        nextIsNegative: Bool,
        defaultCurrency: String
    ) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        let low = trimmed.lowercased()
        guard !trimmed.isEmpty, trimmed.count <= 80 else { return false }
        if isStandalonePriceLine(trimmed, defaultCurrency: defaultCurrency) || isParentheticalFXLine(trimmed) {
            return false
        }
        // Never merge receipt headers / payment lines / invoice IDs / date lines with a standalone hero amount below them
        let nonLabelPrefixes = [
            "receipt from", "invoice from", "payment to", "bill from",
            "receipt #", "invoice #", "order #", "paid on", "date:", "qty "
        ]
        if nonLabelPrefixes.contains(where: { low.hasPrefix($0) }) {
            return false
        }

        // Promo/discount lines like "Starter First Month Promo ($5.00 off)" followed by "-$5.00"
        if nextIsNegative && isDiscountOrPromoLine(trimmed) {
            return true
        }

        // If the label already has a price on it, don't merge another price into it
        if extractPriceAndCurrency(from: trimmed, defaultCurrency: defaultCurrency) != nil {
            return false
        }

        let labelKeywords = [
            "subtotal", "total", "excluding tax", "excl. tax", "amount paid", "amount due",
            "tax", "vat", "gst", "hst", "pst", "promo", "discount", "coupon", "voucher",
            "per subscription", "subscription", "plan", "starter", "pro", "plus", "premium",
            "standard", "basic", "enterprise", "team", "business", "membership", "credit", "fee"
        ]
        if labelKeywords.contains(where: { low.contains($0) }) {
            return true
        }
        return false
    }

    private static func isParentheticalFXLine(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.hasPrefix("(") && trimmed.hasSuffix(")") && trimmed.count <= 32
    }

    private static func isNegativePriceLine(_ line: String) -> Bool {
        let patterns = [
            #"[-−–]\s*(?:NT\$|US\$|CA\$|A\$|HK\$|S\$|MX\$|NZ\$|R\$|\$|€|£|¥|￥|₩|₫|₺|฿|₹|₱)\s*\d"#,
            #"(?:NT\$|US\$|CA\$|A\$|HK\$|S\$|MX\$|NZ\$|R\$|\$|€|£|¥|￥|₩|₫|₺|฿|₹|₱)\s*[-−–]\s*\d"#,
            #"(?i)(?:^|[\s(])[-−–]\s*\d+(?:[.,]\d{1,2})?\s*(?:USD|EUR|GBP|CAD|AUD|SGD|CHF|VND|JPY|KRW|€|£|₫|đ|kr)(?![\p{L}])"#
        ]
        return patterns.contains { line.range(of: $0, options: .regularExpression) != nil }
    }

    private static func isDiscountOrPromoLine(_ line: String) -> Bool {
        if isNegativePriceLine(line) {
            return true
        }
        let low = line.lowercased()
        let markers = [
            "promo", "first month", "introductory", "intro ", "discount",
            "coupon", "voucher", "off)", "% off", "savings", "rebate", "credit applied"
        ]
        return markers.contains { low.contains($0) }
    }

    private static func isPureTaxLine(_ line: String) -> Bool {
        let low = line.lowercased()
        if low.contains("total") || low.contains("subtotal") {
            return false
        }
        if low.range(of: #"(?<![\p{L}])(?:vat|tax|gst|hst|pst|tva|iva|mwst)(?![\p{L}])"#, options: .regularExpression) != nil {
            return true
        }
        return low.contains("sales tax") || low.contains("thuế") || low.contains("消費税")
    }

    private static func extractTaxPercent(from lines: [String]) -> Decimal? {
        guard let regex = try? NSRegularExpression(pattern: #"(\d{1,2}(?:[.,]\d{1,2})?)\s*%"#) else {
            return nil
        }
        for line in lines where isPureTaxLine(line) {
            let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
            if let match = regex.firstMatch(in: line, range: nsRange),
               match.numberOfRanges >= 2,
               let range = Range(match.range(at: 1), in: line) {
                let raw = String(line[range]).replacingOccurrences(of: ",", with: ".")
                if let value = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")),
                   value > 0 && value <= 35 {
                    return value
                }
            }
        }
        return nil
    }

    private static func extractBestPriceAndPromoNote(
        from lines: [String],
        defaultCurrency: String,
        billingCycle: BillingCycle
    ) -> (amount: Decimal?, currency: String?, notesHint: String?) {
        let hasPromoSignal = lines.contains { isDiscountOrPromoLine($0) }
        let taxPercent = extractTaxPercent(from: lines)

        var bestStandard: (amount: Decimal, currency: String, score: Int)?
        var paidTotal: (amount: Decimal, currency: String, score: Int)?
        var regularPreDiscount: (amount: Decimal, currency: String, score: Int)?

        for (index, line) in lines.enumerated() {
            if isParentheticalFXLine(line) || isDiscountOrPromoLine(line) || isPureTaxLine(line) {
                continue
            }
            guard let extracted = extractPriceAndCurrency(from: line, defaultCurrency: defaultCurrency) else {
                continue
            }

            let low = line.lowercased()
            let hasExplicitSymbol = extracted.currency != defaultCurrency
                || line.contains("$") || line.contains("€") || line.contains("£")
                || line.contains("¥") || line.contains("₩") || line.contains("₫")

            let isSubtotal = low.contains("subtotal")
            let isExcludingTax = low.contains("excluding tax") || low.contains("excl. tax") || low.contains("before tax")
            let isFinalTotal = (low.contains("total") && !isSubtotal && !isExcludingTax)
                || low.contains("amount paid") || low.contains("amount due")
                || low.contains("charged") || low.contains("billed")
            let isPlanLine = low.contains("per subscription") || low.contains("subscription")
                || low.contains("plan") || low.contains("starter") || low.contains("pro ")
                || low.contains("plus") || low.contains("premium") || low.contains("standard")
                || low.contains("/mo") || low.contains("/yr") || low.contains("month") || low.contains("year")

            // Standard scoring (final total beats subtotal / excluding tax)
            var score = 10
            if isFinalTotal || low.contains("price") {
                score += 20
            } else if low.contains("amount") {
                score += 15
            } else if isSubtotal || isExcludingTax {
                score += 4
            }
            if low.contains("/mo") || low.contains("/yr") || low.contains("month") || low.contains("year") || low.contains("renews") || low.contains("per subscription") {
                score += 12
            }
            if hasExplicitSymbol {
                score += 5
            }

            if bestStandard == nil || score > bestStandard!.score {
                bestStandard = (extracted.amount, extracted.currency, score)
            }

            // Track final paid total specifically (for promo comparison)
            if isFinalTotal {
                let paidScore = (low.contains("total") ? 30 : 25) + (hasExplicitSymbol ? 5 : 0)
                if paidTotal == nil || paidScore > paidTotal!.score {
                    paidTotal = (extracted.amount, extracted.currency, paidScore)
                }
            } else if index <= 3 && isStandalonePriceLine(line, defaultCurrency: defaultCurrency) {
                let paidScore = 20 + (hasExplicitSymbol ? 5 : 0)
                if paidTotal == nil || paidScore > paidTotal!.score {
                    paidTotal = (extracted.amount, extracted.currency, paidScore)
                }
            }

            // Track regular pre-discount plan / subtotal price
            if isSubtotal {
                let regScore = 25 + (hasExplicitSymbol ? 5 : 0)
                if regularPreDiscount == nil || regScore > regularPreDiscount!.score {
                    regularPreDiscount = (extracted.amount, extracted.currency, regScore)
                }
            } else if isPlanLine && !isFinalTotal && !isExcludingTax {
                let regScore = 28 + (hasExplicitSymbol ? 5 : 0)
                if regularPreDiscount == nil || regScore > regularPreDiscount!.score {
                    regularPreDiscount = (extracted.amount, extracted.currency, regScore)
                }
            }
        }

        // Promo / First-Month Discount Handling:
        // Use regular recurring renewal price (with tax rate applied if explicitly present on receipt).
        if hasPromoSignal,
           let regular = regularPreDiscount,
           let paid = paidTotal ?? bestStandard,
           regular.currency == paid.currency,
           regular.amount > paid.amount {
            let digits = CurrencyFormatting.fractionDigits(for: regular.currency)
            let recurringAmount: Decimal
            if let taxPercent {
                let withTax = regular.amount * (Decimal(1) + taxPercent / Decimal(100))
                recurringAmount = CurrencyFormatting.rounded(withTax, scale: digits)
            } else {
                recurringAmount = CurrencyFormatting.rounded(regular.amount, scale: digits)
            }

            let formattingLocale = Locale(identifier: "en_US")
            let paidFormatted = CurrencyFormatting.format(paid.amount, currencyCode: paid.currency, locale: formattingLocale)
            let regularFormatted = CurrencyFormatting.format(recurringAmount, currencyCode: regular.currency, locale: formattingLocale)
            let note = "Promo/intro discount detected (\(paidFormatted) paid now; regular renewal ~\(regularFormatted)\(billingCycle.shortSuffixKey))"
            return (recurringAmount, regular.currency, note)
        }

        return (bestStandard?.amount, bestStandard?.currency, nil)
    }

    // MARK: - Price & Currency Extraction

    private static let currencyTokens: [(token: String, code: String)] = [
        ("NT$", "TWD"),
        ("US$", "USD"),
        ("CA$", "CAD"),
        ("A$", "AUD"),
        ("HK$", "HKD"),
        ("S$", "SGD"),
        ("MX$", "MXN"),
        ("NZ$", "NZD"),
        ("R$", "BRL"),
        ("CHF", "CHF"),
        ("VND", "VND"),
        ("VNĐ", "VND"),
        ("USD", "USD"),
        ("EUR", "EUR"),
        ("GBP", "GBP"),
        ("JPY", "JPY"),
        ("KRW", "KRW"),
        ("CNY", "CNY"),
        ("TWD", "TWD"),
        ("THB", "THB"),
        ("IDR", "IDR"),
        ("PLN", "PLN"),
        ("CZK", "CZK"),
        ("TRY", "TRY"),
        ("SEK", "SEK"),
        ("NOK", "NOK"),
        ("DKK", "DKK"),
        ("CAD", "CAD"),
        ("AUD", "AUD"),
        ("SGD", "SGD"),
        ("INR", "INR"),
        ("BRL", "BRL"),
        ("MXN", "MXN"),
        ("Rp", "IDR"),
        ("RM", "MYR"),
        ("zł", "PLN"),
        ("Kč", "CZK"),
        ("Ft", "HUF"),
        ("₫", "VND"),
        ("đ", "VND"),
        ("€", "EUR"),
        ("£", "GBP"),
        ("¥", "JPY"),
        ("￥", "JPY"),
        ("₩", "KRW"),
        ("₺", "TRY"),
        ("฿", "THB"),
        ("₹", "INR"),
        ("₱", "PHP"),
        ("$", "USD")
    ]

    public static func extractPriceAndCurrency(
        from line: String,
        defaultCurrency: String
    ) -> (amount: Decimal, currency: String)? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Detect currency token present on the line
        var matchedCode: String?
        var matchedRange: Range<String.Index>?

        for entry in currencyTokens {
            let escaped = NSRegularExpression.escapedPattern(for: entry.token)
            let isAlphabetic = entry.token.allSatisfy { $0.isLetter }

            if isAlphabetic {
                if entry.token == "đ" || entry.token == "Rp" || entry.token == "RM" || entry.token == "Ft" {
                    // Require direct adjacency to a digit + letter boundary so normal words never match
                    let pattern = "(?i)(?:\\d\\s*(?<![\\p{L}])\(escaped)(?![\\p{L}])|(?<![\\p{L}])\(escaped)(?![\\p{L}])\\s*\\d)"
                    if let fullMatch = trimmed.range(of: pattern, options: .regularExpression),
                       let tokenSub = trimmed.range(of: entry.token, options: .caseInsensitive, range: fullMatch) {
                        matchedCode = entry.code
                        matchedRange = tokenSub
                        break
                    }
                } else {
                    // 3-letter ISO currency codes (USD, EUR, AUD, CAD, TRY, etc.) and letter symbols (zł, Kč):
                    // Require Unicode letter boundaries AND either exact-case match (e.g. "TRY", "CAD", "AUD", "zł", "Kč")
                    // OR direct adjacency to a digit, so words like "Audible", "Arcade", or "Try Pro" never false-match!
                    let boundaryPattern = "(?i)(?<![\\p{L}])\(escaped)(?![\\p{L}])"
                    if let regex = try? NSRegularExpression(pattern: boundaryPattern) {
                        let nsRange = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
                        let matches = regex.matches(in: trimmed, range: nsRange)
                        for m in matches {
                            guard let r = Range(m.range, in: trimmed) else { continue }
                            let matchedText = String(trimmed[r])
                            let isExactCase = (matchedText == entry.token)
                            let adjacentPattern = "(?i)(?:\\d\\s*\(escaped)|\(escaped)\\s*\\d)"
                            let isDigitAdjacent = trimmed.range(of: adjacentPattern, options: .regularExpression) != nil
                            if isExactCase || isDigitAdjacent {
                                matchedCode = entry.code
                                matchedRange = r
                                break
                            }
                        }
                        if matchedCode != nil {
                            break
                        }
                    }
                }
            } else if let r = trimmed.range(of: entry.token, options: [.caseInsensitive]) {
                matchedCode = entry.code
                matchedRange = r
                break
            }
        }

        // Handle Scandinavian "kr"
        if matchedCode == nil,
           let krMatch = trimmed.range(of: "(?i)(?:\\d\\s*(?<![\\p{L}])kr(?![\\p{L}])|(?<![\\p{L}])kr(?![\\p{L}])\\s*\\d)", options: .regularExpression) {
            let upperDefault = defaultCurrency.uppercased()
            if ["SEK", "NOK", "DKK", "ISK"].contains(upperDefault) {
                matchedCode = upperDefault
            } else {
                matchedCode = "SEK"
            }
            matchedRange = trimmed.range(of: "kr", options: .caseInsensitive, range: krMatch) ?? krMatch
        }

        // If no explicit currency symbol, still parse if line has billing/total keyword + number
        let low = trimmed.lowercased()
        let hasPriceContext = low.contains("total") || low.contains("amount") || low.contains("price") || low.contains("/mo") || low.contains("/yr")
        guard matchedCode != nil || hasPriceContext else { return nil }

        let numberPattern = #"\d{1,3}(?:[.,\s]\d{3})*(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?"#
        guard let regex = try? NSRegularExpression(pattern: numberPattern) else { return nil }
        let nsRange = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        let matches = regex.matches(in: trimmed, range: nsRange)
        guard !matches.isEmpty else { return nil }

        // Prefer the number closest to the currency token if present
        let targetCurrency = matchedCode ?? defaultCurrency.uppercased()
        let tokenRange = matchedRange

        var chosenMatchText: String?
        var bestDistance = Int.max

        for match in matches {
            guard let range = Range(match.range, in: trimmed) else { continue }
            let candidateStr = String(trimmed[range])
            // Skip obvious years like 2026 / 2027 when preceded by month/date words
            if candidateStr.count == 4, let yearVal = Int(candidateStr), (2020...2035).contains(yearVal), tokenRange != nil {
                let distToToken = tokenDistance(range, tokenRange!, in: trimmed)
                if distToToken > 4 {
                    continue
                }
            }
            if let tokenRange {
                let dist = tokenDistance(range, tokenRange, in: trimmed)
                if dist < bestDistance {
                    bestDistance = dist
                    chosenMatchText = candidateStr
                }
            } else {
                chosenMatchText = candidateStr
            }
        }

        guard let rawNumber = chosenMatchText,
              let decimal = parseLocalizedNumber(rawNumber, currencyCode: targetCurrency),
              decimal > 0 else {
            return nil
        }

        return (decimal, targetCurrency)
    }

    private static func tokenDistance(_ a: Range<String.Index>, _ b: Range<String.Index>, in text: String) -> Int {
        if a.upperBound <= b.lowerBound {
            return text.distance(from: a.upperBound, to: b.lowerBound)
        } else if b.upperBound <= a.lowerBound {
            return text.distance(from: b.upperBound, to: a.lowerBound)
        }
        return 0
    }

    public static func parseLocalizedNumber(_ raw: String, currencyCode: String) -> Decimal? {
        let compact = raw.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: "")
        guard !compact.isEmpty else { return nil }

        let zeroDecimal = CurrencyFormatting.isZeroDecimalDisplay(currencyCode)
        let hasDot = compact.contains(".")
        let hasComma = compact.contains(",")

        let normalized: String
        if hasDot && hasComma {
            // Whichever separator appears last is the decimal separator
            if let lastDot = compact.lastIndex(of: "."), let lastComma = compact.lastIndex(of: ",") {
                if lastComma > lastDot {
                    // EU format: 1.299,99
                    normalized = compact
                        .replacingOccurrences(of: ".", with: "")
                        .replacingOccurrences(of: ",", with: ".")
                } else {
                    // US format: 1,299.99
                    normalized = compact.replacingOccurrences(of: ",", with: "")
                }
            } else {
                normalized = compact
            }
        } else if hasComma {
            let parts = compact.split(separator: ",")
            if parts.count == 2 && parts[1].count == 2 && !zeroDecimal {
                // European decimal comma: 9,99 or 19,99
                normalized = compact.replacingOccurrences(of: ",", with: ".")
            } else if parts.count >= 2 && parts.dropFirst().allSatisfy({ $0.count == 3 }) {
                // Thousands separator: 1,200 or 14,900
                normalized = compact.replacingOccurrences(of: ",", with: "")
            } else if !zeroDecimal && parts.count == 2 && parts[1].count <= 2 {
                normalized = compact.replacingOccurrences(of: ",", with: ".")
            } else {
                normalized = compact.replacingOccurrences(of: ",", with: "")
            }
        } else if hasDot {
            let parts = compact.split(separator: ".")
            if parts.count >= 2 && parts.dropFirst().allSatisfy({ $0.count == 3 }) && (zeroDecimal || parts.count > 2) {
                // VN / ID / EU dot thousands: 299.000 or 1.290.000
                normalized = compact.replacingOccurrences(of: ".", with: "")
            } else {
                normalized = compact
            }
        } else {
            normalized = compact
        }

        return Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }

    // MARK: - Cycle, Trial, Platform & Date Detection

    private static func detectBillingCycle(in text: String) -> BillingCycle? {
        let low = text.lowercased()
        if low.contains("every 6 months") || low.contains("semi-annual") || low.contains("semiannual") || low.contains("6 months") || low.contains("6 tháng") || low.contains("半年") {
            return .semiAnnual
        }
        if low.contains("quarterly") || low.contains("every 3 months") || low.contains("3 months") || low.contains("/qtr") || low.contains("3 tháng") {
            return .quarterly
        }
        if low.contains("/yr") || low.contains("/year") || low.contains("yearly") || low.contains("annual") || low.contains("per year") || low.contains("every year") || low.contains("/năm") || low.contains("hàng năm") || low.contains("年額") || low.contains("年間") || low.contains("연간") || low.contains("jährlich") || low.contains("annuel") || low.contains("anual") {
            return .yearly
        }
        if low.contains("/wk") || low.contains("/week") || low.contains("weekly") || low.contains("per week") || low.contains("every week") || low.contains("hàng tuần") || low.contains("週額") || low.contains("주간") || low.contains("wöchentlich") {
            return .weekly
        }
        if low.contains("/mo") || low.contains("/month") || low.contains("monthly") || low.contains("per month") || low.contains("every month") || low.contains("/tháng") || low.contains("hàng tháng") || low.contains("月額") || low.contains("월간") || low.contains("월 ") || low.contains("monatlich") || low.contains("mensuel") || low.contains("mensual") {
            return .monthly
        }
        return nil
    }

    private static func detectIsTrial(in text: String) -> Bool {
        let low = text.lowercased()
        let markers = [
            "free trial",
            "trial ends",
            "trial period",
            "days free",
            "day free",
            "week free",
            "month free",
            "dùng thử",
            "miễn phí dùng thử",
            "無料トライアル",
            "無料体験",
            "무료 체험",
            "kostenlose testphase",
            "testzeitraum",
            "essai gratuit",
            "prueba gratuita",
            "prova gratuita",
            "teste grátis"
        ]
        return markers.contains { low.contains($0) }
    }

    private static func detectBillingPlatform(in text: String) -> BillingPlatform? {
        let low = text.lowercased()
        if low.contains("apple.com/bill") || low.contains("app store") || low.contains("apple account") || low.contains("itunes") || low.contains("apple subscriptions") {
            return .appleAppStore
        }
        if low.contains("google play") || low.contains("g.co/play") || low.contains("play.google.com") {
            return .googlePlay
        }
        return nil
    }

    private static func extractBillingPeriodRange(in lines: [String]) -> (start: Date, end: Date)? {
        // 1. Shared-year month-first range: "Nov 26–Dec 26, 2026" or "Nov 26 - Dec 26, 2026" or "Nov 26 to Dec 26, 2026"
        let monthFirstPattern = #"(?i)\b([A-Za-z]{3,9})\s+(\d{1,2})\s*(?:[–—-]|\bto\b)\s*([A-Za-z]{3,9})\s+(\d{1,2}),?\s+(\d{4})\b"#
        if let regex = try? NSRegularExpression(pattern: monthFirstPattern) {
            for line in lines {
                let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
                guard let match = regex.firstMatch(in: line, range: nsRange),
                      match.numberOfRanges == 6,
                      let r1 = Range(match.range(at: 1), in: line),
                      let r2 = Range(match.range(at: 2), in: line),
                      let r3 = Range(match.range(at: 3), in: line),
                      let r4 = Range(match.range(at: 4), in: line),
                      let r5 = Range(match.range(at: 5), in: line) else {
                    continue
                }
                let startMonth = String(line[r1])
                let startDay = String(line[r2])
                let endMonth = String(line[r3])
                let endDay = String(line[r4])
                let year = String(line[r5])

                if let endDate = parseEnglishDate("\(endMonth) \(endDay), \(year)"),
                   var startDate = parseEnglishDate("\(startMonth) \(startDay), \(year)") {
                    if startDate > endDate,
                       let previousYearStart = Calendar(identifier: .gregorian).date(byAdding: .year, value: -1, to: startDate) {
                        startDate = previousYearStart
                    }
                    if endDate > startDate {
                        return (startDate, endDate)
                    }
                }
            }
        }

        // 2. Shared-year day-first range: "26 Nov – 26 Dec 2026"
        let dayFirstPattern = #"(?i)\b(\d{1,2})\s+([A-Za-z]{3,9})\s*(?:[–—-]|\bto\b)\s*(\d{1,2})\s+([A-Za-z]{3,9}),?\s+(\d{4})\b"#
        if let regex = try? NSRegularExpression(pattern: dayFirstPattern) {
            for line in lines {
                let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
                guard let match = regex.firstMatch(in: line, range: nsRange),
                      match.numberOfRanges == 6,
                      let r1 = Range(match.range(at: 1), in: line),
                      let r2 = Range(match.range(at: 2), in: line),
                      let r3 = Range(match.range(at: 3), in: line),
                      let r4 = Range(match.range(at: 4), in: line),
                      let r5 = Range(match.range(at: 5), in: line) else {
                    continue
                }
                let startDay = String(line[r1])
                let startMonth = String(line[r2])
                let endDay = String(line[r3])
                let endMonth = String(line[r4])
                let year = String(line[r5])

                if let endDate = parseEnglishDate("\(endMonth) \(endDay), \(year)"),
                   var startDate = parseEnglishDate("\(startMonth) \(startDay), \(year)") {
                    if startDate > endDate,
                       let previousYearStart = Calendar(identifier: .gregorian).date(byAdding: .year, value: -1, to: startDate) {
                        startDate = previousYearStart
                    }
                    if endDate > startDate {
                        return (startDate, endDate)
                    }
                }
            }
        }

        // 3. Full-date range separated by –, —, -, or " to ": "Nov 26, 2026 – Dec 26, 2026"
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue),
              let separatorRegex = try? NSRegularExpression(pattern: #"(?i)\s*(?:[–—]|\s-\s|\bto\b)\s*"#) else {
            return nil
        }

        for line in lines {
            let low = line.lowercased()
            if low.contains("receipt #") || low.contains("invoice #") || low.contains("order #") {
                continue
            }
            let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
            guard let sepMatch = separatorRegex.firstMatch(in: line, range: nsRange),
                  let sepRange = Range(sepMatch.range, in: line) else {
                continue
            }
            let leftPart = String(line[..<sepRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            let rightPart = String(line[sepRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !leftPart.isEmpty, !rightPart.isEmpty else { continue }

            let leftMatches = detector.matches(in: leftPart, range: NSRange(leftPart.startIndex..<leftPart.endIndex, in: leftPart))
            let rightMatches = detector.matches(in: rightPart, range: NSRange(rightPart.startIndex..<rightPart.endIndex, in: rightPart))
            if let startDate = leftMatches.first?.date,
               let endDate = rightMatches.first?.date,
               endDate > startDate {
                return (startDate, endDate)
            }
        }

        return nil
    }

    private static func parseEnglishDate(_ text: String) -> Date? {
        let formats = ["MMM d, yyyy", "MMMM d, yyyy", "MMM dd, yyyy", "MMMM dd, yyyy"]
        let gregorian = Calendar(identifier: .gregorian)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = gregorian
        formatter.timeZone = TimeZone.current

        for format in formats {
            formatter.dateFormat = format
            if let parsed = formatter.date(from: text) {
                var comps = gregorian.dateComponents([.year, .month, .day], from: parsed)
                comps.hour = 12
                return gregorian.date(from: comps) ?? parsed
            }
        }
        return nil
    }

    private static func inferBillingCycle(fromStart start: Date, toEnd end: Date) -> BillingCycle? {
        let days = Calendar(identifier: .gregorian).dateComponents([.day], from: start, to: end).day ?? 0
        switch days {
        case 5...9:
            return .weekly
        case 26...35:
            return .monthly
        case 80...100:
            return .quarterly
        case 170...195:
            return .semiAnnual
        case 350...380:
            return .yearly
        default:
            return nil
        }
    }

    private static func detectBestDate(
        in lines: [String],
        billingPeriod: (start: Date, end: Date)? = nil,
        referenceDate: Date
    ) -> Date? {
        var scoredDates: [(date: Date, score: Int)] = []

        if let period = billingPeriod {
            var score = 55
            if period.end >= referenceDate.addingTimeInterval(-86_400) {
                score += 10
            }
            scoredDates.append((period.end, score))
        }

        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) {
            for line in lines {
                // Skip the billing period range line itself so NSDataDetector doesn't mis-score its start date
                if extractBillingPeriodRange(in: [line]) != nil {
                    continue
                }
                let low = line.lowercased()
                let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
                let matches = detector.matches(in: line, range: nsRange)
                for match in matches {
                    guard let date = match.date else { continue }
                    var score = 10
                    if isRenewalMetadataLine(line) {
                        score += 25
                    }
                    if low.contains("trial") || low.contains("ends") || low.contains("expires") {
                        score += 20
                    }
                    if low.contains("invoice date")
                        || low.contains("receipt date")
                        || low.contains("purchased")
                        || low.contains("paid on")
                        || low.contains("billed on")
                        || low.contains("payment date") {
                        score -= 15
                    }
                    if date >= referenceDate.addingTimeInterval(-86_400) {
                        score += 10
                    }
                    scoredDates.append((date, score))
                }
            }
        }

        return scoredDates.max { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score < rhs.score }
            return lhs.date < rhs.date
        }?.date
    }

    private static func extractPaymentMethodHint(from lines: [String]) -> String? {
        let contextKeywords = [
            "paid", "card", "visa", "mastercard", "amex", "american express",
            "discover", "payment method", "ending in", "••••", "••"
        ]
        let patterns = [
            #"(?i)(?:ending\s+in|last\s*4|••••|•••|••|\*{2,4})\s*[-–—]?\s*(\d{4})\b"#,
            #"(?i)(?:visa|mastercard|amex|american express|discover|card|with\b[^\n]{0,20})\s*[-–—•·*)\]]+\s*(\d{4})\b"#,
            #"(?i)[-–—]\s*(\d{4})\s*$"#
        ]

        // Check individual lines and adjacent line pairs (for split OCR rows like "Paid on ... with" + "- 9707")
        var candidatesToInspect: [String] = lines
        if lines.count >= 2 {
            for i in 0..<(lines.count - 1) {
                candidatesToInspect.append("\(lines[i]) \(lines[i + 1])")
            }
        }

        for candidate in candidatesToInspect {
            let low = candidate.lowercased()
            if low.contains("receipt #") || low.contains("invoice #") || low.contains("order #") {
                continue
            }
            guard contextKeywords.contains(where: { low.contains($0) }) else { continue }

            for pattern in patterns {
                guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
                let nsRange = NSRange(candidate.startIndex..<candidate.endIndex, in: candidate)
                if let match = regex.firstMatch(in: candidate, range: nsRange),
                   match.numberOfRanges >= 2,
                   let range = Range(match.range(at: 1), in: candidate) {
                    let digits = String(candidate[range])
                    let brand: String
                    if low.contains("visa") {
                        brand = "Visa"
                    } else if low.contains("mastercard") {
                        brand = "Mastercard"
                    } else if low.contains("amex") || low.contains("american express") {
                        brand = "Amex"
                    } else {
                        brand = "Card"
                    }
                    return "\(brand) •••• \(digits)"
                }
            }
        }
        return nil
    }

    private static func isRenewalMetadataLine(_ line: String) -> Bool {
        let low = line.lowercased()
        let keywords = [
            "renews", "renew on", "next billing", "next payment", "billing date",
            "expires", "ends on", "trial ends", "auto-renew", "gia hạn", "hết hạn",
            "更新日", "終了日", "갱신", "verlängert", "renouvellement", "se renueva"
        ]
        return keywords.contains { low.contains($0) }
    }

    private static func isScreenChromeLine(_ lowercasedLine: String) -> Bool {
        let exactIgnores: Set<String> = [
            "subscriptions", "active", "apple account", "settings", "back", "edit",
            "share with family", "renewal receipts", "done", "cancel", "ok",
            "9:41", "5g", "lte", "wi-fi"
        ]
        if exactIgnores.contains(lowercasedLine) { return true }
        if lowercasedLine.count <= 2 { return true }
        return false
    }

    private static func extractHeaderMerchantName(from lines: [String]) -> String? {
        let pattern = #"(?i)^(?:your\s+)?(?:receipt\s+from|invoice\s+from|payment\s+to|bill\s+from)\s+(.+)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            let nsRange = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
            guard let match = regex.firstMatch(in: trimmed, range: nsRange),
                  match.numberOfRanges >= 2,
                  let range = Range(match.range(at: 1), in: trimmed) else {
                continue
            }
            let rawName = String(trimmed[range])
            let cleaned = stripLegalSuffixes(from: rawName)
            if cleaned.count >= 2 && cleaned.count <= 48 {
                return cleaned
            }
        }
        return nil
    }

    private static func stripLegalSuffixes(from name: String) -> String {
        var result = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let suffixPattern = #"(?i)(?:,?\s+(?:pte\.?\s*ltd\.?|inc\.?|l\.?l\.?c\.?|ltd\.?|corp\.?|co\.?|gmbh|s\.a\.?))\s*$"#
        while let range = result.range(of: suffixPattern, options: .regularExpression) {
            result.removeSubrange(range)
            result = result.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",.:;")))
        }
        return result.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",.:;")))
    }

    private static func inferFallbackMerchantName(from lines: [String]) -> String? {
        if let headerMerchant = extractHeaderMerchantName(from: lines) {
            return headerMerchant
        }

        let boilerplate: [String] = [
            "receipt", "invoice", "order", "total", "subtotal", "tax", "vat",
            "billed to", "payment", "renews", "expires", "thank you", "date",
            "apple.com/bill", "google play", "subscriptions", "active", "free trial"
        ]
        for line in lines {
            let low = line.lowercased()
            if boilerplate.contains(where: { low.hasPrefix($0) || low == $0 }) {
                continue
            }
            if extractPriceAndCurrency(from: line, defaultCurrency: "USD") != nil && line.count < 16 {
                continue
            }
            if line.count >= 2 && line.count <= 48 {
                return line
            }
        }
        return lines.first
    }
}
