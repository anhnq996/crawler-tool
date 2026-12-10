import CoreGraphics
import XCTest
@testable import PhotoCleaner

final class PerceptualHashTests: XCTestCase {
    func testIdenticalAndInvertedGrayscaleGradients() {
        var ascending = [UInt8](repeating: 0, count: PerceptualHashService.expectedGrayscalePixelCount)
        var descending = [UInt8](repeating: 0, count: PerceptualHashService.expectedGrayscalePixelCount)

        for row in 0..<PerceptualHashService.dHashHeight {
            for col in 0..<PerceptualHashService.dHashWidth {
                let idx = row * PerceptualHashService.dHashWidth + col
                ascending[idx] = UInt8(col * 25)
                descending[idx] = UInt8((8 - col) * 25)
            }
        }

        let hashAsc = PerceptualHashService.computeDHash(grayscale9x8: ascending)
        let hashAscCopy = PerceptualHashService.computeDHash(grayscale9x8: ascending)
        let hashDesc = PerceptualHashService.computeDHash(grayscale9x8: descending)

        XCTAssertEqual(hashAsc, 0)
        XCTAssertEqual(hashDesc, UInt64.max)
        XCTAssertEqual(PerceptualHashService.hammingDistance(hashAsc, hashAscCopy), 0)
        XCTAssertEqual(PerceptualHashService.hammingDistance(hashAsc, hashDesc), 64)
        XCTAssertTrue(PerceptualHashService.isExactDuplicate(hashAsc, hashAscCopy, preset: .strict))
        XCTAssertFalse(PerceptualHashService.isSimilar(hashAsc, hashDesc, preset: .broad))
    }

    func testHammingDistanceAndPresetThresholds() {
        let base: UInt64 = 0b1010_1100_0011_0101
        let twoBitsOff: UInt64 = base ^ 0b101
        let sixBitsOff: UInt64 = base ^ 0b111_111

        XCTAssertEqual(PerceptualHashService.hammingDistance(base, twoBitsOff), 2)
        XCTAssertEqual(PerceptualHashService.hammingDistance(base, sixBitsOff), 6)

        XCTAssertFalse(PerceptualHashService.isExactDuplicate(base, twoBitsOff, preset: .strict))
        XCTAssertTrue(PerceptualHashService.isExactDuplicate(base, twoBitsOff, preset: .balanced))
        XCTAssertFalse(PerceptualHashService.isSimilar(base, sixBitsOff, preset: .strict))
        XCTAssertTrue(PerceptualHashService.isSimilar(base, sixBitsOff, preset: .balanced))
    }

    func testInvalidShortBufferReturnsZero() {
        let shortBuffer: [UInt8] = [1, 2, 3]
        XCTAssertEqual(PerceptualHashService.computeDHash(grayscale9x8: shortBuffer), 0)
    }

    func testCGImageHashingMatchesConsistency() {
        let width = 32
        let height = 32
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let offset = (y * width + x) * 4
                let lum = UInt8((x * 7) % 255)
                rgba[offset] = lum
                rgba[offset + 1] = lum
                rgba[offset + 2] = lum
                rgba[offset + 3] = 255
            }
        }

        guard let provider = CGDataProvider(data: Data(rgba) as CFData),
              let cgImage = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
              ) else {
            XCTFail("Failed to build synthetic CGImage")
            return
        }

        let h1 = PerceptualHashService.computeDHash(cgImage: cgImage)
        let h2 = PerceptualHashService.computeDHash(cgImage: cgImage)
        XCTAssertEqual(h1, h2)
    }
}
