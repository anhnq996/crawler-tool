import XCTest
@testable import PhotoCleaner

final class BlurDetectorTests: XCTestCase {
    func testFlatUniformBufferHasZeroVarianceAndIsBlurry() {
        let flat = [UInt8](repeating: 128, count: 32 * 32)
        let variance = BlurDetectorService.laplacianVariance(grayscale: flat, width: 32, height: 32)
        XCTAssertEqual(variance, 0, accuracy: 0.0001)
        XCTAssertEqual(BlurDetectorService.sharpnessScore(fromVariance: variance), 0, accuracy: 0.0001)
        XCTAssertTrue(BlurDetectorService.isBlurry(variance: variance, preset: .balanced))
    }

    func testSharpCheckerboardScoresHigherThanSmoothGradient() {
        let size = 32
        var checkerboard = [UInt8](repeating: 0, count: size * size)
        var gradient = [UInt8](repeating: 0, count: size * size)

        for y in 0..<size {
            for x in 0..<size {
                let idx = y * size + x
                checkerboard[idx] = ((x + y) % 2 == 0) ? 240 : 15
                gradient[idx] = UInt8((x * 240) / size)
            }
        }

        let sharpVariance = BlurDetectorService.laplacianVariance(grayscale: checkerboard, width: size, height: size)
        let softVariance = BlurDetectorService.laplacianVariance(grayscale: gradient, width: size, height: size)

        XCTAssertGreaterThan(sharpVariance, 5000)
        XCTAssertLessThan(softVariance, 5)
        XCTAssertFalse(BlurDetectorService.isBlurry(variance: sharpVariance, preset: .broad))
        XCTAssertTrue(BlurDetectorService.isBlurry(variance: softVariance, preset: .strict))

        let sharpScore = BlurDetectorService.sharpnessScore(fromVariance: sharpVariance)
        let softScore = BlurDetectorService.sharpnessScore(fromVariance: softVariance)
        XCTAssertGreaterThan(sharpScore, 95)
        XCTAssertLessThan(softScore, 10)
    }
}
