import PDFKit
import XCTest
@testable import SubscriptionTracker

final class ExportServiceTests: XCTestCase {
    func testCSVEscapingFormulaGuardAndHeaders() throws {
        let item = SubscriptionItem(
            name: "=Netflix, \"4K\" Plan",
            category: .streaming,
            amount: Decimal(string: "22.99")!,
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .active,
            billingPlatform: .directWeb,
            notes: "+Shared with family\nLine 2"
        )

        let csv = ExportService.makeCSVString(items: [item], baseCurrency: "USD")
        XCTAssertTrue(csv.hasPrefix("ID,Name,Category,Status,Amount,Currency,Cycle,MonthlyEquivalent(USD)"))
        XCTAssertTrue(csv.contains("\"'=Netflix, \"\"4K\"\" Plan\""))
        XCTAssertTrue(csv.contains("\"'+Shared with family\nLine 2\""))

        let url = try ExportService.writeCSVFile(items: [item], baseCurrency: "USD")
        XCTAssertTrue(url.lastPathComponent.hasPrefix("SubWard-Subscriptions-"))
        let readBack = try String(contentsOf: url, encoding: .utf8)
        XCTAssertEqual(readBack, csv)
    }

    func testJSONBackupRoundTripAndSanitization() throws {
        let trialEnd = Date(timeIntervalSince1970: 1_797_000_000)
        let original = SubscriptionItem(
            name: "Claude Pro",
            templateID: "claude-pro",
            category: .aiProductivity,
            amount: Decimal(string: "20.00")!,
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .trial,
            billingPlatform: .appleAppStore,
            nextRenewalDate: trialEnd,
            trialEndDate: trialEnd,
            reminderOffsetsMinutes: [4320, 1440, 120],
            iconSymbol: "brain.head.profile",
            brandColorHex: "#D97757",
            cancelURLString: "https://claude.ai/settings/billing",
            paymentMethodLabel: "Apple Pay",
            notes: "Testing JSON restore"
        )

        let data = try ExportService.makeJSONData(items: [original], baseCurrency: "USD")
        let decodedDTOs = try ExportService.decodeJSONBackup(data)
        XCTAssertEqual(decodedDTOs.count, 1)

        let restored = decodedDTOs[0].toSubscriptionItem()
        XCTAssertEqual(restored.id, original.id)
        XCTAssertEqual(restored.name, original.name)
        XCTAssertEqual(restored.amount, original.amount)
        XCTAssertEqual(restored.currencyCode, "USD")
        XCTAssertEqual(restored.status, .trial)
        XCTAssertEqual(restored.billingPlatform, .appleAppStore)
        XCTAssertEqual(restored.reminderOffsetsMinutes, [4320, 1440, 120])
        XCTAssertEqual(restored.notes, "Testing JSON restore")

        // Verify duplicate IDs and blank names inside a JSON backup are deduplicated/dropped
        let blankItem = SubscriptionItem(name: "   ", amount: Decimal(10))
        let dupData = try ExportService.makeJSONData(items: [original, original, blankItem], baseCurrency: "USD")
        let sanitized = try ExportService.decodeJSONBackup(dupData)
        XCTAssertEqual(sanitized.count, 1)
        XCTAssertEqual(sanitized[0].id, original.id)

        let fileURL = try ExportService.writeJSONFile(items: [original], baseCurrency: "USD")
        XCTAssertTrue(fileURL.lastPathComponent.hasPrefix("SubWard-Backup-"))
        let fileData = try Data(contentsOf: fileURL)
        let fromDisk = try ExportService.decodeJSONBackup(fileData)
        XCTAssertEqual(fromDisk.count, 1)
    }

    func testInvalidJSONThrowsFormatError() {
        let badData = Data("{\"invalid\": true}".utf8)
        XCTAssertThrowsError(try ExportService.decodeJSONBackup(badData)) { error in
            XCTAssertTrue(error is ExportServiceError)
        }
    }

    func testPDFReportGenerationAndMultiPageValidity() throws {
        var items: [SubscriptionItem] = []
        let now = Date()

        // Create 28 items (trials, active, paused, canceled) to verify multi-page PDF layout
        for idx in 1...24 {
            items.append(
                SubscriptionItem(
                    name: "Service \(idx)",
                    category: idx % 2 == 0 ? .streaming : .aiProductivity,
                    amount: Decimal(string: "12.99")!,
                    currencyCode: idx % 3 == 0 ? "EUR" : "USD",
                    billingCycle: idx % 4 == 0 ? .yearly : .monthly,
                    status: idx <= 2 ? .trial : .active,
                    billingPlatform: idx <= 2 ? .appleAppStore : .directWeb,
                    nextRenewalDate: now.addingTimeInterval(TimeInterval(idx * 86_400)),
                    trialEndDate: idx <= 2 ? now.addingTimeInterval(TimeInterval(idx * 86_400)) : nil
                )
            )
        }
        items.append(
            SubscriptionItem(
                name: "Paused Gym",
                category: .healthFitness,
                amount: Decimal(49),
                currencyCode: "USD",
                status: .paused
            )
        )
        let canceled = SubscriptionItem(
            name: "Canceled Audible",
            category: .music,
            amount: Decimal(string: "14.95")!,
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .active
        )
        canceled.markAsCanceled(at: now)
        items.append(canceled)

        let pdfData = ExportService.makePDFData(
            items: items,
            baseCurrency: "USD",
            locale: Locale(identifier: "en_US")
        )

        // Verify %PDF- magic header
        XCTAssertGreaterThan(pdfData.count, 1000)
        let header = String(data: pdfData.prefix(5), encoding: .ascii)
        XCTAssertEqual(header, "%PDF-")

        // Verify PDFKit parses the PDF cleanly with >= 2 pages
        let doc = try XCTUnwrap(PDFDocument(data: pdfData))
        XCTAssertGreaterThanOrEqual(doc.pageCount, 2)
        let fullText = doc.string ?? ""
        XCTAssertTrue(fullText.contains("SubWard"))
        XCTAssertTrue(fullText.contains("Service 1"))
        XCTAssertTrue(fullText.contains("Canceled Audible"))

        // Verify disk write
        let url = try ExportService.writePDFFile(items: Array(items.prefix(3)), baseCurrency: "USD")
        XCTAssertTrue(url.lastPathComponent.hasPrefix("SubWard-Report-"))
        XCTAssertEqual(url.pathExtension, "pdf")
        let diskData = try Data(contentsOf: url)
        let diskDoc = try XCTUnwrap(PDFDocument(data: diskData))
        XCTAssertGreaterThanOrEqual(diskDoc.pageCount, 1)
    }

    func testXLSXGenerationZIPStructureAndValidXML() throws {
        let now = Date()
        let active = SubscriptionItem(
            name: "HBO & Max <4K>",
            category: .streaming,
            amount: Decimal(string: "16.99")!,
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .active,
            billingPlatform: .directWeb,
            nextRenewalDate: now.addingTimeInterval(5 * 86_400),
            paymentMethodLabel: "Visa 4242",
            notes: "Family & Friends"
        )
        let trial = SubscriptionItem(
            name: "Perplexity Pro",
            category: .aiProductivity,
            amount: Decimal(20),
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .trial,
            billingPlatform: .appleAppStore,
            nextRenewalDate: now.addingTimeInterval(2 * 86_400),
            trialEndDate: now.addingTimeInterval(2 * 86_400)
        )
        let canceled = SubscriptionItem(
            name: "Adobe CC",
            category: .aiProductivity,
            amount: Decimal(string: "22.99")!,
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .active
        )
        canceled.markAsCanceled(at: now)

        let xlsxData = ExportService.makeXLSXData(
            items: [active, trial, canceled],
            baseCurrency: "USD",
            locale: Locale(identifier: "en_US")
        )

        // Verify ZIP local file header signature ("PK\u{03}\u{04}")
        XCTAssertGreaterThan(xlsxData.count, 500)
        XCTAssertEqual(Array(xlsxData.prefix(4)), [0x50, 0x4B, 0x03, 0x04])

        // Extract and verify all STORE ZIP entries
        let extracted = try extractStoreZIP(xlsxData)
        let expectedPaths: Set<String> = [
            "[Content_Types].xml",
            "_rels/.rels",
            "xl/workbook.xml",
            "xl/_rels/workbook.xml.rels",
            "xl/styles.xml",
            "xl/worksheets/sheet1.xml"
        ]
        XCTAssertEqual(Set(extracted.keys), expectedPaths)

        // Validate every single XML file parses with XMLParser without error
        for (path, xmlData) in extracted {
            let parser = XMLParser(data: xmlData)
            let delegate = StrictXMLValidator()
            parser.delegate = delegate
            let ok = parser.parse()
            XCTAssertTrue(ok, "Invalid XML in \(path): \(delegate.error?.localizedDescription ?? "unknown")")
        }

        // Verify worksheet content, XML escaping, and Excel SUM formulas
        let sheetData = try XCTUnwrap(extracted["xl/worksheets/sheet1.xml"])
        let sheetXML = try XCTUnwrap(String(data: sheetData, encoding: .utf8))
        XCTAssertTrue(sheetXML.contains("HBO &amp; Max &lt;4K&gt;"))
        XCTAssertTrue(sheetXML.contains("Perplexity Pro"))
        XCTAssertTrue(sheetXML.contains("Adobe CC"))
        XCTAssertTrue(sheetXML.contains("<f>SUM(H2:H4)</f>"))
        XCTAssertTrue(sheetXML.contains("<f>SUM(I2:I4)</f>"))

        // Verify disk write
        let url = try ExportService.writeXLSXFile(items: [active, trial], baseCurrency: "USD")
        XCTAssertTrue(url.lastPathComponent.hasPrefix("SubWard-Subscriptions-"))
        XCTAssertEqual(url.pathExtension, "xlsx")
        let diskData = try Data(contentsOf: url)
        XCTAssertEqual(Array(diskData.prefix(2)), [0x50, 0x4B])
    }

    // MARK: - Minimal STORE ZIP Reader for Test Verification

    private func extractStoreZIP(_ data: Data) throws -> [String: Data] {
        var result: [String: Data] = [:]
        var offset = 0

        func readUInt16(_ idx: Int) -> UInt16 {
            UInt16(data[idx]) | (UInt16(data[idx + 1]) << 8)
        }
        func readUInt32(_ idx: Int) -> UInt32 {
            UInt32(data[idx])
                | (UInt32(data[idx + 1]) << 8)
                | (UInt32(data[idx + 2]) << 16)
                | (UInt32(data[idx + 3]) << 24)
        }

        while offset + 4 <= data.count {
            let sig = readUInt32(offset)
            if sig == 0x0403_4B50 {
                let method = readUInt16(offset + 8)
                XCTAssertEqual(method, 0, "Expected STORE compression")
                let compSize = Int(readUInt32(offset + 18))
                let uncompSize = Int(readUInt32(offset + 22))
                XCTAssertEqual(compSize, uncompSize)
                let nameLen = Int(readUInt16(offset + 26))
                let extraLen = Int(readUInt16(offset + 28))

                let nameStart = offset + 30
                let dataStart = nameStart + nameLen + extraLen
                let dataEnd = dataStart + compSize
                XCTAssertLessThanOrEqual(dataEnd, data.count)

                let name = String(data: data[nameStart..<(nameStart + nameLen)], encoding: .utf8) ?? ""
                result[name] = Data(data[dataStart..<dataEnd])
                offset = dataEnd
            } else if sig == 0x0201_4B50 {
                // Reached Central Directory — verify EOCD exists at end
                let eocdRange = data.range(of: Data([0x50, 0x4B, 0x05, 0x06]), options: .backwards)
                XCTAssertNotNil(eocdRange, "Missing ZIP EOCD record")
                break
            } else {
                XCTFail("Unexpected ZIP signature at offset \(offset): \(String(sig, radix: 16))")
                break
            }
        }
        return result
    }
}

private final class StrictXMLValidator: NSObject, XMLParserDelegate {
    var error: Error?
    func parser(_ parser: XMLParser, parseErrorOccurred parseError: Error) {
        self.error = parseError
    }
}
