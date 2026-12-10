import PDFKit
import UIKit
import XCTest
@testable import PDFScanner

final class PDFBuilderTests: XCTestCase {
    private func makeTestImage(size: CGSize = CGSize(width: 600, height: 850), color: UIColor = .white) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            color.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor.black.setFill()
            ctx.fill(CGRect(x: 40, y: 60, width: 220, height: 24))
        }
    }

    func testPageRectCalculationForA4LetterAndAuto() {
        let portrait = CGSize(width: 1000, height: 1414)
        let a4Rect = PDFBuilderService.calculatePageRect(imageSize: portrait, pageSize: .a4)
        XCTAssertEqual(a4Rect.width, 595.2, accuracy: 0.1)
        XCTAssertEqual(a4Rect.height, 841.8, accuracy: 0.1)

        let landscape = CGSize(width: 1414, height: 1000)
        let landscapeA4 = PDFBuilderService.calculatePageRect(imageSize: landscape, pageSize: .a4)
        XCTAssertEqual(landscapeA4.width, 841.8, accuracy: 0.1)
        XCTAssertEqual(landscapeA4.height, 595.2, accuracy: 0.1)

        let letterRect = PDFBuilderService.calculatePageRect(imageSize: portrait, pageSize: .usLetter)
        XCTAssertEqual(letterRect.width, 612.0, accuracy: 0.1)
        XCTAssertEqual(letterRect.height, 792.0, accuracy: 0.1)

        let autoRect = PDFBuilderService.calculatePageRect(imageSize: CGSize(width: 800, height: 1600), pageSize: .auto)
        XCTAssertEqual(autoRect.width, 595.2, accuracy: 0.1)
        XCTAssertEqual(autoRect.height, 1190.0, accuracy: 1.0)
    }

    func testVisionBottomLeftToPDFTopLeftRectConversion() {
        let imageRect = CGRect(x: 20, y: 40, width: 500, height: 700)
        // Top-most bar in Vision coordinates: y = 0.85, height = 0.10 -> top 5%..15% in UIKit
        let visionBox = CGRect(x: 0.10, y: 0.85, width: 0.50, height: 0.10)
        let pdfRect = PDFBuilderService.pdfTextRect(from: visionBox, imageRect: imageRect)

        XCTAssertEqual(pdfRect.minX, 20 + 50, accuracy: 0.5)
        XCTAssertEqual(pdfRect.minY, 40 + 0.05 * 700, accuracy: 0.5)
        XCTAssertEqual(pdfRect.width, 250, accuracy: 0.5)
        XCTAssertEqual(pdfRect.height, 70, accuracy: 0.5)
    }

    func testSearchablePDFEmbedsSelectableTextLayer() throws {
        let page1 = PDFRenderPageInput(
            image: makeTestImage(),
            ocrBlocks: [
                OCRTextBlock(text: "INVOICE INV-2026-0418", x: 0.08, y: 0.82, width: 0.65, height: 0.06),
                OCRTextBlock(text: "TOTAL DUE $1,339.20", x: 0.08, y: 0.40, width: 0.55, height: 0.05)
            ]
        )
        let page2 = PDFRenderPageInput(
            image: makeTestImage(),
            ocrBlocks: [
                OCRTextBlock(text: "ACH ROUTING 121000358", x: 0.08, y: 0.70, width: 0.60, height: 0.05)
            ]
        )

        let pdfData = try PDFBuilderService.buildPDFData(
            pages: [page1, page2],
            pageSize: .a4,
            dpi: .balanced150,
            embedSearchableText: true,
            documentTitle: "Test Invoice"
        )

        let doc = try XCTUnwrap(PDFDocument(data: pdfData))
        XCTAssertEqual(doc.pageCount, 2)
        let fullText = doc.string ?? ""
        XCTAssertTrue(fullText.contains("INV-2026-0418"))
        XCTAssertTrue(fullText.contains("121000358"))
        XCTAssertFalse(doc.findString("INV-2026-0418", withOptions: .caseInsensitive).isEmpty)
    }

    func testPasswordProtectedPDFRequiresUnlock() throws {
        let page = PDFRenderPageInput(
            image: makeTestImage(),
            ocrBlocks: [OCRTextBlock(text: "Confidential Contract", x: 0.1, y: 0.8, width: 0.5, height: 0.05)]
        )

        let encryptedData = try PDFBuilderService.buildPDFData(
            pages: [page],
            pageSize: .usLetter,
            dpi: .balanced150,
            embedSearchableText: true,
            documentTitle: "Secret PDF",
            userPassword: "Vault2026!",
            ownerPassword: "VaultOwner2026!"
        )

        let doc = try XCTUnwrap(PDFDocument(data: encryptedData))
        XCTAssertTrue(doc.isEncrypted)
        XCTAssertTrue(doc.isLocked)
        XCTAssertFalse(doc.unlock(withPassword: "wrong-password"))
        XCTAssertTrue(doc.unlock(withPassword: "Vault2026!"))
        XCTAssertFalse(doc.isLocked)
    }

    func testEmptyPagesThrowsError() {
        XCTAssertThrowsError(
            try PDFBuilderService.buildPDFData(
                pages: [],
                pageSize: .a4,
                dpi: .balanced150,
                embedSearchableText: false
            )
        )
    }
}
