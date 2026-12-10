import CoreGraphics
import Foundation
import Vision

public enum PerceptualHashService {
    public static let dHashWidth = 9
    public static let dHashHeight = 8
    public static let expectedGrayscalePixelCount = dHashWidth * dHashHeight

    /// Computes a 64-bit difference hash (dHash) from a 9×8 row-major grayscale byte array.
    public static func computeDHash(grayscale9x8 pixels: [UInt8]) -> UInt64 {
        guard pixels.count >= expectedGrayscalePixelCount else { return 0 }
        var hash: UInt64 = 0
        for row in 0..<dHashHeight {
            let rowOffset = row * dHashWidth
            for col in 0..<8 {
                let left = pixels[rowOffset + col]
                let right = pixels[rowOffset + col + 1]
                if left > right {
                    let bitIndex = row * 8 + col
                    hash |= (UInt64(1) << bitIndex)
                }
            }
        }
        return hash
    }

    /// Downsamples any `CGImage` to a 9×8 8-bit grayscale grid inside an `autoreleasepool`
    /// and returns its 64-bit difference hash.
    public static func computeDHash(cgImage: CGImage) -> UInt64 {
        autoreleasepool {
            var pixels = [UInt8](repeating: 0, count: expectedGrayscalePixelCount)
            let colorSpace = CGColorSpaceCreateDeviceGray()
            let bitmapInfo = CGImageAlphaInfo.none.rawValue

            let rendered = pixels.withUnsafeMutableBytes { buffer -> Bool in
                guard let baseAddress = buffer.baseAddress,
                      let context = CGContext(
                        data: baseAddress,
                        width: dHashWidth,
                        height: dHashHeight,
                        bitsPerComponent: 8,
                        bytesPerRow: dHashWidth,
                        space: colorSpace,
                        bitmapInfo: bitmapInfo
                      ) else {
                    return false
                }
                context.interpolationQuality = .low
                context.draw(cgImage, in: CGRect(x: 0, y: 0, width: dHashWidth, height: dHashHeight))
                return true
            }

            guard rendered else { return 0 }
            return computeDHash(grayscale9x8: pixels)
        }
    }

    /// Hamming distance between two 64-bit dHashes (`0...64`).
    public static func hammingDistance(_ lhs: UInt64, _ rhs: UInt64) -> Int {
        (lhs ^ rhs).nonzeroBitCount
    }

    public static func isExactDuplicate(
        _ lhs: UInt64,
        _ rhs: UInt64,
        preset: SensitivityPreset = .balanced
    ) -> Bool {
        hammingDistance(lhs, rhs) <= preset.exactHammingThreshold
    }

    public static func isSimilar(
        _ lhs: UInt64,
        _ rhs: UInt64,
        preset: SensitivityPreset = .balanced
    ) -> Bool {
        hammingDistance(lhs, rhs) <= preset.similarHammingThreshold
    }

    /// Computes serialized Apple Vision `VNFeaturePrintObservation` data on-device when available.
    public static func computeFeaturePrintData(for cgImage: CGImage) -> Data? {
        autoreleasepool {
            let request = VNGenerateImageFeaturePrintRequest()
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
                guard let observation = request.results?.first as? VNFeaturePrintObservation else {
                    return nil
                }
                return try NSKeyedArchiver.archivedData(
                    withRootObject: observation,
                    requiringSecureCoding: true
                )
            } catch {
                return nil
            }
        }
    }

    /// Computes neural Vision feature print Euclidean distance between two archived observations.
    public static func featurePrintDistance(between lhsData: Data, and rhsData: Data) -> Float? {
        autoreleasepool {
            do {
                guard let lhs = try NSKeyedUnarchiver.unarchivedObject(
                    ofClass: VNFeaturePrintObservation.self,
                    from: lhsData
                ),
                      let rhs = try NSKeyedUnarchiver.unarchivedObject(
                        ofClass: VNFeaturePrintObservation.self,
                        from: rhsData
                      ) else {
                    return nil
                }
                var distance: Float = 0
                try lhs.computeDistance(&distance, to: rhs)
                return distance
            } catch {
                return nil
            }
        }
    }
}
