import SwiftData
import XCTest
@testable import PDFScanner

final class OCRTextIndexerTests: XCTestCase {
    @MainActor
    func testCaseAndDiacriticInsensitiveSearchEnglishAndVietnamese() throws {
        let schema = Schema([ScannedDocument.self, ScannedPage.self, ScanFolder.self])
        let config = ModelConfiguration("ocr-indexer-test-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let doc1 = ScannedDocument(
            title: "Hóa đơn tiền điện tháng 12",
            tags: ["Tiện ích", "Hóa đơn"],
            isDemo: false
        )
        let page1 = ScannedPage(
            pageIndex: 0,
            imageFileName: "p1.jpg",
            ocrText: "CÔNG TY ĐIỆN LỰC TP.HCM\nKhách hàng: Nguyễn Văn An\nTổng thanh toán: 1.250.000 VND",
            document: doc1
        )
        doc1.pages.append(page1)

        let doc2 = ScannedDocument(
            title: "Northstar Cloud Invoice",
            tags: ["Tax", "Work"],
            isDemo: false
        )
        let page2 = ScannedPage(
            pageIndex: 0,
            imageFileName: "p2.jpg",
            ocrText: "Subtotal $1,240.00\nTOTAL DUE: $1,339.20 USD",
            document: doc2
        )
        doc2.pages.append(page2)

        context.insert(doc1)
        context.insert(page1)
        context.insert(doc2)
        context.insert(page2)
        try context.save()

        let viMatches = OCRTextIndexer.search(query: "hoa don dien luc", in: [doc1, doc2])
        XCTAssertEqual(viMatches.count, 1)
        XCTAssertEqual(viMatches.first?.documentID, doc1.id)

        let enMatches = OCRTextIndexer.search(query: "1,339.20", in: [doc1, doc2])
        XCTAssertEqual(enMatches.count, 1)
        XCTAssertEqual(enMatches.first?.documentID, doc2.id)
        XCTAssertTrue(enMatches.first?.snippet.contains("1,339.20") == true)
    }

    @MainActor
    func testTitleMatchRanksAboveBodyOnlyMatchAndExtractsBoundedSnippet() throws {
        let schema = Schema([ScannedDocument.self, ScannedPage.self, ScanFolder.self])
        let config = ModelConfiguration("ocr-rank-test-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let titleDoc = ScannedDocument(title: "Passport Renewal Receipt")
        let titlePage = ScannedPage(
            pageIndex: 0,
            imageFileName: "a.jpg",
            ocrText: "Paid $130.00 application fee.",
            document: titleDoc
        )
        titleDoc.pages.append(titlePage)

        let bodyDoc = ScannedDocument(title: "Travel Notes")
        let longPrefix = String(repeating: "Word ", count: 40)
        let bodyPage = ScannedPage(
            pageIndex: 0,
            imageFileName: "b.jpg",
            ocrText: "\(longPrefix)Bring passport copy to embassy desk.",
            document: bodyDoc
        )
        bodyDoc.pages.append(bodyPage)

        context.insert(titleDoc)
        context.insert(titlePage)
        context.insert(bodyDoc)
        context.insert(bodyPage)

        let results = OCRTextIndexer.search(query: "passport", in: [bodyDoc, titleDoc])
        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results.first?.documentID, titleDoc.id)

        let snippet = OCRTextIndexer.extractSnippet(from: bodyPage.ocrText, query: "passport", maxLength: 80)
        XCTAssertLessThanOrEqual(snippet.count, 84)
        XCTAssertTrue(snippet.lowercased().contains("passport"))
    }
}
