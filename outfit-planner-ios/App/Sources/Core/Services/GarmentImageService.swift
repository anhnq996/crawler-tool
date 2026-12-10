import CoreImage
import Foundation
import ImageIO
import Vision
#if canImport(UIKit)
import UIKit
#endif

public enum GarmentImageError: Error, LocalizedError {
    case invalidImage
    case noForegroundSubject
    case renderFailed

    public var errorDescription: String? {
        switch self {
        case .invalidImage:
            return L10n.tr("The selected image could not be processed.")
        case .noForegroundSubject:
            return L10n.tr("No clear garment subject was detected. Try a photo with stronger contrast against the background.")
        case .renderFailed:
            return L10n.tr("Could not render the garment cutout image.")
        }
    }
}

#if canImport(UIKit)
public extension CGImagePropertyOrientation {
    /// Maps UIKit camera/library EXIF orientation cleanly to `CGImagePropertyOrientation`
    /// so Vision foreground segmentation aligns accurately on physical iPhone photos.
    init(_ uiOrientation: UIImage.Orientation) {
        switch uiOrientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}

public struct ProcessedGarmentPhoto {
    public let originalImage: UIImage
    public let cutoutImage: UIImage
    public let thumbnailImage: UIImage
    public let didRemoveBackground: Bool
    public let detectedColor: WardrobeColor
    public let detectedColorHex: String

    public init(
        originalImage: UIImage,
        cutoutImage: UIImage,
        thumbnailImage: UIImage,
        didRemoveBackground: Bool,
        detectedColor: WardrobeColor,
        detectedColorHex: String
    ) {
        self.originalImage = originalImage
        self.cutoutImage = cutoutImage
        self.thumbnailImage = thumbnailImage
        self.didRemoveBackground = didRemoveBackground
        self.detectedColor = detectedColor
        self.detectedColorHex = detectedColorHex
    }
}
#endif

/// On-device garment photo processor using iOS 17 Vision `VNGenerateForegroundInstanceMaskRequest`
/// (100% private, zero cloud credits) and CoreImage dominant wardrobe color extraction.
public enum GarmentImageService {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// Removes the background from a `CGImage` using iOS 17 Vision foreground instance masking.
    /// Explicitly bakes any non-`.up` `CGImagePropertyOrientation` into upright pixels first so
    /// `generateMaskedImage` never returns sideways raw-sensor frames on physical iPhone cameras.
    public static func removeBackground(
        from cgImage: CGImage,
        orientation: CGImagePropertyOrientation = .up
    ) throws -> CGImage {
        let normalizedCG: CGImage
        let normalizedOrientation: CGImagePropertyOrientation

        if orientation != .up {
            let orientedCI = CIImage(cgImage: cgImage).oriented(orientation)
            if !orientedCI.extent.isEmpty,
               let rendered = ciContext.createCGImage(orientedCI, from: orientedCI.extent) {
                normalizedCG = rendered
                normalizedOrientation = .up
            } else {
                normalizedCG = cgImage
                normalizedOrientation = orientation
            }
        } else {
            normalizedCG = cgImage
            normalizedOrientation = .up
        }

        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(
            cgImage: normalizedCG,
            orientation: normalizedOrientation,
            options: [:]
        )
        try handler.perform([request])

        guard let observation = request.results?.first,
              !observation.allInstances.isEmpty else {
            throw GarmentImageError.noForegroundSubject
        }

        let maskedPixelBuffer = try observation.generateMaskedImage(
            ofInstances: observation.allInstances,
            from: handler,
            croppedToInstancesExtent: true
        )

        let ciImage = CIImage(cvPixelBuffer: maskedPixelBuffer)
        guard !ciImage.extent.isEmpty,
              let outputCGImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else {
            throw GarmentImageError.renderFailed
        }

        return outputCGImage
    }

    /// Extracts the dominant non-transparent garment color and matches it to the closest `WardrobeColor`.
    public static func extractDominantColor(
        from cgImage: CGImage,
        orientation: CGImagePropertyOrientation = .up
    ) -> (color: WardrobeColor, hex: String) {
        let orientedCG: CGImage
        if orientation != .up {
            let orientedCI = CIImage(cgImage: cgImage).oriented(orientation)
            orientedCG = ciContext.createCGImage(orientedCI, from: orientedCI.extent) ?? cgImage
        } else {
            orientedCG = cgImage
        }

        let sampleSize = 32
        let bytesPerPixel = 4
        let bytesPerRow = sampleSize * bytesPerPixel
        var pixelBuffer = [UInt8](repeating: 0, count: sampleSize * sampleSize * bytesPerPixel)

        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: &pixelBuffer,
                  width: sampleSize,
                  height: sampleSize,
                  bitsPerComponent: 8,
                  bytesPerRow: bytesPerRow,
                  space: colorSpace,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return (.black, WardrobeColor.black.hex)
        }

        context.interpolationQuality = .medium
        context.draw(orientedCG, in: CGRect(x: 0, y: 0, width: sampleSize, height: sampleSize))

        var weightedR = 0.0
        var weightedG = 0.0
        var weightedB = 0.0
        var totalWeight = 0.0

        var fallbackR = 0.0
        var fallbackG = 0.0
        var fallbackB = 0.0
        var fallbackCount = 0.0

        // Sample inner 80% more heavily to reduce background edge bias when cutout wasn't applied
        for y in 0..<sampleSize {
            for x in 0..<sampleSize {
                let offset = (y * sampleSize + x) * bytesPerPixel
                let a = Double(pixelBuffer[offset + 3]) / 255.0
                guard a > 0.5 else { continue }

                // Un-premultiply alpha cleanly
                let r = min(1.0, (Double(pixelBuffer[offset]) / 255.0) / a)
                let g = min(1.0, (Double(pixelBuffer[offset + 1]) / 255.0) / a)
                let b = min(1.0, (Double(pixelBuffer[offset + 2]) / 255.0) / a)

                let isInner = (x >= 4 && x < sampleSize - 4 && y >= 4 && y < sampleSize - 4)
                let spatialWeight = isInner ? 1.5 : 0.5

                fallbackR += r * spatialWeight
                fallbackG += g * spatialWeight
                fallbackB += b * spatialWeight
                fallbackCount += spatialWeight

                let maxC = max(r, max(g, b))
                let minC = min(r, min(g, b))
                let saturation = maxC > 0.001 ? (maxC - minC) / maxC : 0.0
                // Mildly prefer chromatic or non-pure-white pixels while preserving true white garments
                let weight = spatialWeight * (0.6 + saturation * 1.4)

                weightedR += r * weight
                weightedG += g * weight
                weightedB += b * weight
                totalWeight += weight
            }
        }

        let finalR: Double
        let finalG: Double
        let finalB: Double

        if totalWeight > 0.001 {
            finalR = weightedR / totalWeight
            finalG = weightedG / totalWeight
            finalB = weightedB / totalWeight
        } else if fallbackCount > 0.001 {
            finalR = fallbackR / fallbackCount
            finalG = fallbackG / fallbackCount
            finalB = fallbackB / fallbackCount
        } else {
            return (.black, WardrobeColor.black.hex)
        }

        let matched = WardrobeColor.closest(toRed: finalR, green: finalG, blue: finalB)
        return (matched, matched.hex)
    }

    #if canImport(UIKit)
    /// Renders a `UIImage` into a normalized `.up` orientation, downscaling safely to preserve memory.
    public static func orientUpright(_ image: UIImage, maxDimension: CGFloat = 1400) -> UIImage {
        let originalSize = image.size
        guard originalSize.width > 0, originalSize.height > 0 else { return image }

        let longest = max(originalSize.width, originalSize.height)
        if longest <= maxDimension && image.imageOrientation == .up && image.scale == 1.0 && image.cgImage != nil {
            return image
        }

        let ratio = longest > maxDimension ? (maxDimension / longest) : 1.0
        let targetSize = CGSize(
            width: max(1, floor(originalSize.width * ratio)),
            height: max(1, floor(originalSize.height * ratio))
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = false
        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    /// Attempts on-device Vision background removal on a bounded upright (`<= 1200px`) photo
    /// so 48MP iPhone camera frames never spike memory or return sideways cutouts.
    /// Falls back gracefully to the upright original photo if no subject is detected or unavailable on simulator.
    public static func removeBackground(from image: UIImage) -> (image: UIImage, didRemoveBackground: Bool) {
        let upright = orientUpright(image, maxDimension: 1200)
        if let cgImage = upright.cgImage,
           let maskedCG = try? removeBackground(from: cgImage, orientation: .up) {
            return (UIImage(cgImage: maskedCG, scale: 1.0, orientation: .up), true)
        }
        return (upright, false)
    }

    public static func extractDominantColor(from image: UIImage) -> (color: WardrobeColor, hex: String) {
        if let cgImage = image.cgImage {
            return extractDominantColor(from: cgImage, orientation: CGImagePropertyOrientation(image.imageOrientation))
        }
        let upright = orientUpright(image, maxDimension: 300)
        guard let cgImage = upright.cgImage else {
            return (.black, WardrobeColor.black.hex)
        }
        return extractDominantColor(from: cgImage, orientation: .up)
    }

    /// Full async pipeline running Vision foreground cutout + dominant color detection off the main actor.
    public static func processGarmentPhoto(
        _ image: UIImage,
        removeBackground shouldRemoveBackground: Bool = true
    ) async -> ProcessedGarmentPhoto {
        await Task.detached(priority: .userInitiated) {
            let uprightOriginal = orientUpright(image, maxDimension: 1200)
            let cutoutResult: (image: UIImage, didRemoveBackground: Bool)
            if shouldRemoveBackground {
                cutoutResult = removeBackground(from: uprightOriginal)
            } else {
                cutoutResult = (uprightOriginal, false)
            }

            let primaryForColor = cutoutResult.didRemoveBackground ? cutoutResult.image : uprightOriginal
            let colorInfo = extractDominantColor(from: primaryForColor)
            let thumb = orientUpright(cutoutResult.image, maxDimension: 360)

            return ProcessedGarmentPhoto(
                originalImage: uprightOriginal,
                cutoutImage: cutoutResult.image,
                thumbnailImage: thumb,
                didRemoveBackground: cutoutResult.didRemoveBackground,
                detectedColor: colorInfo.color,
                detectedColorHex: colorInfo.hex
            )
        }.value
    }
    #endif
}
