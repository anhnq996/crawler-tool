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
        rawExcerpt: String = ""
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

        // Also try multi-row segmentation if multiple distinct catalog merchants + renewal/price lines exist
        let heuristicMulti = parseMultiRowBlocks(
            cleanedLines,
            defaultCurrency: defaultCurrency,
            defaultPlatform: isAppleSubscriptionsList ? .appleAppStore : nil,
            referenceDate: referenceDate
        )
        if heuristicMulti.count >= 2 {
            return heuristicMulti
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
        _ lines: [String],
        defaultCurrency: String,
        forcedPlatform: BillingPlatform?,
        referenceDate: Date
    ) -> ParsedSubscriptionCandidate? {
        guard !lines.isEmpty else { return nil }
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

        // 2. Price & Currency (prefer lines with renewal/total/plan hints or highest-confidence monetary match)
        var bestPrice: (amount: Decimal, currency: String, score: Int)?
        for line in lines {
            if let extracted = extractPriceAndCurrency(from: line, defaultCurrency: defaultCurrency) {
                let low = line.lowercased()
                var score = 10
                if low.contains("total") || low.contains("amount") || low.contains("billed") || low.contains("price") {
                    score += 15
                }
                if low.contains("/mo") || low.contains("/yr") || low.contains("month") || low.contains("year") || low.contains("renews") {
                    score += 12
                }
                if low.contains("tax") || low.contains("subtotal") || low.contains("vat") {
                    score -= 8
                }
                if extracted.currency != defaultCurrency || line.contains("$") || line.contains("€") || line.contains("£") || line.contains("¥") || line.contains("₩") || line.contains("₫") {
                    score += 5
                }
                if bestPrice == nil || score > bestPrice!.score {
                    bestPrice = (extracted.amount, extracted.currency, score)
                }
            }
        }

        let detectedCurrency = bestPrice?.currency
            ?? matchedTemplate?.defaultCurrency
            ?? defaultCurrency.uppercased()

        // 3. Billing Cycle
        let cycle = detectBillingCycle(in: fullText) ?? matchedTemplate?.defaultCycle ?? .monthly

        // 4. Trial Detection
        let isTrial = detectIsTrial(in: fullText)

        // 5. Platform Detection
        let platform: BillingPlatform
        if let forcedPlatform {
            platform = forcedPlatform
        } else if let detectedPlatform = detectBillingPlatform(in: fullText) {
            platform = detectedPlatform
        } else {
            platform = matchedTemplate?.defaultPlatform ?? .directWeb
        }

        // 6. Date Detection
        let detectedDate = detectBestDate(in: lines, referenceDate: referenceDate)

        // 7. Confidence score
        var confidence = 0.25
        if matchedTemplate != nil { confidence += 0.30 }
        if bestPrice != nil { confidence += 0.25 }
        if detectedDate != nil { confidence += 0.15 }
        if isTrial || detectBillingCycle(in: fullText) != nil { confidence += 0.05 }
        confidence = min(0.99, confidence)

        return ParsedSubscriptionCandidate(
            merchantName: merchantName,
            matchedTemplateID: matchedTemplate?.id,
            amount: bestPrice?.amount,
            currencyCode: detectedCurrency,
            billingCycle: cycle,
            detectedDate: detectedDate,
            isTrial: isTrial,
            billingPlatform: platform,
            confidence: confidence,
            rawExcerpt: lines.prefix(4).joined(separator: " · ")
        )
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

    private static func detectBestDate(in lines: [String], referenceDate: Date) -> Date? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else {
            return nil
        }

        var scoredDates: [(date: Date, score: Int)] = []

        for line in lines {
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
                if low.contains("invoice date") || low.contains("receipt date") || low.contains("purchased") {
                    score -= 10
                }
                if date >= referenceDate.addingTimeInterval(-86_400) {
                    score += 10
                }
                scoredDates.append((date, score))
            }
        }

        return scoredDates.max { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score < rhs.score }
            return lhs.date < rhs.date
        }?.date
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

    private static func inferFallbackMerchantName(from lines: [String]) -> String? {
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
