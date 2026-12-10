import Foundation
import SwiftData
import UIKit

public enum DemoDataSeeder {
    private struct SyntheticTextLine {
        let text: String
        let x: CGFloat
        let y: CGFloat
        let fontSize: CGFloat
        let bold: Bool
        let color: UIColor
    }

    @MainActor
    @discardableResult
    public static func seedIfNeeded(
        into context: ModelContext,
        locale: Locale = L10n.activeLocale,
        storage: DocumentStorageService = .shared,
        forceReset: Bool = false
    ) -> Int {
        let existingDocs = (try? context.fetch(FetchDescriptor<ScannedDocument>())) ?? []
        let existingFolders = (try? context.fetch(FetchDescriptor<ScanFolder>())) ?? []

        if forceReset {
            for doc in existingDocs where doc.isDemo {
                storage.deleteFiles(for: doc)
                context.delete(doc)
            }
            try? context.save()
        } else if existingDocs.contains(where: \.isDemo) {
            return 0
        }

        let workFolder = existingFolders.first(where: { $0.name == L10n.tr("Work & Invoices", locale: locale) })
            ?? createFolder(
                name: L10n.tr("Work & Invoices", locale: locale),
                iconName: "briefcase.fill",
                colorHex: "#1D4ED8",
                sortOrder: 0,
                context: context
            )

        let personalFolder = existingFolders.first(where: { $0.name == L10n.tr("Personal & IDs", locale: locale) })
            ?? createFolder(
                name: L10n.tr("Personal & IDs", locale: locale),
                iconName: "person.text.rectangle.fill",
                colorHex: "#059669",
                sortOrder: 1,
                context: context
            )

        let now = Date()
        var insertedCount = 0

        // 1. Northstar Cloud Invoice (2 pages)
        let invoiceDoc = ScannedDocument(
            title: L10n.tr("Northstar Cloud Invoice #INV-2026-0418", locale: locale),
            notes: L10n.tr("Q4 infrastructure billing & software audit receipt", locale: locale),
            tags: ["Invoice", "Tax 2026", "Northstar"],
            defaultFilter: .crispDocument,
            isDemo: true,
            isFavorite: true,
            createdAt: now.addingTimeInterval(-86_400 * 3),
            updatedAt: now.addingTimeInterval(-3_600 * 4),
            folder: workFolder
        )
        context.insert(invoiceDoc)

        let invoicePages: [(title: String, lines: [SyntheticTextLine])] = [
            ("INVOICE", invoicePage1Lines()),
            ("REMITTANCE", invoicePage2Lines())
        ]
        for (idx, spec) in invoicePages.enumerated() {
            if let page = buildSeededPage(
                pageIndex: idx,
                size: CGSize(width: 1240, height: 1754),
                headerBadge: spec.title,
                accentColor: UIColor(red: 0.11, green: 0.31, blue: 0.85, alpha: 1),
                lines: spec.lines,
                filter: .crispDocument,
                storage: storage,
                document: invoiceDoc
            ) {
                context.insert(page)
                invoiceDoc.pages.append(page)
            }
        }
        insertedCount += 1

        // 2. Residential Lease Agreement (2 pages)
        let leaseDoc = ScannedDocument(
            title: L10n.tr("Residential Lease Agreement", locale: locale),
            notes: L10n.tr("12-month apartment lease with deposit schedule", locale: locale),
            tags: ["Contract", "Lease", "Housing"],
            defaultFilter: .magicColor,
            isDemo: true,
            isFavorite: false,
            createdAt: now.addingTimeInterval(-86_400 * 7),
            updatedAt: now.addingTimeInterval(-86_400 * 2),
            folder: personalFolder
        )
        context.insert(leaseDoc)

        let leasePages: [(title: String, lines: [SyntheticTextLine])] = [
            ("AGREEMENT", leasePage1Lines()),
            ("TERMS", leasePage2Lines())
        ]
        for (idx, spec) in leasePages.enumerated() {
            if let page = buildSeededPage(
                pageIndex: idx,
                size: CGSize(width: 1240, height: 1754),
                headerBadge: spec.title,
                accentColor: UIColor(red: 0.02, green: 0.59, blue: 0.41, alpha: 1),
                lines: spec.lines,
                filter: .magicColor,
                storage: storage,
                document: leaseDoc
            ) {
                context.insert(page)
                leaseDoc.pages.append(page)
            }
        }
        insertedCount += 1

        // 3. Blue Bottle Coffee Receipt (1 page)
        let receiptDoc = ScannedDocument(
            title: L10n.tr("Blue Bottle Coffee Receipt", locale: locale),
            notes: L10n.tr("Client meeting expense receipt", locale: locale),
            tags: ["Receipt", "Expense", "Coffee"],
            defaultFilter: .crispDocument,
            isDemo: true,
            isFavorite: false,
            createdAt: now.addingTimeInterval(-86_400),
            updatedAt: now.addingTimeInterval(-1_800),
            folder: workFolder
        )
        context.insert(receiptDoc)

        if let receiptPage = buildSeededPage(
            pageIndex: 0,
            size: CGSize(width: 900, height: 1320),
            headerBadge: "RECEIPT",
            accentColor: UIColor(red: 0.85, green: 0.47, blue: 0.02, alpha: 1),
            lines: receiptPageLines(),
            filter: .crispDocument,
            storage: storage,
            document: receiptDoc
        ) {
            context.insert(receiptPage)
            receiptDoc.pages.append(receiptPage)
        }
        insertedCount += 1

        try? context.save()
        return insertedCount
    }

    /// Creates a crisp synthetic sample document on demand (e.g., from Simulator scan fallback).
    @MainActor
    public static func createQuickSampleDocument(
        into context: ModelContext,
        filter: ScanFilterPreset = .magicColor,
        locale: Locale = L10n.activeLocale,
        storage: DocumentStorageService = .shared
    ) -> ScannedDocument {
        let now = Date()
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("MMMdHm")
        let stamp = formatter.string(from: now)

        let doc = ScannedDocument(
            title: L10n.tr("Sample Scan — %@", locale: locale, arguments: [stamp]),
            notes: L10n.tr("Captured offline with VaultScan sample generator", locale: locale),
            tags: ["Sample", "Offline"],
            defaultFilter: filter,
            isDemo: false,
            isFavorite: false,
            createdAt: now,
            updatedAt: now
        )
        context.insert(doc)

        let lines: [SyntheticTextLine] = [
            SyntheticTextLine(text: "VAULTSCAN OFFLINE VERIFICATION", x: 90, y: 180, fontSize: 40, bold: true, color: .black),
            SyntheticTextLine(text: "Document ID: VSC-\(Int(now.timeIntervalSince1970) % 100_000)", x: 90, y: 270, fontSize: 28, bold: false, color: .darkGray),
            SyntheticTextLine(text: "Timestamp: \(stamp)", x: 90, y: 325, fontSize: 28, bold: false, color: .darkGray),
            SyntheticTextLine(text: "Storage: 100% On-Device Encrypted Sandbox", x: 90, y: 420, fontSize: 30, bold: true, color: .black),
            SyntheticTextLine(text: "OCR Engine: Apple Vision VNRecognizeTextRequest", x: 90, y: 480, fontSize: 28, bold: false, color: .black),
            SyntheticTextLine(text: "PDF Pipeline: Zero Watermarks · Searchable Layer", x: 90, y: 540, fontSize: 28, bold: false, color: .black),
            SyntheticTextLine(text: "Total Verified Amount: $425.00", x: 90, y: 660, fontSize: 34, bold: true, color: .black)
        ]

        if let page = buildSeededPage(
            pageIndex: 0,
            size: CGSize(width: 1240, height: 1754),
            headerBadge: "OFFLINE SCAN",
            accentColor: UIColor(red: 0.11, green: 0.31, blue: 0.85, alpha: 1),
            lines: lines,
            filter: filter,
            storage: storage,
            document: doc
        ) {
            context.insert(page)
            doc.pages.append(page)
        }
        try? context.save()
        return doc
    }

    @MainActor
    private static func createFolder(
        name: String,
        iconName: String,
        colorHex: String,
        sortOrder: Int,
        context: ModelContext
    ) -> ScanFolder {
        let folder = ScanFolder(
            name: name,
            iconName: iconName,
            colorHex: colorHex,
            sortOrder: sortOrder
        )
        context.insert(folder)
        return folder
    }

    private static func buildSeededPage(
        pageIndex: Int,
        size: CGSize,
        headerBadge: String,
        accentColor: UIColor,
        lines: [SyntheticTextLine],
        filter: ScanFilterPreset,
        storage: DocumentStorageService,
        document: ScannedDocument
    ) -> ScannedPage? {
        let pageID = UUID()
        let rendered = renderSyntheticDocumentImage(
            size: size,
            headerBadge: headerBadge,
            accentColor: accentColor,
            lines: lines
        )

        guard let saved = try? storage.savePageImage(rendered.image, pageID: pageID) else {
            return nil
        }

        let fullText = lines.map(\.text).joined(separator: "\n")
        return ScannedPage(
            id: pageID,
            pageIndex: pageIndex,
            imageFileName: saved.imageFileName,
            thumbnailFileName: saved.thumbnailFileName,
            filterPreset: filter,
            rotationDegrees: 0,
            ocrText: fullText,
            ocrBlocks: rendered.blocks,
            ocrUpdatedAt: Date(),
            document: document
        )
    }

    private static func renderSyntheticDocumentImage(
        size: CGSize,
        headerBadge: String,
        accentColor: UIColor,
        lines: [SyntheticTextLine]
    ) -> (image: UIImage, blocks: [OCRTextBlock]) {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)

        var blocks: [OCRTextBlock] = []
        let image = renderer.image { ctx in
            // Warm archival paper tone so Magic Color & Crisp Document filters visibly whiten & sharpen
            UIColor(red: 0.965, green: 0.960, blue: 0.945, alpha: 1.0).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            // Outer archival frame & header strip
            let margin: CGFloat = 54
            let frameRect = CGRect(
                x: margin,
                y: margin,
                width: size.width - margin * 2,
                height: size.height - margin * 2
            )
            UIColor.white.setFill()
            ctx.fill(frameRect)

            ctx.cgContext.setStrokeColor(UIColor(white: 0.84, alpha: 1).cgColor)
            ctx.cgContext.setLineWidth(2)
            ctx.cgContext.stroke(frameRect)

            // Header accent bar
            let headerRect = CGRect(x: margin, y: margin, width: frameRect.width, height: 18)
            accentColor.setFill()
            ctx.fill(headerRect)

            // Badge pill
            let badgeAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 22, weight: .bold),
                .foregroundColor: accentColor
            ]
            (headerBadge as NSString).draw(at: CGPoint(x: margin + 36, y: margin + 42), withAttributes: badgeAttrs)

            // Divider rule
            ctx.cgContext.setStrokeColor(UIColor(white: 0.88, alpha: 1).cgColor)
            ctx.cgContext.setLineWidth(2)
            ctx.cgContext.move(to: CGPoint(x: margin + 36, y: margin + 90))
            ctx.cgContext.addLine(to: CGPoint(x: size.width - margin - 36, y: margin + 90))
            ctx.cgContext.strokePath()

            for line in lines {
                let font = UIFont.systemFont(ofSize: line.fontSize, weight: line.bold ? .bold : .regular)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: line.color
                ]
                let ns = line.text as NSString
                let textSize = ns.size(withAttributes: attrs)
                let drawPoint = CGPoint(x: line.x, y: line.y)
                ns.draw(at: drawPoint, withAttributes: attrs)

                // Convert top-left UIKit rect to Vision bottom-left normalized rect
                let nx = Double(drawPoint.x / size.width)
                let nw = Double(min(size.width - drawPoint.x, textSize.width) / size.width)
                let nh = Double(textSize.height / size.height)
                let ny = 1.0 - Double((drawPoint.y + textSize.height) / size.height)
                blocks.append(
                    OCRTextBlock(
                        text: line.text,
                        x: nx,
                        y: ny,
                        width: nw,
                        height: nh,
                        confidence: 0.99
                    )
                )
            }
        }
        return (image, blocks)
    }

    private static func invoicePage1Lines() -> [SyntheticTextLine] {
        [
            SyntheticTextLine(text: "NORTHSTAR CLOUD INFRASTRUCTURE INC.", x: 90, y: 190, fontSize: 40, bold: true, color: .black),
            SyntheticTextLine(text: "Invoice Number: INV-2026-0418", x: 90, y: 265, fontSize: 28, bold: true, color: .darkGray),
            SyntheticTextLine(text: "Issue Date: December 10, 2026   |   Due: Net 30", x: 90, y: 315, fontSize: 26, bold: false, color: .darkGray),
            SyntheticTextLine(text: "Bill To: HelpfulBench Studio LLC · San Francisco, CA", x: 90, y: 405, fontSize: 28, bold: false, color: .black),
            SyntheticTextLine(text: "1. Dedicated Compute Cluster (Annual) .......... $890.00", x: 90, y: 530, fontSize: 28, bold: false, color: .black),
            SyntheticTextLine(text: "2. Encrypted Backup Storage 2TB ............... $210.00", x: 90, y: 590, fontSize: 28, bold: false, color: .black),
            SyntheticTextLine(text: "3. Security Compliance Audit .................. $140.00", x: 90, y: 650, fontSize: 28, bold: false, color: .black),
            SyntheticTextLine(text: "Subtotal: $1,240.00", x: 90, y: 780, fontSize: 30, bold: false, color: .darkGray),
            SyntheticTextLine(text: "Estimated Tax (8.0%): $99.20", x: 90, y: 835, fontSize: 30, bold: false, color: .darkGray),
            SyntheticTextLine(text: "TOTAL DUE: $1,339.20 USD", x: 90, y: 920, fontSize: 38, bold: true, color: .black),
            SyntheticTextLine(text: "Thank you for scanning offline with VaultScan.", x: 90, y: 1510, fontSize: 24, bold: false, color: .gray)
        ]
    }

    private static func invoicePage2Lines() -> [SyntheticTextLine] {
        [
            SyntheticTextLine(text: "PAYMENT REMITTANCE & TERMS", x: 90, y: 190, fontSize: 38, bold: true, color: .black),
            SyntheticTextLine(text: "Reference: INV-2026-0418 / PO-88412", x: 90, y: 270, fontSize: 28, bold: false, color: .darkGray),
            SyntheticTextLine(text: "ACH Routing: 121000358   Account Ending: 7819", x: 90, y: 360, fontSize: 28, bold: false, color: .black),
            SyntheticTextLine(text: "All invoices include itemized tax breakdown.", x: 90, y: 450, fontSize: 26, bold: false, color: .black),
            SyntheticTextLine(text: "Support Contact: billing@northstarcloud.net", x: 90, y: 515, fontSize: 26, bold: false, color: .darkGray),
            SyntheticTextLine(text: "Authorized Signature Required Below:", x: 90, y: 1260, fontSize: 26, bold: true, color: .darkGray)
        ]
    }

    private static func leasePage1Lines() -> [SyntheticTextLine] {
        [
            SyntheticTextLine(text: "RESIDENTIAL LEASE AGREEMENT", x: 90, y: 190, fontSize: 40, bold: true, color: .black),
            SyntheticTextLine(text: "Property: 480 Market Street, Apt 9B, San Francisco", x: 90, y: 270, fontSize: 28, bold: false, color: .darkGray),
            SyntheticTextLine(text: "Landlord: Pacific Archival Properties LLC", x: 90, y: 360, fontSize: 28, bold: false, color: .black),
            SyntheticTextLine(text: "Tenant: Alex Nguyen", x: 90, y: 415, fontSize: 28, bold: false, color: .black),
            SyntheticTextLine(text: "Term: January 1, 2027 to December 31, 2027", x: 90, y: 500, fontSize: 28, bold: true, color: .black),
            SyntheticTextLine(text: "Monthly Rent: $2,450.00 due on the 1st of each month", x: 90, y: 575, fontSize: 28, bold: false, color: .black),
            SyntheticTextLine(text: "Security Deposit: $2,450.00 held in escrow", x: 90, y: 635, fontSize: 28, bold: false, color: .black),
            SyntheticTextLine(text: "Utilities: Water and trash included; electricity by tenant.", x: 90, y: 725, fontSize: 26, bold: false, color: .darkGray)
        ]
    }

    private static func leasePage2Lines() -> [SyntheticTextLine] {
        [
            SyntheticTextLine(text: "COVENANTS & SIGNATURES", x: 90, y: 190, fontSize: 38, bold: true, color: .black),
            SyntheticTextLine(text: "1. Quiet enjoyment hours between 10:00 PM and 7:00 AM.", x: 90, y: 280, fontSize: 26, bold: false, color: .black),
            SyntheticTextLine(text: "2. Written notice required 30 days prior to renewal.", x: 90, y: 345, fontSize: 26, bold: false, color: .black),
            SyntheticTextLine(text: "3. Renter insurance policy minimum $100,000 liability.", x: 90, y: 410, fontSize: 26, bold: false, color: .black),
            SyntheticTextLine(text: "Tenant Signature:", x: 90, y: 1240, fontSize: 28, bold: true, color: .darkGray)
        ]
    }

    private static func receiptPageLines() -> [SyntheticTextLine] {
        [
            SyntheticTextLine(text: "BLUE BOTTLE COFFEE", x: 90, y: 185, fontSize: 36, bold: true, color: .black),
            SyntheticTextLine(text: "66 Mint St · San Francisco, CA", x: 90, y: 240, fontSize: 24, bold: false, color: .darkGray),
            SyntheticTextLine(text: "Order #4082 · Dec 10, 2026 09:14 AM", x: 90, y: 310, fontSize: 24, bold: false, color: .darkGray),
            SyntheticTextLine(text: "1x Gibraltar Espresso .............. $4.75", x: 90, y: 420, fontSize: 26, bold: false, color: .black),
            SyntheticTextLine(text: "1x Iced Oat Milk Latte ............. $6.50", x: 90, y: 480, fontSize: 26, bold: false, color: .black),
            SyntheticTextLine(text: "1x Almond Croissant ................ $5.25", x: 90, y: 540, fontSize: 26, bold: false, color: .black),
            SyntheticTextLine(text: "Subtotal: $16.50   Tax: $1.25   Tip: $1.00", x: 90, y: 660, fontSize: 24, bold: false, color: .darkGray),
            SyntheticTextLine(text: "TOTAL PAID: $18.75", x: 90, y: 740, fontSize: 34, bold: true, color: .black),
            SyntheticTextLine(text: "Visa Contactless **** 4242 · Approved", x: 90, y: 825, fontSize: 24, bold: false, color: .darkGray)
        ]
    }
}
