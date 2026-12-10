import CoreGraphics
import Foundation

public struct SharpnessMetrics: Equatable, Sendable {
    public let laplacianVariance: Double
    public let sharpnessScore: Double
    public let isBlurry: Bool

    public init(laplacianVariance: Double, sharpnessScore: Double, isBlurry: Bool) {
        self.laplacianVariance = laplacianVariance
        self.sharpnessScore = sharpnessScore
        self.isBlurry = isBlurry
    }
}

public enum BlurDetectorService {
    /// Computes the variance of a 4-neighbor discrete Laplacian response over an 8-bit grayscale buffer.
    /// Higher variance indicates crisp edges and fine detail; flat or motion-blurred images yield low values.
    public static func laplacianVariance(
        grayscale pixels: [UInt8],
        width: Int,
        height: Int
    ) -> Double {
        guard width >= 3, height >= 3, pixels.count >= width * height else {
            return 0
        }

        let innerCols = width - 2
        let innerRows = height - 2
        let sampleCount = innerCols * innerRows
        guard sampleCount > 0 else { return 0 }

        var responses = [Double]()
        responses.reserveCapacity(sampleCount)
        var sum = 0.0

        for y in 1..<(height - 1) {
            let row = y * width
            let rowAbove = (y - 1) * width
            let rowBelow = (y + 1) * width
            for x in 1..<(width - 1) {
                let center = Int(pixels[row + x])
                let up = Int(pixels[rowAbove + x])
                let down = Int(pixels[rowBelow + x])
                let left = Int(pixels[row + x - 1])
                let right = Int(pixels[row + x + 1])

                let laplacian = Double(up + down + left + right - 4 * center)
                responses.append(laplacian)
                sum += laplacian
            }
        }

        let mean = sum / Double(sampleCount)
        var squaredDiffSum = 0.0
        for value in responses {
            let diff = value - mean
            squaredDiffSum += diff * diff
        }

        return squaredDiffSum / Double(sampleCount)
    }

    /// Maps raw Laplacian variance onto a human-readable `0...100` sharpness scale.
    public static func sharpnessScore(fromVariance variance: Double) -> Double {
        let clamped = max(0.0, variance)
        guard clamped > 0 else { return 0 }
        return min(100.0, 100.0 * (clamped / (clamped + 120.0)))
    }

    public static func isBlurry(
        variance: Double,
        preset: SensitivityPreset = .balanced
    ) -> Bool {
        variance < preset.blurVarianceThreshold
    }

    /// Evaluates sharpness of any `CGImage` using a memory-bounded grayscale downsample (`maxDimension <= 160`).
    public static func analyze(
        cgImage: CGImage,
        preset: SensitivityPreset = .balanced,
        maxDimension: Int = 160
    ) -> SharpnessMetrics {
        autoreleasepool {
            let srcWidth = max(1, cgImage.width)
            let srcHeight = max(1, cgImage.height)
            let boundedMax = max(16, maxDimension)
            let scale = min(1.0, Double(boundedMax) / Double(max(srcWidth, srcHeight)))
            let targetWidth = max(8, Int((Double(srcWidth) * scale).rounded()))
            let targetHeight = max(8, Int((Double(srcHeight) * scale).rounded()))

            var pixels = [UInt8](repeating: 0, count: targetWidth * targetHeight)
            let colorSpace = CGColorSpaceCreateDeviceGray()
            let bitmapInfo = CGImageAlphaInfo.none.rawValue

            let rendered = pixels.withUnsafeMutableBytes { buffer -> Bool in
                guard let baseAddress = buffer.baseAddress,
                      let context = CGContext(
                        data: baseAddress,
                        width: targetWidth,
                        height: targetHeight,
                        bitsPerComponent: 8,
                        bytesPerRow: targetWidth,
                        space: colorSpace,
                        bitmapInfo: bitmapInfo
                      ) else {
                    return false
                }
                context.interpolationQuality = .medium
                context.draw(cgImage, in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
                return true
            }

            guard rendered else {
                return SharpnessMetrics(laplacianVariance: 0, sharpnessScore: 0, isBlurry: true)
            }

            let variance = laplacianVariance(grayscale: pixels, width: targetWidth, height: targetHeight)
            let score = sharpnessScore(fromVariance: variance)
            let blurry = isBlurry(variance: variance, preset: preset)
            return SharpnessMetrics(
                laplacianVariance: variance,
                sharpnessScore: score,
                isBlurry: blurry
            )
        }
    }
}
