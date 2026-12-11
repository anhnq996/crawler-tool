import Foundation
#if canImport(UIKit)
import UIKit
#endif

public struct SubscriptionBackupDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let templateID: String?
    public let categoryRaw: String
    public let amountDecimalString: String
    public let currencyCode: String
    public let billingCycleRaw: String
    public let statusRaw: String
    public let billingPlatformRaw: String
    public let startDate: Date
    public let nextRenewalDate: Date
    public let trialEndDate: Date?
    public let trialConvertedAt: Date?
    public let canceledAt: Date?
    public let savedAnnualAmountDecimalString: String?
    public let reminderOffsetsMinutes: [Int]
    public let iconSymbol: String
    public let brandColorHex: String
    public let cancelURLString: String?
    public let paymentMethodLabel: String
    public let notes: String
    public let createdAt: Date
    public let updatedAt: Date

    public init(from item: SubscriptionItem) {
        self.id = item.id
        self.name = item.name
        self.templateID = item.templateID
        self.categoryRaw = item.categoryRaw
        self.amountDecimalString = item.amountDecimalString
        self.currencyCode = item.currencyCode
        self.billingCycleRaw = item.billingCycleRaw
        self.statusRaw = item.statusRaw
        self.billingPlatformRaw = item.billingPlatformRaw
        self.startDate = item.startDate
        self.nextRenewalDate = item.nextRenewalDate
        self.trialEndDate = item.trialEndDate
        self.trialConvertedAt = item.trialConvertedAt
        self.canceledAt = item.canceledAt
        self.savedAnnualAmountDecimalString = item.savedAnnualAmountDecimalString
        self.reminderOffsetsMinutes = item.reminderOffsetsMinutes
        self.iconSymbol = item.iconSymbol
        self.brandColorHex = item.brandColorHex
        self.cancelURLString = item.cancelURLString
        self.paymentMethodLabel = item.paymentMethodLabel
        self.notes = item.notes
        self.createdAt = item.createdAt
        self.updatedAt = item.updatedAt
    }

    public func toSubscriptionItem() -> SubscriptionItem {
        let parsedAmount = Decimal(string: amountDecimalString, locale: Locale(identifier: "en_US_POSIX")) ?? 0
        let amount = parsedAmount < 0 ? 0 : parsedAmount
        let saved = savedAnnualAmountDecimalString.flatMap { raw -> Decimal? in
            guard let dec = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
            return dec < 0 ? 0 : dec
        }
        return SubscriptionItem(
            id: id,
            name: name,
            templateID: templateID,
            category: ServiceCategory(rawValue: categoryRaw) ?? .other,
            amount: amount,
            currencyCode: currencyCode,
            billingCycle: BillingCycle(rawValue: billingCycleRaw) ?? .monthly,
            status: SubscriptionStatus(rawValue: statusRaw) ?? .active,
            billingPlatform: BillingPlatform(rawValue: billingPlatformRaw) ?? .other,
            startDate: startDate,
            nextRenewalDate: nextRenewalDate,
            trialEndDate: trialEndDate,
            trialConvertedAt: trialConvertedAt,
            canceledAt: canceledAt,
            savedAnnualAmount: saved,
            reminderOffsetsMinutes: reminderOffsetsMinutes,
            iconSymbol: iconSymbol,
            brandColorHex: brandColorHex,
            cancelURLString: cancelURLString,
            paymentMethodLabel: paymentMethodLabel,
            notes: notes,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

public struct SubWardBackupEnvelope: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let baseCurrency: String
    public let itemCount: Int
    public let items: [SubscriptionBackupDTO]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        baseCurrency: String,
        items: [SubscriptionBackupDTO]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.baseCurrency = baseCurrency
        self.itemCount = items.count
        self.items = items
    }
}

public enum ExportServiceError: Error, LocalizedError {
    case invalidBackupFormat

    public var errorDescription: String? {
        switch self {
        case .invalidBackupFormat:
            return L10n.tr("The selected file is not a valid SubWard JSON backup.")
        }
    }
}

public enum ExportService {
    private static func makeISOFormatter() -> ISO8601DateFormatter {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }

    // MARK: - CSV Export

    public static func makeCSVString(
        items: [SubscriptionItem],
        baseCurrency: String,
        overrides: [String: Decimal] = [:]
    ) -> String {
        let converter = CurrencyConverter.shared
        let isoFormatter = makeISOFormatter()
        let headers = [
            "ID",
            "Name",
            "Category",
            "Status",
            "Amount",
            "Currency",
            "Cycle",
            "MonthlyEquivalent(\(baseCurrency.uppercased()))",
            "NextDate",
            "CancelDeadline",
            "Platform",
            "SavedAnnual",
            "PaymentMethod",
            "CancelURL",
            "Notes"
        ]

        var rows: [String] = [headers.joined(separator: ",")]
        for item in items {
            let monthlyConverted = converter.convert(
                item.monthlyNormalizedAmount,
                from: item.currencyCode,
                to: baseCurrency,
                overrides: overrides
            )
            let fields: [(value: String, isText: Bool)] = [
                (item.id.uuidString, false),
                (item.name, true),
                (item.category.rawValue, false),
                (item.status.rawValue, false),
                (item.amountDecimalString, false),
                (item.currencyCode, false),
                (item.billingCycle.rawValue, false),
                (NSDecimalNumber(decimal: monthlyConverted).stringValue, false),
                (isoFormatter.string(from: item.effectiveNextDate), false),
                (isoFormatter.string(from: item.cancelDeadlineDate), false),
                (item.billingPlatform.rawValue, false),
                (NSDecimalNumber(decimal: item.savedAnnualAmount).stringValue, false),
                (item.paymentMethodLabel, true),
                (item.cancelURLString ?? "", true),
                (item.notes, true)
            ]
            rows.append(fields.map { escapeCSVField($0.value, guardFormula: $0.isText) }.joined(separator: ","))
        }

        return rows.joined(separator: "\n")
    }

    public static func writeCSVFile(
        items: [SubscriptionItem],
        baseCurrency: String,
        overrides: [String: Decimal] = [:]
    ) throws -> URL {
        let csv = makeCSVString(items: items, baseCurrency: baseCurrency, overrides: overrides)
        let filename = "SubWard-Subscriptions-\(fileDateStamp()).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: - JSON Backup & Restore

    public static func makeJSONData(
        items: [SubscriptionItem],
        baseCurrency: String
    ) throws -> Data {
        let dtos = items.map(SubscriptionBackupDTO.init(from:))
        let envelope = SubWardBackupEnvelope(
            schemaVersion: 1,
            exportedAt: Date(),
            baseCurrency: baseCurrency.uppercased(),
            items: dtos
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(envelope)
    }

    public static func writeJSONFile(
        items: [SubscriptionItem],
        baseCurrency: String
    ) throws -> URL {
        let data = try makeJSONData(items: items, baseCurrency: baseCurrency)
        let filename = "SubWard-Backup-\(fileDateStamp()).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
        return url
    }

    public static func decodeJSONBackup(_ data: Data) throws -> [SubscriptionBackupDTO] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let rawItems: [SubscriptionBackupDTO]
        if let envelope = try? decoder.decode(SubWardBackupEnvelope.self, from: data) {
            rawItems = envelope.items
        } else if let bareArray = try? decoder.decode([SubscriptionBackupDTO].self, from: data) {
            rawItems = bareArray
        } else {
            throw ExportServiceError.invalidBackupFormat
        }

        var seenIDs = Set<UUID>()
        var sanitized: [SubscriptionBackupDTO] = []
        sanitized.reserveCapacity(rawItems.count)

        for dto in rawItems {
            let trimmedName = dto.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedName.isEmpty else { continue }
            guard !seenIDs.contains(dto.id) else { continue }
            seenIDs.insert(dto.id)

            // Sanitize negative amounts if present in hand-edited JSON
            let parsedAmount = Decimal(string: dto.amountDecimalString, locale: Locale(identifier: "en_US_POSIX")) ?? 0
            if parsedAmount < 0 {
                let item = dto.toSubscriptionItem()
                item.name = trimmedName
                item.amount = 0
                sanitized.append(SubscriptionBackupDTO(from: item))
            } else {
                sanitized.append(dto)
            }
        }

        return sanitized
    }

    // MARK: - Executive Multi-Page PDF Report

    public static func makePDFData(
        items: [SubscriptionItem],
        baseCurrency: String,
        overrides: [String: Decimal] = [:],
        locale: Locale = L10n.activeLocale
    ) -> Data {
        #if canImport(UIKit)
        let base = baseCurrency.uppercased()
        let converter = CurrencyConverter.shared

        let activeAndTrial = items
            .filter { $0.status == .active || $0.status == .trial }
            .sorted { $0.cancelDeadlineDate < $1.cancelDeadlineDate }
        let trialItems = activeAndTrial.filter { $0.status == .trial }
        let pausedItems = items
            .filter { $0.status == .paused }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        let canceledItems = items
            .filter { $0.status == .canceled }
            .sorted { ($0.canceledAt ?? $0.updatedAt) > ($1.canceledAt ?? $1.updatedAt) }

        let monthlyTotal = activeAndTrial.reduce(Decimal(0)) { partial, item in
            partial + converter.convert(item.monthlyNormalizedAmount, from: item.currencyCode, to: base, overrides: overrides)
        }
        let yearlyTotal = activeAndTrial.reduce(Decimal(0)) { partial, item in
            partial + converter.convert(item.yearlyNormalizedAmount, from: item.currencyCode, to: base, overrides: overrides)
        }
        let savedTotal = canceledItems.reduce(Decimal(0)) { partial, item in
            partial + converter.convert(item.savedAnnualAmount, from: item.currencyCode, to: base, overrides: overrides)
        }

        let dateFormatter = DateFormatter()
        dateFormatter.locale = locale
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .none

        let shortDateFormatter = DateFormatter()
        shortDateFormatter.locale = locale
        shortDateFormatter.dateStyle = .medium
        shortDateFormatter.timeStyle = .none

        // US Letter dimensions (612 × 792 pt)
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 36
        let contentWidth = pageRect.width - margin * 2
        let footerTopY = pageRect.height - 46
        let maxContentY = footerTopY - 12

        // Colors
        let cobalt = UIColor(red: 29 / 255, green: 78 / 255, blue: 216 / 255, alpha: 1)
        let cobaltSoft = UIColor(red: 239 / 255, green: 246 / 255, blue: 255 / 255, alpha: 1)
        let cobaltDark = UIColor(red: 30 / 255, green: 58 / 255, blue: 138 / 255, alpha: 1)
        let slatePrimary = UIColor(red: 15 / 255, green: 23 / 255, blue: 42 / 255, alpha: 1)
        let slateSecondary = UIColor(red: 71 / 255, green: 85 / 255, blue: 105 / 255, alpha: 1)
        let slateTertiary = UIColor(red: 100 / 255, green: 116 / 255, blue: 139 / 255, alpha: 1)
        let cardSurface = UIColor(red: 248 / 255, green: 250 / 255, blue: 252 / 255, alpha: 1)
        let borderGray = UIColor(red: 226 / 255, green: 232 / 255, blue: 240 / 255, alpha: 1)
        let emerald = UIColor(red: 5 / 255, green: 150 / 255, blue: 105 / 255, alpha: 1)
        let emeraldBg = UIColor(red: 236 / 255, green: 253 / 255, blue: 245 / 255, alpha: 1)
        let amber = UIColor(red: 217 / 255, green: 119 / 255, blue: 6 / 255, alpha: 1)

        // Paragraph styles
        let leftStyle = NSMutableParagraphStyle()
        leftStyle.alignment = .left
        leftStyle.lineBreakMode = .byTruncatingTail

        let rightStyle = NSMutableParagraphStyle()
        rightStyle.alignment = .right
        rightStyle.lineBreakMode = .byTruncatingTail

        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextCreator as String: AppConstants.appDisplayName,
            kCGPDFContextTitle as String: L10n.tr("SubWard Subscription Report", locale: locale)
        ]

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)

        return renderer.pdfData { context in
            var pageNumber = 0
            var cursorY: CGFloat = margin

            func drawFooter(on cgContext: CGContext) {
                cgContext.saveGState()
                cgContext.setStrokeColor(borderGray.cgColor)
                cgContext.setLineWidth(0.75)
                cgContext.move(to: CGPoint(x: margin, y: footerTopY))
                cgContext.addLine(to: CGPoint(x: margin + contentWidth, y: footerTopY))
                cgContext.strokePath()
                cgContext.restoreGState()

                let privacyText = L10n.tr("Generated on-device by SubWard · 100% private, no cloud upload.", locale: locale)
                let footerAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.5, weight: .regular),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                privacyText.draw(
                    in: CGRect(x: margin, y: footerTopY + 8, width: contentWidth - 90, height: 14),
                    withAttributes: footerAttrs
                )

                let pageText = L10n.tr("Page %lld", locale: locale, arguments: [pageNumber])
                let pageAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .medium),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: rightStyle
                ]
                pageText.draw(
                    in: CGRect(x: margin + contentWidth - 90, y: footerTopY + 8, width: 90, height: 14),
                    withAttributes: pageAttrs
                )
            }

            func beginNewPage(isContinuation: Bool) {
                if pageNumber > 0 {
                    drawFooter(on: context.cgContext)
                }
                context.beginPage()
                pageNumber += 1

                if isContinuation {
                    let barRect = CGRect(x: margin, y: margin, width: contentWidth, height: 28)
                    let path = UIBezierPath(roundedRect: barRect, cornerRadius: 8)
                    cobalt.setFill()
                    path.fill()

                    let titleAttrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 11, weight: .bold),
                        .foregroundColor: UIColor.white,
                        .paragraphStyle: leftStyle
                    ]
                    let contTitle = "\(AppConstants.appDisplayName) · \(L10n.tr("Subscription Spending Report", locale: locale))"
                    contTitle.draw(in: CGRect(x: margin + 12, y: margin + 7, width: contentWidth - 130, height: 16), withAttributes: titleAttrs)

                    let dateAttrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 9.5, weight: .medium),
                        .foregroundColor: UIColor.white.withAlphaComponent(0.9),
                        .paragraphStyle: rightStyle
                    ]
                    dateFormatter.string(from: Date()).draw(
                        in: CGRect(x: margin + contentWidth - 118, y: margin + 8, width: 106, height: 14),
                        withAttributes: dateAttrs
                    )
                    cursorY = barRect.maxY + 14
                } else {
                    cursorY = margin
                }
            }

            func ensureSpace(_ heightNeeded: CGFloat, onPageBreak: (() -> Void)? = nil) {
                if cursorY + heightNeeded > maxContentY {
                    beginNewPage(isContinuation: true)
                    onPageBreak?()
                }
            }

            // Start Page 1
            beginNewPage(isContinuation: false)

            // 1. Branded Cobalt Header Banner
            let headerRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 78)
            let headerPath = UIBezierPath(roundedRect: headerRect, cornerRadius: 12)
            cobalt.setFill()
            headerPath.fill()

            let brandAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 22, weight: .bold),
                .foregroundColor: UIColor.white,
                .paragraphStyle: leftStyle
            ]
            AppConstants.appDisplayName.draw(
                in: CGRect(x: margin + 18, y: cursorY + 14, width: 280, height: 28),
                withAttributes: brandAttrs
            )

            let subtitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11.5, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.90),
                .paragraphStyle: leftStyle
            ]
            L10n.tr("Subscription Spending Report", locale: locale).draw(
                in: CGRect(x: margin + 18, y: cursorY + 44, width: 320, height: 18),
                withAttributes: subtitleAttrs
            )

            let metaDateLabel = L10n.tr("Generated %@", locale: locale, arguments: [dateFormatter.string(from: Date())])
            let metaDateAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 9.5, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.90),
                .paragraphStyle: rightStyle
            ]
            metaDateLabel.draw(
                in: CGRect(x: margin + contentWidth - 210, y: cursorY + 18, width: 192, height: 15),
                withAttributes: metaDateAttrs
            )

            let currencyBadgeText = "\(L10n.tr("Base Currency", locale: locale)): \(base)"
            let badgeAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold),
                .foregroundColor: UIColor.white,
                .paragraphStyle: rightStyle
            ]
            currencyBadgeText.draw(
                in: CGRect(x: margin + contentWidth - 210, y: cursorY + 40, width: 192, height: 16),
                withAttributes: badgeAttrs
            )

            cursorY = headerRect.maxY + 16

            // 2. KPI Summary Cards (Row 1: 3 wide cards; Row 2: 2 cards)
            func drawKPICard(
                rect: CGRect,
                title: String,
                value: String,
                fillColor: UIColor = cardSurface,
                valueColor: UIColor = slatePrimary
            ) {
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 10)
                fillColor.setFill()
                path.fill()
                borderGray.setStroke()
                path.lineWidth = 0.8
                path.stroke()

                let labelAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 9, weight: .semibold),
                    .foregroundColor: slateSecondary,
                    .paragraphStyle: leftStyle
                ]
                title.draw(
                    in: CGRect(x: rect.minX + 12, y: rect.minY + 10, width: rect.width - 24, height: 13),
                    withAttributes: labelAttrs
                )

                let valAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .bold),
                    .foregroundColor: valueColor,
                    .paragraphStyle: leftStyle
                ]
                value.draw(
                    in: CGRect(x: rect.minX + 12, y: rect.minY + 27, width: rect.width - 24, height: 22),
                    withAttributes: valAttrs
                )
            }

            let cardGap: CGFloat = 10
            let row1CardWidth = (contentWidth - cardGap * 2) / 3
            let cardHeight: CGFloat = 58

            drawKPICard(
                rect: CGRect(x: margin, y: cursorY, width: row1CardWidth, height: cardHeight),
                title: L10n.tr("Monthly Spend", locale: locale),
                value: CurrencyFormatting.format(monthlyTotal, currencyCode: base, locale: locale),
                fillColor: cobaltSoft,
                valueColor: cobaltDark
            )
            drawKPICard(
                rect: CGRect(x: margin + row1CardWidth + cardGap, y: cursorY, width: row1CardWidth, height: cardHeight),
                title: L10n.tr("Yearly Spend", locale: locale),
                value: CurrencyFormatting.format(yearlyTotal, currencyCode: base, locale: locale)
            )
            drawKPICard(
                rect: CGRect(x: margin + (row1CardWidth + cardGap) * 2, y: cursorY, width: row1CardWidth, height: cardHeight),
                title: L10n.tr("Money Saved So Far", locale: locale),
                value: CurrencyFormatting.format(savedTotal, currencyCode: base, locale: locale),
                fillColor: emeraldBg,
                valueColor: emerald
            )

            cursorY += cardHeight + 10

            let row2CardWidth = (contentWidth - cardGap) / 2
            drawKPICard(
                rect: CGRect(x: margin, y: cursorY, width: row2CardWidth, height: 50),
                title: L10n.tr("Active Items", locale: locale),
                value: "\(activeAndTrial.count)"
            )
            drawKPICard(
                rect: CGRect(x: margin + row2CardWidth + cardGap, y: cursorY, width: row2CardWidth, height: 50),
                title: L10n.tr("Active Trials", locale: locale),
                value: "\(trialItems.count)",
                valueColor: trialItems.isEmpty ? slatePrimary : amber
            )

            cursorY += 50 + 8

            if converter.hasConversion(items: items, baseCurrency: base) {
                let fxNote = L10n.tr(
                    "Converted to %@ using offline exchange rates (%@).",
                    locale: locale,
                    arguments: [base, CurrencyConverter.ratesAsOfDateString]
                )
                let fxAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.5, weight: .regular),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                fxNote.draw(in: CGRect(x: margin, y: cursorY, width: contentWidth, height: 13), withAttributes: fxAttrs)
                cursorY += 16
            } else {
                cursorY += 8
            }

            // 3. Active Subscriptions & Trials Table
            let activeCols: [(title: String, width: CGFloat, alignRight: Bool)] = [
                (L10n.tr("Service", locale: locale), 146, false),
                (L10n.tr("Category", locale: locale), 86, false),
                (L10n.tr("Cycle", locale: locale), 62, false),
                (L10n.tr("Price", locale: locale), 76, true),
                (L10n.tr("Monthly", locale: locale), 82, true),
                (L10n.tr("Next Date", locale: locale), 88, true)
            ]

            func drawSectionHeading(_ text: String) {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 13, weight: .bold),
                    .foregroundColor: slatePrimary,
                    .paragraphStyle: leftStyle
                ]
                text.draw(in: CGRect(x: margin, y: cursorY, width: contentWidth, height: 18), withAttributes: attrs)
                cursorY += 22
            }

            func drawTableHeader(columns: [(title: String, width: CGFloat, alignRight: Bool)]) {
                let headerH: CGFloat = 24
                let rect = CGRect(x: margin, y: cursorY, width: contentWidth, height: headerH)
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 6)
                cobaltSoft.setFill()
                path.fill()

                var x = margin + 6
                for (index, col) in columns.enumerated() {
                    let padRight: CGFloat = (index == columns.count - 1) ? 12 : 6
                    let cellW = max(20, col.width - padRight)
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 8.5, weight: .bold),
                        .foregroundColor: cobaltDark,
                        .paragraphStyle: col.alignRight ? rightStyle : leftStyle
                    ]
                    col.title.draw(
                        in: CGRect(x: x, y: cursorY + 6, width: cellW, height: 13),
                        withAttributes: attrs
                    )
                    x += col.width
                }
                cursorY += headerH + 2
            }

            ensureSpace(64)
            drawSectionHeading(L10n.tr("Active Subscriptions & Free Trials", locale: locale))
            drawTableHeader(columns: activeCols)

            if activeAndTrial.isEmpty {
                let emptyAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 10, weight: .regular),
                    .foregroundColor: slateSecondary,
                    .paragraphStyle: leftStyle
                ]
                L10n.tr("No active subscriptions or free trials.", locale: locale).draw(
                    in: CGRect(x: margin + 6, y: cursorY + 6, width: contentWidth - 12, height: 16),
                    withAttributes: emptyAttrs
                )
                cursorY += 28
            } else {
                for (index, item) in activeAndTrial.enumerated() {
                    let isTrial = item.status == .trial
                    let rowH: CGFloat = isTrial ? 34 : 26

                    ensureSpace(rowH) {
                        drawTableHeader(columns: activeCols)
                    }

                    let rowRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: rowH)
                    if index % 2 == 1 {
                        cardSurface.setFill()
                        UIRectFill(rowRect)
                    }

                    let originalPrice = CurrencyFormatting.format(item.amount, currencyCode: item.currencyCode, locale: locale)
                    let monthlyConverted = converter.convert(
                        item.monthlyNormalizedAmount,
                        from: item.currencyCode,
                        to: base,
                        overrides: overrides
                    )
                    let monthlyText = CurrencyFormatting.format(monthlyConverted, currencyCode: base, locale: locale)
                    let dateText = shortDateFormatter.string(from: item.cancelDeadlineDate)

                    let values: [String] = [
                        item.name,
                        L10n.tr(item.category.localizedTitleKey, locale: locale),
                        L10n.tr(item.billingCycle.localizedTitleKey, locale: locale),
                        originalPrice,
                        monthlyText,
                        dateText
                    ]

                    var x = margin + 6
                    for (colIndex, col) in activeCols.enumerated() {
                        let padRight: CGFloat = (colIndex == activeCols.count - 1) ? 12 : 6
                        let cellW = max(20, col.width - padRight)
                        let font: UIFont = colIndex == 0
                            ? .systemFont(ofSize: 9.5, weight: .semibold)
                            : (colIndex >= 3 ? .monospacedDigitSystemFont(ofSize: 9, weight: colIndex == 4 ? .semibold : .regular) : .systemFont(ofSize: 9, weight: .regular))
                        let color: UIColor = colIndex == 0 ? slatePrimary : slateSecondary

                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: font,
                            .foregroundColor: color,
                            .paragraphStyle: col.alignRight ? rightStyle : leftStyle
                        ]
                        let topOffset: CGFloat = isTrial && colIndex == 0 ? 4 : (rowH - 13) / 2
                        values[colIndex].draw(
                            in: CGRect(x: x, y: cursorY + topOffset, width: cellW, height: 14),
                            withAttributes: attrs
                        )

                        if isTrial && colIndex == 0 {
                            let trialAttrs: [NSAttributedString.Key: Any] = [
                                .font: UIFont.systemFont(ofSize: 7.5, weight: .bold),
                                .foregroundColor: amber,
                                .paragraphStyle: leftStyle
                            ]
                            L10n.tr("Free Trial", locale: locale).draw(
                                in: CGRect(x: x, y: cursorY + 19, width: cellW, height: 11),
                                withAttributes: trialAttrs
                            )
                        }

                        x += col.width
                    }

                    // Hairline bottom divider
                    let cg = context.cgContext
                    cg.saveGState()
                    cg.setStrokeColor(borderGray.cgColor)
                    cg.setLineWidth(0.5)
                    cg.move(to: CGPoint(x: margin, y: rowRect.maxY))
                    cg.addLine(to: CGPoint(x: margin + contentWidth, y: rowRect.maxY))
                    cg.strokePath()
                    cg.restoreGState()

                    cursorY += rowH
                }
            }

            // 4. Paused Section (if any)
            if !pausedItems.isEmpty {
                cursorY += 16
                let pausedCols: [(title: String, width: CGFloat, alignRight: Bool)] = [
                    (L10n.tr("Service", locale: locale), 200, false),
                    (L10n.tr("Category", locale: locale), 130, false),
                    (L10n.tr("Cycle", locale: locale), 100, false),
                    (L10n.tr("Price", locale: locale), 110, true)
                ]
                ensureSpace(64)
                drawSectionHeading(L10n.tr("Paused Subscriptions", locale: locale))
                drawTableHeader(columns: pausedCols)

                for (index, item) in pausedItems.enumerated() {
                    let rowH: CGFloat = 24
                    ensureSpace(rowH) {
                        drawTableHeader(columns: pausedCols)
                    }
                    let rowRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: rowH)
                    if index % 2 == 1 {
                        cardSurface.setFill()
                        UIRectFill(rowRect)
                    }

                    let vals = [
                        item.name,
                        L10n.tr(item.category.localizedTitleKey, locale: locale),
                        L10n.tr(item.billingCycle.localizedTitleKey, locale: locale),
                        CurrencyFormatting.format(item.amount, currencyCode: item.currencyCode, locale: locale)
                    ]
                    var x = margin + 6
                    for (colIndex, col) in pausedCols.enumerated() {
                        let padRight: CGFloat = (colIndex == pausedCols.count - 1) ? 12 : 6
                        let cellW = max(20, col.width - padRight)
                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: colIndex == 0 ? UIFont.systemFont(ofSize: 9.5, weight: .semibold) : UIFont.systemFont(ofSize: 9, weight: .regular),
                            .foregroundColor: colIndex == 0 ? slatePrimary : slateSecondary,
                            .paragraphStyle: col.alignRight ? rightStyle : leftStyle
                        ]
                        vals[colIndex].draw(in: CGRect(x: x, y: cursorY + 5, width: cellW, height: 14), withAttributes: attrs)
                        x += col.width
                    }
                    cursorY += rowH
                }
            }

            // 5. Canceled Subscriptions & Savings Section
            if !canceledItems.isEmpty {
                cursorY += 18
                let canceledCols: [(title: String, width: CGFloat, alignRight: Bool)] = [
                    (L10n.tr("Service", locale: locale), 170, false),
                    (L10n.tr("Category", locale: locale), 104, false),
                    (L10n.tr("Canceled", locale: locale), 88, false),
                    (L10n.tr("Price", locale: locale), 84, true),
                    (L10n.tr("Annual Savings", locale: locale), 94, true)
                ]
                ensureSpace(70)
                drawSectionHeading(L10n.tr("Canceled Subscriptions & Savings", locale: locale))
                drawTableHeader(columns: canceledCols)

                for (index, item) in canceledItems.enumerated() {
                    let rowH: CGFloat = 25
                    ensureSpace(rowH) {
                        drawTableHeader(columns: canceledCols)
                    }

                    let rowRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: rowH)
                    if index % 2 == 1 {
                        cardSurface.setFill()
                        UIRectFill(rowRect)
                    }

                    let canceledDateStr = item.canceledAt.map { shortDateFormatter.string(from: $0) } ?? "—"
                    let priceStr = CurrencyFormatting.format(item.amount, currencyCode: item.currencyCode, locale: locale)
                    let savedBase = converter.convert(item.savedAnnualAmount, from: item.currencyCode, to: base, overrides: overrides)
                    let savedStr = CurrencyFormatting.format(savedBase, currencyCode: base, locale: locale)

                    let vals = [
                        item.name,
                        L10n.tr(item.category.localizedTitleKey, locale: locale),
                        canceledDateStr,
                        priceStr,
                        savedStr
                    ]

                    var x = margin + 6
                    for (colIndex, col) in canceledCols.enumerated() {
                        let padRight: CGFloat = (colIndex == canceledCols.count - 1) ? 12 : 6
                        let cellW = max(20, col.width - padRight)
                        let font: UIFont
                        let color: UIColor
                        if colIndex == 4 {
                            font = .monospacedDigitSystemFont(ofSize: 9.5, weight: .bold)
                            color = emerald
                        } else if colIndex == 0 {
                            font = .systemFont(ofSize: 9.5, weight: .semibold)
                            color = slatePrimary
                        } else {
                            font = .systemFont(ofSize: 9, weight: .regular)
                            color = slateSecondary
                        }

                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: font,
                            .foregroundColor: color,
                            .paragraphStyle: col.alignRight ? rightStyle : leftStyle
                        ]
                        vals[colIndex].draw(in: CGRect(x: x, y: cursorY + 5, width: cellW, height: 14), withAttributes: attrs)
                        x += col.width
                    }

                    let cg = context.cgContext
                    cg.saveGState()
                    cg.setStrokeColor(borderGray.cgColor)
                    cg.setLineWidth(0.5)
                    cg.move(to: CGPoint(x: margin, y: rowRect.maxY))
                    cg.addLine(to: CGPoint(x: margin + contentWidth, y: rowRect.maxY))
                    cg.strokePath()
                    cg.restoreGState()

                    cursorY += rowH
                }

                // Savings summary bar
                ensureSpace(32)
                let summaryRect = CGRect(x: margin, y: cursorY + 6, width: contentWidth, height: 26)
                let summaryPath = UIBezierPath(roundedRect: summaryRect, cornerRadius: 6)
                emeraldBg.setFill()
                summaryPath.fill()

                let sumLabelAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 9.5, weight: .bold),
                    .foregroundColor: emerald,
                    .paragraphStyle: leftStyle
                ]
                L10n.tr("Total Annual Savings", locale: locale).draw(
                    in: CGRect(x: margin + 10, y: summaryRect.minY + 6, width: contentWidth - 150, height: 14),
                    withAttributes: sumLabelAttrs
                )

                let sumValAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .bold),
                    .foregroundColor: emerald,
                    .paragraphStyle: rightStyle
                ]
                CurrencyFormatting.format(savedTotal, currencyCode: base, locale: locale).draw(
                    in: CGRect(x: margin + contentWidth - 140, y: summaryRect.minY + 6, width: 130, height: 15),
                    withAttributes: sumValAttrs
                )
                cursorY = summaryRect.maxY + 8
            }

            // Draw footer on final page
            drawFooter(on: context.cgContext)
        }
        #else
        return Data()
        #endif
    }

    public static func writePDFFile(
        items: [SubscriptionItem],
        baseCurrency: String,
        overrides: [String: Decimal] = [:],
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        let data = makePDFData(items: items, baseCurrency: baseCurrency, overrides: overrides, locale: locale)
        let filename = "SubWard-Report-\(fileDateStamp()).pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
        return url
    }

    // MARK: - Pure-Swift OpenXML Excel (.xlsx) Export

    public static func makeXLSXData(
        items: [SubscriptionItem],
        baseCurrency: String,
        overrides: [String: Decimal] = [:],
        locale: Locale = L10n.activeLocale
    ) -> Data {
        let base = baseCurrency.uppercased()
        let converter = CurrencyConverter.shared
        let baseNumberStyle = CurrencyFormatting.isZeroDecimalDisplay(base) ? 6 : 2
        let summaryNumberStyle = CurrencyFormatting.isZeroDecimalDisplay(base) ? 7 : 4

        let dateFmt = DateFormatter()
        dateFmt.locale = Locale(identifier: "en_US_POSIX")
        dateFmt.dateFormat = "yyyy-MM-dd"

        let sortedItems = items.sorted { lhs, rhs in
            let rank: (SubscriptionStatus) -> Int = { status in
                switch status {
                case .trial: return 0
                case .active: return 1
                case .paused: return 2
                case .canceled: return 3
                }
            }
            if rank(lhs.status) != rank(rhs.status) {
                return rank(lhs.status) < rank(rhs.status)
            }
            return lhs.cancelDeadlineDate < rhs.cancelDeadlineDate
        }

        var sheetXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
          <cols>
            <col min="1" max="1" width="24" customWidth="1"/>
            <col min="2" max="2" width="14" customWidth="1"/>
            <col min="3" max="3" width="20" customWidth="1"/>
            <col min="4" max="4" width="16" customWidth="1"/>
            <col min="5" max="5" width="18" customWidth="1"/>
            <col min="6" max="6" width="14" customWidth="1"/>
            <col min="7" max="7" width="10" customWidth="1"/>
            <col min="8" max="8" width="18" customWidth="1"/>
            <col min="9" max="9" width="18" customWidth="1"/>
            <col min="10" max="10" width="14" customWidth="1"/>
            <col min="11" max="11" width="14" customWidth="1"/>
            <col min="12" max="12" width="18" customWidth="1"/>
            <col min="13" max="13" width="32" customWidth="1"/>
          </cols>
          <sheetData>
        """

        let headers: [String] = [
            L10n.tr("Name", locale: locale),
            L10n.tr("Status", locale: locale),
            L10n.tr("Category", locale: locale),
            L10n.tr("Billing Cycle", locale: locale),
            L10n.tr("Billing Platform", locale: locale),
            L10n.tr("Amount", locale: locale),
            L10n.tr("Currency", locale: locale),
            L10n.tr("Monthly (%@)", locale: locale, arguments: [base]),
            L10n.tr("Yearly (%@)", locale: locale, arguments: [base]),
            L10n.tr("Next Renewal", locale: locale),
            L10n.tr("Trial End", locale: locale),
            L10n.tr("Payment Method", locale: locale),
            L10n.tr("Notes", locale: locale)
        ]

        // Row 1: Styled Header Row
        sheetXML += "\n    <row r=\"1\" ht=\"22\" customHeight=\"1\">"
        for (colIdx, header) in headers.enumerated() {
            let ref = "\(xlsxColumnLetter(colIdx))1"
            sheetXML += xlsxInlineStringCell(ref: ref, value: header, style: 1)
        }
        sheetXML += "</row>"

        var monthlySum = Decimal(0)
        var yearlySum = Decimal(0)
        var activeAndTrialCount = 0
        var savedAnnualSum = Decimal(0)

        for (index, item) in sortedItems.enumerated() {
            let rowNum = index + 2
            let isActiveSpend = item.status == .active || item.status == .trial
            if isActiveSpend {
                activeAndTrialCount += 1
            }

            let monthlyBase: Decimal
            let yearlyBase: Decimal
            if isActiveSpend {
                monthlyBase = converter.convert(item.monthlyNormalizedAmount, from: item.currencyCode, to: base, overrides: overrides)
                yearlyBase = converter.convert(item.yearlyNormalizedAmount, from: item.currencyCode, to: base, overrides: overrides)
                monthlySum += monthlyBase
                yearlySum += yearlyBase
            } else {
                monthlyBase = 0
                yearlyBase = 0
                if item.status == .canceled {
                    savedAnnualSum += converter.convert(item.savedAnnualAmount, from: item.currencyCode, to: base, overrides: overrides)
                }
            }

            let amountStyle = CurrencyFormatting.isZeroDecimalDisplay(item.currencyCode) ? 6 : 2
            let nextRenewalText = dateFmt.string(from: item.nextRenewalDate)
            let trialEndText = item.trialEndDate.map { dateFmt.string(from: $0) } ?? ""

            sheetXML += "\n    <row r=\"\(rowNum)\">"
            sheetXML += xlsxInlineStringCell(ref: "A\(rowNum)", value: item.name, style: 0)
            sheetXML += xlsxInlineStringCell(ref: "B\(rowNum)", value: L10n.tr(item.status.localizedTitleKey, locale: locale), style: 0)
            sheetXML += xlsxInlineStringCell(ref: "C\(rowNum)", value: L10n.tr(item.category.localizedTitleKey, locale: locale), style: 0)
            sheetXML += xlsxInlineStringCell(ref: "D\(rowNum)", value: L10n.tr(item.billingCycle.localizedTitleKey, locale: locale), style: 0)
            sheetXML += xlsxInlineStringCell(ref: "E\(rowNum)", value: L10n.tr(item.billingPlatform.localizedTitleKey, locale: locale), style: 0)
            sheetXML += xlsxNumberCell(ref: "F\(rowNum)", value: item.amount, style: amountStyle)
            sheetXML += xlsxInlineStringCell(ref: "G\(rowNum)", value: item.currencyCode.uppercased(), style: 0)
            sheetXML += xlsxNumberCell(ref: "H\(rowNum)", value: monthlyBase, style: baseNumberStyle)
            sheetXML += xlsxNumberCell(ref: "I\(rowNum)", value: yearlyBase, style: baseNumberStyle)
            sheetXML += xlsxInlineStringCell(ref: "J\(rowNum)", value: nextRenewalText, style: 0)
            sheetXML += xlsxInlineStringCell(ref: "K\(rowNum)", value: trialEndText, style: 0)
            sheetXML += xlsxInlineStringCell(ref: "L\(rowNum)", value: item.paymentMethodLabel, style: 0)
            sheetXML += xlsxInlineStringCell(ref: "M\(rowNum)", value: item.notes, style: 0)
            sheetXML += "</row>"
        }

        // Summary Totals Block with real Excel SUM formulas
        let lastDataRow = sortedItems.count + 1
        let summaryHeaderRow = lastDataRow + 2
        let monthlyTotalRow = summaryHeaderRow + 1
        let yearlyTotalRow = summaryHeaderRow + 2
        let activeCountRow = summaryHeaderRow + 3
        let savedTotalRow = summaryHeaderRow + 4

        sheetXML += "\n    <row r=\"\(summaryHeaderRow)\">"
        sheetXML += xlsxInlineStringCell(ref: "A\(summaryHeaderRow)", value: L10n.tr("Summary", locale: locale), style: 1)
        sheetXML += xlsxInlineStringCell(ref: "B\(summaryHeaderRow)", value: base, style: 1)
        sheetXML += "</row>"

        sheetXML += "\n    <row r=\"\(monthlyTotalRow)\">"
        sheetXML += xlsxInlineStringCell(ref: "A\(monthlyTotalRow)", value: L10n.tr("Total Monthly Spend (%@)", locale: locale, arguments: [base]), style: 3)
        if !sortedItems.isEmpty {
            sheetXML += xlsxFormulaCell(ref: "B\(monthlyTotalRow)", formula: "SUM(H2:H\(lastDataRow))", cachedValue: monthlySum, style: summaryNumberStyle)
        } else {
            sheetXML += xlsxNumberCell(ref: "B\(monthlyTotalRow)", value: 0, style: summaryNumberStyle)
        }
        sheetXML += "</row>"

        sheetXML += "\n    <row r=\"\(yearlyTotalRow)\">"
        sheetXML += xlsxInlineStringCell(ref: "A\(yearlyTotalRow)", value: L10n.tr("Total Yearly Spend (%@)", locale: locale, arguments: [base]), style: 3)
        if !sortedItems.isEmpty {
            sheetXML += xlsxFormulaCell(ref: "B\(yearlyTotalRow)", formula: "SUM(I2:I\(lastDataRow))", cachedValue: yearlySum, style: summaryNumberStyle)
        } else {
            sheetXML += xlsxNumberCell(ref: "B\(yearlyTotalRow)", value: 0, style: summaryNumberStyle)
        }
        sheetXML += "</row>"

        sheetXML += "\n    <row r=\"\(activeCountRow)\">"
        sheetXML += xlsxInlineStringCell(ref: "A\(activeCountRow)", value: L10n.tr("Active Items", locale: locale), style: 3)
        sheetXML += xlsxNumberCell(ref: "B\(activeCountRow)", value: Decimal(activeAndTrialCount), style: 5)
        sheetXML += "</row>"

        sheetXML += "\n    <row r=\"\(savedTotalRow)\">"
        sheetXML += xlsxInlineStringCell(ref: "A\(savedTotalRow)", value: L10n.tr("Money Saved So Far (%@)", locale: locale, arguments: [base]), style: 3)
        sheetXML += xlsxNumberCell(ref: "B\(savedTotalRow)", value: savedAnnualSum, style: summaryNumberStyle)
        sheetXML += "</row>"

        sheetXML += "\n  </sheetData>\n</worksheet>\n"

        let contentTypesXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
          <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
          <Default Extension="xml" ContentType="application/xml"/>
          <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
          <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
          <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
        </Types>
        """

        let rootRelsXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
        </Relationships>
        """

        let workbookXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
          <sheets>
            <sheet name="Subscriptions" sheetId="1" r:id="rId1"/>
          </sheets>
        </workbook>
        """

        let workbookRelsXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
          <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
          <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
        </Relationships>
        """

        let stylesXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
          <fonts count="3">
            <font><sz val="11"/><color rgb="FF0F172A"/><name val="Calibri"/></font>
            <font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>
            <font><b/><sz val="11"/><color rgb="FF0F172A"/><name val="Calibri"/></font>
          </fonts>
          <fills count="4">
            <fill><patternFill patternType="none"/></fill>
            <fill><patternFill patternType="gray125"/></fill>
            <fill><patternFill patternType="solid"><fgColor rgb="FF1D4ED8"/><bgColor indexed="64"/></patternFill></fill>
            <fill><patternFill patternType="solid"><fgColor rgb="FFEFF6FF"/><bgColor indexed="64"/></patternFill></fill>
          </fills>
          <borders count="2">
            <border><left/><right/><top/><bottom/><diagonal/></border>
            <border>
              <left style="thin"><color rgb="FFE2E8F0"/></left>
              <right style="thin"><color rgb="FFE2E8F0"/></right>
              <top style="thin"><color rgb="FFE2E8F0"/></top>
              <bottom style="thin"><color rgb="FFE2E8F0"/></bottom>
              <diagonal/>
            </border>
          </borders>
          <cellStyleXfs count="1">
            <xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>
          </cellStyleXfs>
          <cellXfs count="8">
            <xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>
            <xf numFmtId="0" fontId="1" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>
            <xf numFmtId="4" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>
            <xf numFmtId="0" fontId="2" fillId="3" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>
            <xf numFmtId="4" fontId="2" fillId="3" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1"/>
            <xf numFmtId="3" fontId="2" fillId="3" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1"/>
            <xf numFmtId="3" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>
            <xf numFmtId="3" fontId="2" fillId="3" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1"/>
          </cellXfs>
          <cellStyles count="1">
            <cellStyle name="Normal" xfId="0" builtinId="0"/>
          </cellStyles>
        </styleSheet>
        """

        let entries: [(path: String, data: Data)] = [
            ("[Content_Types].xml", Data(contentTypesXML.utf8)),
            ("_rels/.rels", Data(rootRelsXML.utf8)),
            ("xl/workbook.xml", Data(workbookXML.utf8)),
            ("xl/_rels/workbook.xml.rels", Data(workbookRelsXML.utf8)),
            ("xl/styles.xml", Data(stylesXML.utf8)),
            ("xl/worksheets/sheet1.xml", Data(sheetXML.utf8))
        ]

        return buildStoreZIPArchive(entries: entries)
    }

    public static func writeXLSXFile(
        items: [SubscriptionItem],
        baseCurrency: String,
        overrides: [String: Decimal] = [:],
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        let data = makeXLSXData(items: items, baseCurrency: baseCurrency, overrides: overrides, locale: locale)
        let filename = "SubWard-Subscriptions-\(fileDateStamp()).xlsx"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
        return url
    }

    // MARK: - XLSX XML Helpers

    private static func xlsxColumnLetter(_ zeroBasedIndex: Int) -> String {
        var idx = zeroBasedIndex
        var result = ""
        repeat {
            let remainder = idx % 26
            if let scalar = UnicodeScalar(65 + remainder) {
                result = String(Character(scalar)) + result
            }
            idx = (idx / 26) - 1
        } while idx >= 0
        return result
    }

    private static func xlsxEscapeXML(_ text: String) -> String {
        var sanitized = ""
        sanitized.reserveCapacity(text.count)
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x26: sanitized += "&amp;"
            case 0x3C: sanitized += "&lt;"
            case 0x3E: sanitized += "&gt;"
            case 0x22: sanitized += "&quot;"
            case 0x27: sanitized += "&apos;"
            case 0x09, 0x0A, 0x0D:
                sanitized.unicodeScalars.append(scalar)
            case 0x00...0x1F:
                continue // Strip invalid XML 1.0 control characters
            default:
                sanitized.unicodeScalars.append(scalar)
            }
        }
        return sanitized
    }

    private static func xlsxInlineStringCell(ref: String, value: String, style: Int) -> String {
        let escaped = xlsxEscapeXML(value)
        return "<c r=\"\(ref)\" t=\"inlineStr\" s=\"\(style)\"><is><t xml:space=\"preserve\">\(escaped)</t></is></c>"
    }

    private static func xlsxNumberCell(ref: String, value: Decimal, style: Int) -> String {
        let num = NSDecimalNumber(decimal: value).stringValue
        return "<c r=\"\(ref)\" s=\"\(style)\"><v>\(num)</v></c>"
    }

    private static func xlsxFormulaCell(ref: String, formula: String, cachedValue: Decimal, style: Int) -> String {
        let num = NSDecimalNumber(decimal: cachedValue).stringValue
        return "<c r=\"\(ref)\" s=\"\(style)\"><f>\(xlsxEscapeXML(formula))</f><v>\(num)</v></c>"
    }

    // MARK: - Pure-Swift Uncompressed STORE ZIP Writer (IEEE CRC32)

    private static let crc32Table: [UInt32] = {
        (0..<256).map { i -> UInt32 in
            var c = UInt32(i)
            for _ in 0..<8 {
                if (c & 1) != 0 {
                    c = 0xEDB8_8320 ^ (c >> 1)
                } else {
                    c >>= 1
                }
            }
            return c
        }
    }()

    private static func ieeeCRC32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            let index = Int((crc ^ UInt32(byte)) & 0xFF)
            crc = crc32Table[index] ^ (crc >> 8)
        }
        return crc ^ 0xFFFF_FFFF
    }

    private static func buildStoreZIPArchive(entries: [(path: String, data: Data)]) -> Data {
        var archive = Data()
        var centralDirectory = Data()

        let (dosTime, dosDate) = currentDOSTimeAndDate()

        for entry in entries {
            let nameData = Data(entry.path.utf8)
            let contentData = entry.data
            let crc = ieeeCRC32(contentData)
            let size = UInt32(contentData.count)
            let localHeaderOffset = UInt32(archive.count)

            // Local File Header
            appendLE32(&archive, 0x0403_4B50) // Signature
            appendLE16(&archive, 20)          // Version needed to extract (2.0)
            appendLE16(&archive, 0x0800)      // UTF-8 filename flag
            appendLE16(&archive, 0)           // Compression method: STORE
            appendLE16(&archive, dosTime)
            appendLE16(&archive, dosDate)
            appendLE32(&archive, crc)
            appendLE32(&archive, size)        // Compressed size
            appendLE32(&archive, size)        // Uncompressed size
            appendLE16(&archive, UInt16(nameData.count))
            appendLE16(&archive, 0)           // Extra field length
            archive.append(nameData)
            archive.append(contentData)

            // Central Directory File Header
            appendLE32(&centralDirectory, 0x0201_4B50) // Signature
            appendLE16(&centralDirectory, 20)          // Version made by
            appendLE16(&centralDirectory, 20)          // Version needed
            appendLE16(&centralDirectory, 0x0800)      // UTF-8 filename flag
            appendLE16(&centralDirectory, 0)           // Compression method: STORE
            appendLE16(&centralDirectory, dosTime)
            appendLE16(&centralDirectory, dosDate)
            appendLE32(&centralDirectory, crc)
            appendLE32(&centralDirectory, size)
            appendLE32(&centralDirectory, size)
            appendLE16(&centralDirectory, UInt16(nameData.count))
            appendLE16(&centralDirectory, 0)           // Extra length
            appendLE16(&centralDirectory, 0)           // Comment length
            appendLE16(&centralDirectory, 0)           // Disk number start
            appendLE16(&centralDirectory, 0)           // Internal file attributes
            appendLE32(&centralDirectory, 0)           // External file attributes
            appendLE32(&centralDirectory, localHeaderOffset)
            centralDirectory.append(nameData)
        }

        let centralDirOffset = UInt32(archive.count)
        let centralDirSize = UInt32(centralDirectory.count)
        archive.append(centralDirectory)

        // End of Central Directory Record (EOCD)
        appendLE32(&archive, 0x0605_4B50)
        appendLE16(&archive, 0)                        // Disk number
        appendLE16(&archive, 0)                        // Central dir start disk
        appendLE16(&archive, UInt16(entries.count))    // Entries on this disk
        appendLE16(&archive, UInt16(entries.count))    // Total entries
        appendLE32(&archive, centralDirSize)
        appendLE32(&archive, centralDirOffset)
        appendLE16(&archive, 0)                        // ZIP comment length

        return archive
    }

    private static func appendLE16(_ data: inout Data, _ value: UInt16) {
        var v = value.littleEndian
        withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
    }

    private static func appendLE32(_ data: inout Data, _ value: UInt32) {
        var v = value.littleEndian
        withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
    }

    private static func currentDOSTimeAndDate() -> (UInt16, UInt16) {
        let cal = Calendar(identifier: .gregorian)
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: Date())
        let year = max(1980, min(2107, comps.year ?? 2026))
        let month = max(1, min(12, comps.month ?? 1))
        let day = max(1, min(31, comps.day ?? 1))
        let hour = max(0, min(23, comps.hour ?? 0))
        let minute = max(0, min(59, comps.minute ?? 0))
        let second = max(0, min(59, comps.second ?? 0))

        let dosTime = UInt16((hour << 11) | (minute << 5) | (second / 2))
        let dosDate = UInt16(((year - 1980) << 9) | (month << 5) | day)
        return (dosTime, dosDate)
    }

    // MARK: - General Helpers

    private static func escapeCSVField(_ field: String, guardFormula: Bool = false) -> String {
        var value = field
        if guardFormula, let first = value.first, "=+-@".contains(first) {
            value = "'" + value
        }
        let needsQuoting = value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r")
        if needsQuoting {
            let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return value
    }

    private static func fileDateStamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
}
