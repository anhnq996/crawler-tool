import PDFKit
import XCTest
#if canImport(UIKit)
import UIKit
#endif
@testable import Teleprompter

final class ScriptImportParserTests: XCTestCase {
    func testPlainTextAndMarkdownFrontmatterParsing() throws {
        let txtData = Data("Line one of the script.\r\n\r\n\r\nLine two after blank space.".utf8)
        let txtDraft = try ScriptImportParser.parse(data: txtData, fileExtension: "txt", fallbackTitle: "Studio Intro")
        XCTAssertEqual(txtDraft.title, "Studio Intro")
        XCTAssertEqual(txtDraft.bodyText, "Line one of the script.\n\nLine two after blank space.")

        let markdown = """
        ---
        author: CueLens
        ---
        # Product Keynote 2026

        ## Opening Hook
        Hello **creators**, welcome to our studio.
        """
        let mdDraft = try ScriptImportParser.parse(data: Data(markdown.utf8), fileExtension: "md", fallbackTitle: "raw-file")
        XCTAssertEqual(mdDraft.title, "Product Keynote 2026")
        XCTAssertTrue(mdDraft.bodyText.contains("Opening Hook"))
        XCTAssertTrue(mdDraft.bodyText.contains("Hello creators, welcome to our studio."))
        XCTAssertFalse(mdDraft.bodyText.contains("author: CueLens"))
    }

    func testRTFParsingExtractsPlainScriptText() throws {
        let rtfString = #"{\rtf1\ansi{\fonttbl\f0 Helvetica;}\f0\pard Hello CueLens RTF Script.\par Second paragraph here.}"#
        let draft = try ScriptImportParser.parse(data: Data(rtfString.utf8), fileExtension: "rtf", fallbackTitle: "RTF Cue")
        XCTAssertEqual(draft.title, "RTF Cue")
        XCTAssertTrue(draft.bodyText.contains("Hello CueLens RTF Script."))
        XCTAssertTrue(draft.bodyText.contains("Second paragraph here."))
    }

    #if canImport(UIKit)
    func testPDFTextExtractionViaPDFKit() throws {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 400, height: 400))
        let pdfData = renderer.pdfData { ctx in
            ctx.beginPage()
            let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 16)]
            "CueLens PDF Test Script Page One".draw(in: CGRect(x: 24, y: 24, width: 350, height: 60), withAttributes: attrs)
        }

        let draft = try ScriptImportParser.parse(data: pdfData, fileExtension: "pdf", fallbackTitle: "PDF Cue")
        XCTAssertEqual(draft.title, "PDF Cue")
        XCTAssertTrue(draft.bodyText.contains("CueLens PDF Test Script Page One"))
    }
    #endif

    func testUnsupportedAndEmptyInputsThrowTypedErrors() {
        XCTAssertThrowsError(
            try ScriptImportParser.parse(data: Data("hello".utf8), fileExtension: "docx", fallbackTitle: "Doc")
        ) { error in
            XCTAssertEqual(error as? ScriptImportError, .unsupportedFileType("docx"))
        }

        XCTAssertThrowsError(
            try ScriptImportParser.parse(data: Data("   \n ".utf8), fileExtension: "txt", fallbackTitle: "Empty")
        ) { error in
            XCTAssertEqual(error as? ScriptImportError, .emptyScriptContent)
        }

        XCTAssertThrowsError(
            try ScriptImportParser.parse(data: Data("not-a-pdf".utf8), fileExtension: "pdf", fallbackTitle: "BadPDF")
        ) { error in
            XCTAssertEqual(error as? ScriptImportError, .emptyOrScannedPDF)
        }
    }
}
