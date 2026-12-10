import UIKit
import XCTest
@testable import PDFScanner

final class DocumentFilterPipelineTests: XCTestCase {
    private func makeSampleColorImage(size: CGSize = CGSize(width: 240, height: 320)) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            UIColor(red: 0.94, green: 0.92, blue: 0.87, alpha: 1.0).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(red: 0.12, green: 0.31, blue: 0.85, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 30, y: 40, width: 180, height: 60))
            UIColor(red: 0.10, green: 0.10, blue: 0.10, alpha: 1.0).setFill()
            ctx.fill(CGRect(x: 30, y: 140, width: 150, height: 30))
        }
    }

    func testAllFilterPresetsProduceValidOutputAndGrayscaleDesaturates() throws {
        let base = makeSampleColorImage()

        for preset in ScanFilterPreset.allCases {
            let output = DocumentImageProcessor.applyFilter(preset, to: base)
            XCTAssertEqual(Int(output.size.width), Int(base.size.width))
            XCTAssertEqual(Int(output.size.height), Int(base.size.height))
        }

        let gray = DocumentImageProcessor.applyFilter(.grayscale, to: base)
        let cgImage = try XCTUnwrap(gray.cgImage)
        let dataProvider = try XCTUnwrap(cgImage.dataProvider)
        let data = try XCTUnwrap(dataProvider.data as Data?)
        let bytesPerPixel = cgImage.bitsPerPixel / 8
        let bytesPerRow = cgImage.bytesPerRow

        // Sample the blue rectangle center at (60, 70) -> R, G, B channels should be equal (neutral gray).
        let offset = 70 * bytesPerRow + 60 * bytesPerPixel
        XCTAssertLessThan(offset + 2, data.count)
        let r = Int(data[offset])
        let g = Int(data[offset + 1])
        let b = Int(data[offset + 2])
        XCTAssertLessThanOrEqual(abs(r - b), 4)
        XCTAssertLessThanOrEqual(abs(g - b), 4)
    }

    func testRotation90AndSignatureCompositing() {
        let base = makeSampleColorImage(size: CGSize(width: 200, height: 300))
        let rotated = DocumentImageProcessor.applyFilter(.original, to: base, rotationDegrees: 90)
        XCTAssertEqual(Int(rotated.size.width), 300)
        XCTAssertEqual(Int(rotated.size.height), 200)

        let sigRenderer = UIGraphicsImageRenderer(size: CGSize(width: 120, height: 40))
        let sig = sigRenderer.image { ctx in
            UIColor.black.setStroke()
            ctx.cgContext.setLineWidth(4)
            ctx.cgContext.move(to: CGPoint(x: 10, y: 30))
            ctx.cgContext.addLine(to: CGPoint(x: 110, y: 10))
            ctx.cgContext.strokePath()
        }

        let stamped = DocumentImageProcessor.compositeSignature(
            sig,
            onto: base,
            normalizedRect: SignaturePlacement.bottomRight.normalizedRect
        )
        XCTAssertEqual(Int(stamped.size.width), 200)
        XCTAssertEqual(Int(stamped.size.height), 300)
    }
}
