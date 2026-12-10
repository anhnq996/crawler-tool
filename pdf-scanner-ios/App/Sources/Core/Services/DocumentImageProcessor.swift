import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

public enum DocumentImageProcessor {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    public static func applyFilter(
        _ preset: ScanFilterPreset,
        to image: UIImage,
        rotationDegrees: Int = 0,
        maxDimension: CGFloat? = nil
    ) -> UIImage {
        let upImage = normalizedUpImage(image)
        let sizedImage: UIImage
        if let maxDimension {
            sizedImage = downsample(upImage, maxDimension: maxDimension)
        } else {
            sizedImage = upImage
        }

        let rotated = rotateImage(sizedImage, clockwiseDegrees: rotationDegrees)
        guard preset != .original else {
            return rotated
        }

        guard let inputCI = CIImage(image: rotated) else {
            return rotated
        }

        let outputCI = buildFilterChain(preset: preset, input: inputCI)
        return renderCIImage(outputCI, scale: rotated.scale) ?? rotated
    }

    public static func buildFilterChain(preset: ScanFilterPreset, input: CIImage) -> CIImage {
        switch preset {
        case .original:
            return input

        case .magicColor:
            let shadowLift = CIFilter.highlightShadowAdjust()
            shadowLift.inputImage = input
            shadowLift.highlightAmount = 0.86
            shadowLift.shadowAmount = 0.45
            let step1 = shadowLift.outputImage ?? input

            let exposure = CIFilter.exposureAdjust()
            exposure.inputImage = step1
            exposure.ev = 0.24
            let step2 = exposure.outputImage ?? step1

            let color = CIFilter.colorControls()
            color.inputImage = step2
            color.saturation = 1.12
            color.brightness = 0.04
            color.contrast = 1.24
            let step3 = color.outputImage ?? step2

            let unsharp = CIFilter.unsharpMask()
            unsharp.inputImage = step3
            unsharp.radius = 1.8
            unsharp.intensity = 0.55
            return unsharp.outputImage ?? step3

        case .crispDocument:
            let shadowLift = CIFilter.highlightShadowAdjust()
            shadowLift.inputImage = input
            shadowLift.highlightAmount = 0.92
            shadowLift.shadowAmount = 0.52
            let step1 = shadowLift.outputImage ?? input

            let exposure = CIFilter.exposureAdjust()
            exposure.inputImage = step1
            exposure.ev = 0.34
            let step2 = exposure.outputImage ?? step1

            let tone = CIFilter.toneCurve()
            tone.inputImage = step2
            tone.point0 = CGPoint(x: 0.0, y: 0.0)
            tone.point1 = CGPoint(x: 0.20, y: 0.08)
            tone.point2 = CGPoint(x: 0.50, y: 0.56)
            tone.point3 = CGPoint(x: 0.80, y: 0.95)
            tone.point4 = CGPoint(x: 1.0, y: 1.0)
            let step3 = tone.outputImage ?? step2

            let color = CIFilter.colorControls()
            color.inputImage = step3
            color.saturation = 0.72
            color.brightness = 0.06
            color.contrast = 1.38
            let step4 = color.outputImage ?? step3

            let unsharp = CIFilter.unsharpMask()
            unsharp.inputImage = step4
            unsharp.radius = 2.0
            unsharp.intensity = 0.65
            return unsharp.outputImage ?? step4

        case .grayscale:
            let color = CIFilter.colorControls()
            color.inputImage = input
            color.saturation = 0.0
            color.brightness = 0.04
            color.contrast = 1.22
            let step1 = color.outputImage ?? input

            let unsharp = CIFilter.unsharpMask()
            unsharp.inputImage = step1
            unsharp.radius = 1.4
            unsharp.intensity = 0.45
            return unsharp.outputImage ?? step1

        case .blackAndWhite:
            let color = CIFilter.colorControls()
            color.inputImage = input
            color.saturation = 0.0
            color.brightness = 0.12
            color.contrast = 2.05
            let step1 = color.outputImage ?? input

            let tone = CIFilter.toneCurve()
            tone.inputImage = step1
            tone.point0 = CGPoint(x: 0.0, y: 0.0)
            tone.point1 = CGPoint(x: 0.30, y: 0.02)
            tone.point2 = CGPoint(x: 0.52, y: 0.50)
            tone.point3 = CGPoint(x: 0.72, y: 0.98)
            tone.point4 = CGPoint(x: 1.0, y: 1.0)
            let step2 = tone.outputImage ?? step1

            let unsharp = CIFilter.unsharpMask()
            unsharp.inputImage = step2
            unsharp.radius = 1.6
            unsharp.intensity = 0.50
            return unsharp.outputImage ?? step2
        }
    }

    public static func renderCIImage(_ ciImage: CIImage, scale: CGFloat = 1.0) -> UIImage? {
        let extent = ciImage.extent.integral
        guard !extent.isEmpty,
              let cgImage = ciContext.createCGImage(ciImage, from: extent) else {
            return nil
        }
        return UIImage(cgImage: cgImage, scale: scale, orientation: .up)
    }

    public static func compositeSignature(
        _ signature: UIImage,
        onto baseImage: UIImage,
        normalizedRect: NormalizedRect
    ) -> UIImage {
        let size = baseImage.size
        guard size.width > 0, size.height > 0 else { return baseImage }

        let targetBox = CGRect(
            x: CGFloat(normalizedRect.x) * size.width,
            y: CGFloat(normalizedRect.y) * size.height,
            width: CGFloat(normalizedRect.width) * size.width,
            height: CGFloat(normalizedRect.height) * size.height
        )
        let drawRect = aspectFitRect(contentSize: signature.size, in: targetBox)

        let format = UIGraphicsImageRendererFormat()
        format.scale = baseImage.scale
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            baseImage.draw(in: CGRect(origin: .zero, size: size))
            signature.draw(in: drawRect)
        }
    }

    public static func downsample(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxDimension, longest > 0, maxDimension > 0 else {
            return image
        }
        let ratio = maxDimension / longest
        let newSize = CGSize(
            width: max(1, (size.width * ratio).rounded()),
            height: max(1, (size.height * ratio).rounded())
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    public static func normalizedUpImage(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else { return image }
        let size = image.size
        guard size.width > 0, size.height > 0 else { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    public static func rotateImage(_ image: UIImage, clockwiseDegrees: Int) -> UIImage {
        let normalized = ScannedPage.normalizedRotation(clockwiseDegrees)
        guard normalized != 0 else { return image }

        let size = image.size
        guard size.width > 0, size.height > 0 else { return image }

        let targetSize: CGSize = (normalized == 90 || normalized == 270)
            ? CGSize(width: size.height, height: size.width)
            : size

        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            cg.translateBy(x: targetSize.width / 2.0, y: targetSize.height / 2.0)
            cg.rotate(by: CGFloat(normalized) * .pi / 180.0)
            image.draw(in: CGRect(
                x: -size.width / 2.0,
                y: -size.height / 2.0,
                width: size.width,
                height: size.height
            ))
        }
    }

    public static func aspectFitRect(contentSize: CGSize, in bounds: CGRect) -> CGRect {
        guard contentSize.width > 0,
              contentSize.height > 0,
              bounds.width > 0,
              bounds.height > 0 else {
            return bounds
        }
        let scale = min(bounds.width / contentSize.width, bounds.height / contentSize.height)
        let fittedSize = CGSize(width: contentSize.width * scale, height: contentSize.height * scale)
        return CGRect(
            x: bounds.midX - fittedSize.width / 2.0,
            y: bounds.midY - fittedSize.height / 2.0,
            width: fittedSize.width,
            height: fittedSize.height
        )
    }
}
