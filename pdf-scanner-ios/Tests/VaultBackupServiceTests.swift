import SwiftData
import XCTest
@testable import PDFScanner

final class VaultBackupServiceTests: XCTestCase {
    func testCSVFormulaInjectionEscaping() {
        let doc = ScannedDocument(
            title: "=CMD|'/C calc'!A0",
            tags: ["+Malicious", "-Test"],
            isDemo: false
        )
        let csv = VaultBackupService.makeCSVString(documents: [doc])
        XCTAssertTrue(csv.contains("\"'=CMD"))
        XCTAssertTrue(csv.contains("\"'+Malicious"))
        XCTAssertEqual(VaultBackupService.csvEscape("\tTAB"), "\"'\tTAB\"")
        XCTAssertEqual(VaultBackupService.csvEscape("\rCR"), "\"'\rCR\"")
    }

    @MainActor
    func testJSONBackupRoundTripAndDeduplication() throws {
        let schema = Schema([ScannedDocument.self, ScannedPage.self, ScanFolder.self])
        let config1 = ModelConfiguration("vault-backup-test-1-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container1 = try ModelContainer(for: schema, configurations: [config1])
        let context1 = container1.mainContext

        let folder = ScanFolder(name: "Tax 2026", iconName: "receipt.fill", colorHex: "#D97706")
        let doc = ScannedDocument(
            title: "W2 Tax Form",
            notes: "Employer statement",
            tags: ["Tax", "2026"],
            defaultFilter: .crispDocument,
            folder: folder
        )
        let page = ScannedPage(
            pageIndex: 0,
            imageFileName: "w2-p1.jpg",
            thumbnailFileName: "w2-p1-thumb.jpg",
            filterPreset: .crispDocument,
            ocrText: "Wages tips other compensation $95,000",
            ocrBlocks: [OCRTextBlock(text: "Wages $95,000", x: 0.1, y: 0.7, width: 0.4, height: 0.05)],
            document: doc
        )
        doc.pages.append(page)

        context1.insert(folder)
        context1.insert(doc)
        context1.insert(page)
        try context1.save()

        let jsonData = try VaultBackupService.makeJSONData(folders: [folder], documents: [doc])
        let decoded = try VaultBackupService.decodeJSONBackup(jsonData)
        XCTAssertEqual(decoded.folders.count, 1)
        XCTAssertEqual(decoded.documents.count, 1)
        XCTAssertEqual(decoded.documents.first?.pages.first?.ocrBlocks.count, 1)

        // Restore into the same context skips existing UUIDs cleanly
        let firstPass = VaultBackupService.restore(decoded, into: context1)
        XCTAssertEqual(firstPass.foldersInserted, 0)
        XCTAssertEqual(firstPass.documentsInserted, 0)

        // Restore into a distinct isolated in-memory container inserts cleanly
        let config2 = ModelConfiguration("vault-backup-test-2-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container2 = try ModelContainer(for: schema, configurations: [config2])
        let secondPass = VaultBackupService.restore(decoded, into: container2.mainContext)
        XCTAssertEqual(secondPass.foldersInserted, 1)
        XCTAssertEqual(secondPass.documentsInserted, 1)
    }
}
