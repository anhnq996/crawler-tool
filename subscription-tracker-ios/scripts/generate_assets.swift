#!/usr/bin/env swift

import AppKit
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - Color & Geometry Helpers

let sRGBColorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

struct RGBA {
    let r: CGFloat
    let g: CGFloat
    let b: CGFloat
    let a: CGFloat

    init(hex: UInt32, alpha: CGFloat = 1.0) {
        self.r = CGFloat((hex >> 16) & 0xFF) / 255.0
        self.g = CGFloat((hex >> 8) & 0xFF) / 255.0
        self.b = CGFloat(hex & 0xFF) / 255.0
        self.a = alpha
    }

    init(r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat = 1.0) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    var cgColor: CGColor {
        CGColor(colorSpace: sRGBColorSpace, components: [r, g, b, a])!
    }

    var nsColor: NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    func withAlpha(_ alpha: CGFloat) -> RGBA {
        RGBA(r: r, g: g, b: b, a: alpha)
    }
}

func makeOpaqueContext(width: Int, height: Int) -> CGContext {
    let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue)
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: sRGBColorSpace,
        bitmapInfo: bitmapInfo.rawValue
    ) else {
        fatalError("Failed to create opaque CGContext \(width)x\(height)")
    }
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    return ctx
}

func makeAlphaContext(width: Int, height: Int) -> CGContext {
    let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: sRGBColorSpace,
        bitmapInfo: bitmapInfo.rawValue
    ) else {
        fatalError("Failed to create alpha CGContext \(width)x\(height)")
    }
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    return ctx
}

func saveOpaquePNG(_ image: CGImage, to url: URL) throws {
    try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )

    // Ensure the CGImage is strictly opaque (noneSkipLast) in sRGB
    let opaqueImage: CGImage
    if image.alphaInfo == .noneSkipLast || image.alphaInfo == .none {
        opaqueImage = image
    } else {
        let ctx = makeOpaqueContext(width: image.width, height: image.height)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        opaqueImage = ctx.makeImage()!
    }

    guard let dest = CGImageDestinationCreateWithURL(
        url as CFURL,
        UTType.png.identifier as CFString,
        1,
        nil
    ) else {
        throw NSError(domain: "AssetGen", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not create PNG destination at \(url.path)"])
    }

    let properties: [CFString: Any] = [
        kCGImagePropertyPNGDictionary: [
            kCGImagePropertyPNGInterlaceType: 0
        ]
    ]
    CGImageDestinationAddImage(dest, opaqueImage, properties as CFDictionary)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "AssetGen", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize PNG at \(url.path)"])
    }
}

func loadCGImage(from url: URL) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(source, 0, nil)
}

func resizeOpaqueImage(_ image: CGImage, width: Int, height: Int) -> CGImage {
    let ctx = makeOpaqueContext(width: width, height: height)
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return ctx.makeImage()!
}

func drawLinearGradient(
    in ctx: CGContext,
    colors: [RGBA],
    locations: [CGFloat],
    start: CGPoint,
    end: CGPoint
) {
    let cgColors = colors.map(\.cgColor) as CFArray
    guard let gradient = CGGradient(colorsSpace: sRGBColorSpace, colors: cgColors, locations: locations) else { return }
    ctx.drawLinearGradient(
        gradient,
        start: start,
        end: end,
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
}

func drawRadialGradient(
    in ctx: CGContext,
    colors: [RGBA],
    locations: [CGFloat],
    center: CGPoint,
    startRadius: CGFloat = 0,
    endRadius: CGFloat
) {
    let cgColors = colors.map(\.cgColor) as CFArray
    guard let gradient = CGGradient(colorsSpace: sRGBColorSpace, colors: cgColors, locations: locations) else { return }
    ctx.drawRadialGradient(
        gradient,
        startCenter: center,
        startRadius: startRadius,
        endCenter: center,
        endRadius: endRadius,
        options: [.drawsAfterEndLocation]
    )
}

func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    let r = min(radius, min(rect.width, rect.height) / 2.0)
    return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
}

// MARK: - App Icon Renderer: Ensō Countdown Radar Ring

enum IconVariant: String {
    case light
    case dark
    case tinted
}

/// Builds a smooth, tapered geometric Ensō arc ribbon with hemispherical endcaps.
/// Angles are in radians (standard CG math: 0 = 3 o'clock, pi/2 = 12 o'clock, counter-clockwise).
func makeTaperedEnsoPath(
    center: CGPoint,
    radius: CGFloat,
    startAngle: CGFloat,
    endAngle: CGFloat,
    steps: Int = 360
) -> CGPath {
    // Taper profile: smooth calligraphic Ensō swell — slender poised tail (t = 0),
    // generous architectural body through left & bottom curve, balanced confident head (t = 1).
    func halfWidth(at t: CGFloat) -> CGFloat {
        let baseMin: CGFloat = 28.0
        let swellPeak: CGFloat = 29.0
        // Smooth sine-squared ease avoids any pinch near the tail
        let s = sin(t * .pi)
        let swell = pow(s, 0.85) * swellPeak
        let headWeight = (1.0 - cos(t * .pi)) * 0.5 * 14.0
        return baseMin + swell + headWeight
    }

    var outerPoints: [CGPoint] = []
    var innerPoints: [CGPoint] = []
    outerPoints.reserveCapacity(steps + 1)
    innerPoints.reserveCapacity(steps + 1)

    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps)
        let angle = startAngle + (endAngle - startAngle) * t
        let hw = halfWidth(at: t)
        let cosA = cos(angle)
        let sinA = sin(angle)
        outerPoints.append(CGPoint(x: center.x + (radius + hw) * cosA, y: center.y + (radius + hw) * sinA))
        innerPoints.append(CGPoint(x: center.x + (radius - hw) * cosA, y: center.y + (radius - hw) * sinA))
    }

    let path = CGMutablePath()
    path.move(to: outerPoints[0])
    for i in 1...steps {
        path.addLine(to: outerPoints[i])
    }

    // Rounded endcap at endAngle (leading head)
    let endHW = halfWidth(at: 1.0)
    let endCapCenter = CGPoint(
        x: center.x + radius * cos(endAngle),
        y: center.y + radius * sin(endAngle)
    )
    let capSteps = 24
    for i in 1...capSteps {
        let frac = CGFloat(i) / CGFloat(capSteps)
        // Outer point is at angle endAngle, inner point is at endAngle + pi
        let capAngle = endAngle + frac * .pi
        path.addLine(to: CGPoint(
            x: endCapCenter.x + endHW * cos(capAngle),
            y: endCapCenter.y + endHW * sin(capAngle)
        ))
    }

    // Inner edge returning to startAngle
    for i in stride(from: steps, through: 0, by: -1) {
        path.addLine(to: innerPoints[i])
    }

    // Rounded endcap at startAngle (trailing tail)
    let startHW = halfWidth(at: 0.0)
    let startCapCenter = CGPoint(
        x: center.x + radius * cos(startAngle),
        y: center.y + radius * sin(startAngle)
    )
    for i in 1...capSteps {
        let frac = CGFloat(i) / CGFloat(capSteps)
        let capAngle = (startAngle + .pi) + frac * .pi
        path.addLine(to: CGPoint(
            x: startCapCenter.x + startHW * cos(capAngle),
            y: startCapCenter.y + startHW * sin(capAngle)
        ))
    }

    path.closeSubpath()
    return path
}

func renderAppIcon(variant: IconVariant, size: Int = 1024) -> CGImage {
    let ctx = makeOpaqueContext(width: size, height: size)
    let scale = CGFloat(size) / 1024.0
    ctx.scaleBy(x: scale, y: scale)

    let bounds = CGRect(x: 0, y: 0, width: 1024, height: 1024)
    let center = CGPoint(x: 512, y: 512)

    // 1. Rich Architectural Background Canvas
    switch variant {
    case .light:
        // Deep royal cobalt -> luminous indigo -> oceanic deep teal
        drawLinearGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0x0B1B54),
                RGBA(hex: 0x163EC2),
                RGBA(hex: 0x0D4F7A)
            ],
            locations: [0.0, 0.52, 1.0],
            start: CGPoint(x: 120, y: 1024),
            end: CGPoint(x: 920, y: 0)
        )
        // Subtle top-left atmospheric skylight glow
        drawRadialGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0x3B82F6, alpha: 0.42),
                RGBA(hex: 0x1D4ED8, alpha: 0.14),
                RGBA(hex: 0x1D4ED8, alpha: 0.0)
            ],
            locations: [0.0, 0.48, 1.0],
            center: CGPoint(x: 310, y: 740),
            endRadius: 640
        )
        // Subtle bottom-right cyan-teal luminescence
        drawRadialGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0x06B6D4, alpha: 0.24),
                RGBA(hex: 0x0E7490, alpha: 0.0)
            ],
            locations: [0.0, 1.0],
            center: CGPoint(x: 780, y: 240),
            endRadius: 560
        )
        // Gentle vignette for depth
        drawRadialGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0x000000, alpha: 0.0),
                RGBA(hex: 0x060E2C, alpha: 0.28)
            ],
            locations: [0.58, 1.0],
            center: center,
            endRadius: 720
        )

    case .dark:
        // Sleek dark obsidian canvas (#0B0E14) with deep nocturnal slate radial depth
        ctx.setFillColor(RGBA(hex: 0x0B0E14).cgColor)
        ctx.fill(bounds)
        drawRadialGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0x16223D, alpha: 0.92),
                RGBA(hex: 0x0F1524, alpha: 0.55),
                RGBA(hex: 0x0B0E14, alpha: 0.0)
            ],
            locations: [0.0, 0.55, 1.0],
            center: CGPoint(x: 490, y: 540),
            endRadius: 620
        )
        // Faint cobalt aura behind the ring
        drawRadialGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0x2563EB, alpha: 0.22),
                RGBA(hex: 0x2563EB, alpha: 0.0)
            ],
            locations: [0.0, 1.0],
            center: CGPoint(x: 450, y: 470),
            endRadius: 430
        )

    case .tinted:
        // High-contrast pure neutral monochrome dark canvas for iOS 18+/26 tinted Home Screen
        ctx.setFillColor(RGBA(hex: 0x0A0A0A).cgColor)
        ctx.fill(bounds)
        drawRadialGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0x222222, alpha: 0.90),
                RGBA(hex: 0x0A0A0A, alpha: 0.0)
            ],
            locations: [0.0, 1.0],
            center: center,
            endRadius: 620
        )
    }

    // 2. Subtle Concentric Radar Hairlines (architectural radar identity without hard sweep seam)
    ctx.saveGState()
    let guideColor: RGBA
    switch variant {
    case .light:  guideColor = RGBA(hex: 0xFFFFFF, alpha: 0.085)
    case .dark:   guideColor = RGBA(hex: 0x60A5FA, alpha: 0.09)
    case .tinted: guideColor = RGBA(hex: 0xFFFFFF, alpha: 0.075)
    }
    ctx.setStrokeColor(guideColor.cgColor)
    ctx.setLineWidth(3.0)
    for r in [CGFloat(162), CGFloat(396)] {
        ctx.addArc(center: center, radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        ctx.strokePath()
    }
    ctx.restoreGState()

    // Soft atmospheric radar glow behind top-right pulse quadrant (seamless, zero hard edges)
    let quadrantGlowColor: RGBA
    switch variant {
    case .light:  quadrantGlowColor = RGBA(hex: 0x34D399, alpha: 0.14)
    case .dark:   quadrantGlowColor = RGBA(hex: 0x34D399, alpha: 0.14)
    case .tinted: quadrantGlowColor = RGBA(hex: 0xFFFFFF, alpha: 0.10)
    }
    drawRadialGradient(
        in: ctx,
        colors: [quadrantGlowColor, quadrantGlowColor.withAlpha(0.0)],
        locations: [0.0, 1.0],
        center: CGPoint(x: center.x + 190, y: center.y + 195),
        endRadius: 310
    )

    // 3. Secondary Inner Countdown Arc (minimalist concentric depth, lower-left quadrant)
    ctx.saveGState()
    let innerArcColor: RGBA
    switch variant {
    case .light:  innerArcColor = RGBA(hex: 0xBAE6FD, alpha: 0.36)
    case .dark:   innerArcColor = RGBA(hex: 0x38BDF8, alpha: 0.30)
    case .tinted: innerArcColor = RGBA(hex: 0xD4D4D4, alpha: 0.30)
    }
    ctx.setStrokeColor(innerArcColor.cgColor)
    ctx.setLineWidth(26.0)
    ctx.setLineCap(.round)
    ctx.addArc(
        center: center,
        radius: 162,
        startAngle: 158.0 * .pi / 180.0,
        endAngle: 298.0 * .pi / 180.0,
        clockwise: false
    )
    ctx.strokePath()
    ctx.restoreGState()

    // 4. Primary Hero Mark: Tapered Geometric Ensō Countdown Ring
    // Sweeps 286° counter-clockwise from 84° (just right of 12 o'clock) to 370° (10°, just below 1:30),
    // leaving a poised 74° open gap centered directly at 47° (top-right) for the Emerald Pulse Dot.
    let ensoRadius: CGFloat = 282.0
    let startDeg: CGFloat = 84.0
    let endDeg: CGFloat = 370.0
    let ensoPath = makeTaperedEnsoPath(
        center: center,
        radius: ensoRadius,
        startAngle: startDeg * .pi / 180.0,
        endAngle: endDeg * .pi / 180.0
    )

    // Soft ambient under-shadow / glow beneath the Ensō ring
    ctx.saveGState()
    switch variant {
    case .light:
        ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 48, color: RGBA(hex: 0x040B29, alpha: 0.45).cgColor)
    case .dark:
        ctx.setShadow(offset: CGSize(width: 0, height: 0), blur: 52, color: RGBA(hex: 0x2563EB, alpha: 0.52).cgColor)
    case .tinted:
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 36, color: RGBA(hex: 0xFFFFFF, alpha: 0.16).cgColor)
    }
    ctx.addPath(ensoPath)
    ctx.setFillColor(RGBA(hex: 0xFFFFFF, alpha: 1.0).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Clipped gradient fill for the Ensō ring itself
    ctx.saveGState()
    ctx.addPath(ensoPath)
    ctx.clip()
    switch variant {
    case .light:
        drawLinearGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0xE0F7FF),
                RGBA(hex: 0xFFFFFF),
                RGBA(hex: 0xCFE8FF),
                RGBA(hex: 0x7DD3FC)
            ],
            locations: [0.0, 0.35, 0.72, 1.0],
            start: CGPoint(x: 240, y: 840),
            end: CGPoint(x: 820, y: 220)
        )
    case .dark:
        drawLinearGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0x93C5FD),
                RGBA(hex: 0x60A5FA),
                RGBA(hex: 0x38BDF8),
                RGBA(hex: 0x67E8F9)
            ],
            locations: [0.0, 0.36, 0.72, 1.0],
            start: CGPoint(x: 210, y: 810),
            end: CGPoint(x: 830, y: 240)
        )
    case .tinted:
        drawLinearGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0xFFFFFF),
                RGBA(hex: 0xEEEEEE),
                RGBA(hex: 0xCCCCCC)
            ],
            locations: [0.0, 0.55, 1.0],
            start: CGPoint(x: 220, y: 820),
            end: CGPoint(x: 820, y: 220)
        )
    }

    // Crisp subtle specular rim highlight on upper-left arc
    ctx.setStrokeColor(RGBA(hex: 0xFFFFFF, alpha: variant == .dark ? 0.32 : 0.45).cgColor)
    ctx.setLineWidth(6.0)
    ctx.addPath(ensoPath)
    ctx.strokePath()
    ctx.restoreGState()

    // 5. Hero Accent: Emerald Pulse Dot poised in the Ensō opening (~47°)
    let dotAngle: CGFloat = 47.0 * .pi / 180.0
    let dotCenter = CGPoint(
        x: center.x + ensoRadius * cos(dotAngle),
        y: center.y + ensoRadius * sin(dotAngle)
    )
    let dotRadius: CGFloat = 58.0

    // Concentric emerald/monochrome pulse bloom
    switch variant {
    case .light:
        drawRadialGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0x34D399, alpha: 0.55),
                RGBA(hex: 0x10B981, alpha: 0.22),
                RGBA(hex: 0x10B981, alpha: 0.0)
            ],
            locations: [0.0, 0.52, 1.0],
            center: dotCenter,
            endRadius: 158
        )
    case .dark:
        drawRadialGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0x34D399, alpha: 0.60),
                RGBA(hex: 0x10B981, alpha: 0.24),
                RGBA(hex: 0x10B981, alpha: 0.0)
            ],
            locations: [0.0, 0.52, 1.0],
            center: dotCenter,
            endRadius: 168
        )
    case .tinted:
        drawRadialGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0xFFFFFF, alpha: 0.42),
                RGBA(hex: 0xFFFFFF, alpha: 0.14),
                RGBA(hex: 0xFFFFFF, alpha: 0.0)
            ],
            locations: [0.0, 0.52, 1.0],
            center: dotCenter,
            endRadius: 152
        )
    }

    // Fine pulse ring around dot
    ctx.saveGState()
    let haloRingColor: RGBA = (variant == .tinted)
        ? RGBA(hex: 0xFFFFFF, alpha: 0.34)
        : RGBA(hex: 0x6EE7B7, alpha: 0.42)
    ctx.setStrokeColor(haloRingColor.cgColor)
    ctx.setLineWidth(5.5)
    ctx.addArc(center: dotCenter, radius: dotRadius + 28, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()
    ctx.restoreGState()

    // Modern Apple-grade flat-luminous Pulse Orb (no plastic marble specular)
    ctx.saveGState()
    let dotRect = CGRect(
        x: dotCenter.x - dotRadius,
        y: dotCenter.y - dotRadius,
        width: dotRadius * 2,
        height: dotRadius * 2
    )
    ctx.setShadow(
        offset: CGSize(width: 0, height: -10),
        blur: 28,
        color: RGBA(hex: 0x022C22, alpha: variant == .tinted ? 0.28 : 0.45).cgColor
    )
    ctx.addEllipse(in: dotRect)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addEllipse(in: dotRect)
    ctx.clip()
    switch variant {
    case .light, .dark:
        drawLinearGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0x6EE7B7),
                RGBA(hex: 0x34D399),
                RGBA(hex: 0x059669)
            ],
            locations: [0.0, 0.45, 1.0],
            start: CGPoint(x: dotRect.minX, y: dotRect.maxY),
            end: CGPoint(x: dotRect.maxX, y: dotRect.minY)
        )
    case .tinted:
        drawLinearGradient(
            in: ctx,
            colors: [
                RGBA(hex: 0xFFFFFF),
                RGBA(hex: 0xE5E5E5),
                RGBA(hex: 0xB8B8B8)
            ],
            locations: [0.0, 0.50, 1.0],
            start: CGPoint(x: dotRect.minX, y: dotRect.maxY),
            end: CGPoint(x: dotRect.maxX, y: dotRect.minY)
        )
    }
    // Delicate translucent glass rim inside orb
    ctx.addEllipse(in: dotRect.insetBy(dx: 2.5, dy: 2.5))
    ctx.setStrokeColor(RGBA(hex: 0xFFFFFF, alpha: 0.35).cgColor)
    ctx.setLineWidth(5.0)
    ctx.strokePath()
    ctx.restoreGState()

    // Subtle crisp inner pulse center anchor dot (tiny radar origin pin at center for calm geometric balance)
    ctx.saveGState()
    let originRadius: CGFloat = 14.0
    let originColor: RGBA
    switch variant {
    case .light:  originColor = RGBA(hex: 0xFFFFFF, alpha: 0.42)
    case .dark:   originColor = RGBA(hex: 0x60A5FA, alpha: 0.45)
    case .tinted: originColor = RGBA(hex: 0xFFFFFF, alpha: 0.38)
    }
    ctx.setFillColor(originColor.cgColor)
    ctx.fillEllipse(in: CGRect(
        x: center.x - originRadius,
        y: center.y - originRadius,
        width: originRadius * 2,
        height: originRadius * 2
    ))
    ctx.restoreGState()

    return ctx.makeImage()!
}

func generateAllIcons(projectRoot: URL) throws {
    let iconSetDir = projectRoot.appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset")
    let marketingURL = projectRoot.appendingPathComponent("AppStoreMetadata/AppIcon-Marketing-1024.png")
    let sizesDir = projectRoot.appendingPathComponent("AppStoreMetadata/app-icon-sizes")

    print("Rendering Kanso Ensō Countdown Radar Ring App Icons...")
    let light1024 = renderAppIcon(variant: .light, size: 1024)
    let dark1024 = renderAppIcon(variant: .dark, size: 1024)
    let tinted1024 = renderAppIcon(variant: .tinted, size: 1024)

    try saveOpaquePNG(light1024, to: iconSetDir.appendingPathComponent("AppIcon-Light-1024.png"))
    try saveOpaquePNG(dark1024, to: iconSetDir.appendingPathComponent("AppIcon-Dark-1024.png"))
    try saveOpaquePNG(tinted1024, to: iconSetDir.appendingPathComponent("AppIcon-Tinted-1024.png"))
    try saveOpaquePNG(light1024, to: marketingURL)

    // Export complete legacy/reference icon sizes
    let legacySizes = [20, 29, 40, 58, 60, 76, 80, 87, 120, 152, 167, 180, 1024]
    for s in legacySizes {
        let resized = (s == 1024) ? light1024 : resizeOpaqueImage(light1024, width: s, height: s)
        let outURL = sizesDir.appendingPathComponent("AppIcon-\(s)x\(s).png")
        try saveOpaquePNG(resized, to: outURL)
    }

    print("Generated 3 universal AppIcon variants (Light/Dark/Tinted), Marketing 1024px, and \(legacySizes.count) reference sizes.")
}

// MARK: - App Store Connect Screenshot Compositor

struct ScreenshotFrameSpec {
    let key: String
    let badge: String
    let headline: String
    let subtitle: String
    let bgTop: RGBA
    let bgMid: RGBA
    let bgBottom: RGBA
    let glowPrimary: RGBA
    let glowSecondary: RGBA
    let badgeAccent: RGBA
}

struct ExportSlotSpec {
    let folderName: String
    let width: Int
    let height: Int
    let isIPad: Bool
    let isCompactPhone: Bool // 5.5" 16:9 aspect
}

let storyboardFrames: [ScreenshotFrameSpec] = [
    ScreenshotFrameSpec(
        key: "01_radar",
        badge: "FREE TRIAL RADAR",
        headline: "Never pay for a\nforgotten trial again",
        subtitle: "Smart 3d, 24h & 2h alerts before renewals hit.",
        bgTop: RGBA(hex: 0x0A1536),
        bgMid: RGBA(hex: 0x163A94),
        bgBottom: RGBA(hex: 0x0B1D47),
        glowPrimary: RGBA(hex: 0x3B82F6, alpha: 0.42),
        glowSecondary: RGBA(hex: 0x10B981, alpha: 0.24),
        badgeAccent: RGBA(hex: 0x34D399)
    ),
    ScreenshotFrameSpec(
        key: "02_scanner",
        badge: "ON-DEVICE SMART SCAN",
        headline: "Import all your\nsubscriptions in seconds",
        subtitle: "Snap receipts or Apple Subscriptions — 100% private.",
        bgTop: RGBA(hex: 0x091930),
        bgMid: RGBA(hex: 0x103F6E),
        bgBottom: RGBA(hex: 0x082338),
        glowPrimary: RGBA(hex: 0x06B6D4, alpha: 0.36),
        glowSecondary: RGBA(hex: 0x3B82F6, alpha: 0.28),
        badgeAccent: RGBA(hex: 0x38BDF8)
    ),
    ScreenshotFrameSpec(
        key: "03_calendar",
        badge: "VISUAL BILLING CALENDAR",
        headline: "See every upcoming\nrenewal at a glance",
        subtitle: "Color-coded monthly forecast & daily spend view.",
        bgTop: RGBA(hex: 0x0D162D),
        bgMid: RGBA(hex: 0x1D3B82),
        bgBottom: RGBA(hex: 0x0E1F42),
        glowPrimary: RGBA(hex: 0x60A5FA, alpha: 0.34),
        glowSecondary: RGBA(hex: 0x6366F1, alpha: 0.24),
        badgeAccent: RGBA(hex: 0x60A5FA)
    ),
    ScreenshotFrameSpec(
        key: "04_cancel",
        badge: "HONEST CANCEL GUIDES",
        headline: "Honest cancel guides.\nThe right link, every time.",
        subtitle: "Direct official steps & a live money-saved counter.",
        bgTop: RGBA(hex: 0x071C22),
        bgMid: RGBA(hex: 0x0D4A4E),
        bgBottom: RGBA(hex: 0x08262E),
        glowPrimary: RGBA(hex: 0x10B981, alpha: 0.38),
        glowSecondary: RGBA(hex: 0x0EA5E9, alpha: 0.22),
        badgeAccent: RGBA(hex: 0x34D399)
    ),
    ScreenshotFrameSpec(
        key: "05_insights_payonce",
        badge: "32 CURRENCIES · PAY ONCE",
        headline: "Every currency. One clear\ntotal. Pay once.",
        subtitle: "Category charts, FX totals & optional lifetime Pro.",
        bgTop: RGBA(hex: 0x0B1022),
        bgMid: RGBA(hex: 0x1E2F6B),
        bgBottom: RGBA(hex: 0x101835),
        glowPrimary: RGBA(hex: 0x3B82F6, alpha: 0.35),
        glowSecondary: RGBA(hex: 0xF59E0B, alpha: 0.22),
        badgeAccent: RGBA(hex: 0xFBBF24)
    )
]

let exportSlots: [ExportSlotSpec] = [
    ExportSlotSpec(folderName: "iphone-6.9-1320x2868", width: 1320, height: 2868, isIPad: false, isCompactPhone: false),
    ExportSlotSpec(folderName: "iphone-6.9-1290x2796", width: 1290, height: 2796, isIPad: false, isCompactPhone: false),
    ExportSlotSpec(folderName: "iphone-6.5-1284x2778", width: 1284, height: 2778, isIPad: false, isCompactPhone: false),
    ExportSlotSpec(folderName: "iphone-5.5-1242x2208", width: 1242, height: 2208, isIPad: false, isCompactPhone: true),
    ExportSlotSpec(folderName: "ipad-13-2064x2752",   width: 2064, height: 2752, isIPad: true,  isCompactPhone: false)
]

func makeDisplayFont(size: CGFloat, weight: NSFont.Weight, rounded: Bool = false) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    if rounded, let descriptor = base.fontDescriptor.withDesign(.rounded),
       let roundedFont = NSFont(descriptor: descriptor, size: size) {
        return roundedFont
    }
    return base
}

func drawAttributedCenteredText(
    in ctx: CGContext,
    text: String,
    font: NSFont,
    color: RGBA,
    tracking: CGFloat = 0,
    lineSpacing: CGFloat = 0,
    maxWidth: CGFloat,
    topYFromBottom: CGFloat // CG coordinates (y increases upward)
) -> CGFloat {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    paragraph.lineSpacing = lineSpacing
    paragraph.lineBreakMode = .byWordWrapping

    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color.nsColor,
        .paragraphStyle: paragraph,
        .kern: tracking
    ]
    let attrStr = NSAttributedString(string: text, attributes: attrs)
    let framesetter = CTFramesetterCreateWithAttributedString(attrStr as CFAttributedString)
    let suggested = CTFramesetterSuggestFrameSizeWithConstraints(
        framesetter,
        CFRange(location: 0, length: attrStr.length),
        nil,
        CGSize(width: maxWidth, height: 2000),
        nil
    )
    let boxHeight = ceil(suggested.height) + 8
    let drawRect = CGRect(
        x: (CGFloat(ctx.width) - maxWidth) / 2.0,
        y: topYFromBottom - boxHeight,
        width: maxWidth,
        height: boxHeight
    )

    let path = CGPath(rect: drawRect, transform: nil)
    let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0), path, nil)
    ctx.saveGState()
    ctx.textMatrix = .identity
    CTFrameDraw(frame, ctx)
    ctx.restoreGState()

    return boxHeight
}

func resolveRawScreenshotURL(rawDir: URL, frameKey: String, isIPad: Bool) -> URL? {
    let candidates: [URL] = isIPad
        ? [
            rawDir.appendingPathComponent("ipad/\(frameKey).png"),
            rawDir.appendingPathComponent("\(frameKey)_ipad.png"),
            rawDir.appendingPathComponent("ipad-\(frameKey).png"),
            rawDir.appendingPathComponent("\(frameKey).png")
        ]
        : [
            rawDir.appendingPathComponent("iphone/\(frameKey).png"),
            rawDir.appendingPathComponent("\(frameKey)_iphone.png"),
            rawDir.appendingPathComponent("iphone-\(frameKey).png"),
            rawDir.appendingPathComponent("\(frameKey).png")
        ]

    for url in candidates {
        if FileManager.default.fileExists(atPath: url.path) {
            return url
        }
    }
    return nil
}

func compositeScreenshot(rawImage: CGImage, frame: ScreenshotFrameSpec, slot: ExportSlotSpec) -> CGImage {
    let W = CGFloat(slot.width)
    let H = CGFloat(slot.height)
    let ctx = makeOpaqueContext(width: slot.width, height: slot.height)

    // 1. Editorial Gradient Backdrop
    drawLinearGradient(
        in: ctx,
        colors: [frame.bgTop, frame.bgMid, frame.bgBottom],
        locations: [0.0, 0.46, 1.0],
        start: CGPoint(x: W * 0.2, y: H),
        end: CGPoint(x: W * 0.8, y: 0)
    )

    // Ambient radial glow behind top copy and device rim
    drawRadialGradient(
        in: ctx,
        colors: [frame.glowPrimary, frame.glowPrimary.withAlpha(0)],
        locations: [0.0, 1.0],
        center: CGPoint(x: W * 0.5, y: H * 0.72),
        endRadius: W * 0.78
    )
    drawRadialGradient(
        in: ctx,
        colors: [frame.glowSecondary, frame.glowSecondary.withAlpha(0)],
        locations: [0.0, 1.0],
        center: CGPoint(x: W * 0.85, y: H * 0.25),
        endRadius: W * 0.65
    )

    // Subtle decorative radar rings in upper backdrop (very faint, ties to App Icon motif)
    ctx.saveGState()
    ctx.setStrokeColor(RGBA(hex: 0xFFFFFF, alpha: 0.045).cgColor)
    ctx.setLineWidth(max(2.0, W * 0.0018))
    let motifCenter = CGPoint(x: W * 0.5, y: H * 0.76)
    for mult in [CGFloat(0.42), CGFloat(0.62), CGFloat(0.84)] {
        ctx.addArc(center: motifCenter, radius: W * mult, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        ctx.strokePath()
    }
    ctx.restoreGState()

    // 2. Typography Header (Eyebrow Badge + Headline + Subtitle)
    let topMargin: CGFloat = slot.isIPad ? H * 0.042 : (slot.isCompactPhone ? H * 0.036 : H * 0.044)
    let badgeFontSize: CGFloat = slot.isIPad ? 30 : (slot.isCompactPhone ? 24 : 28)
    let headlineFontSize: CGFloat = slot.isIPad ? 96 : (slot.isCompactPhone ? 68 : 80)
    let subtitleFontSize: CGFloat = slot.isIPad ? 42 : (slot.isCompactPhone ? 32 : 37)

    // Eyebrow capsule pill
    let badgeFont = makeDisplayFont(size: badgeFontSize, weight: .semibold)
    let badgeAttrs: [NSAttributedString.Key: Any] = [
        .font: badgeFont,
        .foregroundColor: RGBA(hex: 0xF8FAFC).nsColor,
        .kern: badgeFontSize * 0.11
    ]
    let badgeAttrStr = NSAttributedString(string: frame.badge, attributes: badgeAttrs)
    let badgeLine = CTLineCreateWithAttributedString(badgeAttrStr)
    let badgeTextBounds = CTLineGetBoundsWithOptions(badgeLine, [])

    let dotDiameter = badgeFontSize * 0.44
    let dotSpacing = badgeFontSize * 0.46
    let pillPadX = badgeFontSize * 0.95
    let pillHeight = badgeFontSize * 2.05
    let pillWidth = badgeTextBounds.width + dotDiameter + dotSpacing + pillPadX * 2
    let pillRect = CGRect(
        x: (W - pillWidth) / 2.0,
        y: H - topMargin - pillHeight,
        width: pillWidth,
        height: pillHeight
    )

    ctx.saveGState()
    let pillPath = roundedRectPath(pillRect, radius: pillHeight / 2.0)
    ctx.addPath(pillPath)
    ctx.setFillColor(RGBA(hex: 0xFFFFFF, alpha: 0.11).cgColor)
    ctx.fillPath()
    ctx.addPath(pillPath)
    ctx.setStrokeColor(RGBA(hex: 0xFFFFFF, alpha: 0.22).cgColor)
    ctx.setLineWidth(max(1.5, W * 0.0014))
    ctx.strokePath()

    // Glowing accent dot inside pill
    let dotX = pillRect.minX + pillPadX
    let dotY = pillRect.midY - dotDiameter / 2.0
    ctx.setFillColor(frame.badgeAccent.cgColor)
    ctx.fillEllipse(in: CGRect(x: dotX, y: dotY, width: dotDiameter, height: dotDiameter))

    // Badge text
    var ascent: CGFloat = 0
    var descent: CGFloat = 0
    CTLineGetTypographicBounds(badgeLine, &ascent, &descent, nil)
    let textX = dotX + dotDiameter + dotSpacing
    let textY = pillRect.midY - (ascent - descent) / 2.0
    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: textX, y: textY)
    CTLineDraw(badgeLine, ctx)
    ctx.restoreGState()

    // Headline
    let headlineGap: CGFloat = slot.isIPad ? 36 : (slot.isCompactPhone ? 24 : 34)
    let headlineTopY = pillRect.minY - headlineGap
    let headlineFont = makeDisplayFont(size: headlineFontSize, weight: .bold, rounded: true)
    let maxTextWidth = W * 0.88
    let headlineHeight = drawAttributedCenteredText(
        in: ctx,
        text: frame.headline,
        font: headlineFont,
        color: RGBA(hex: 0xFFFFFF),
        tracking: -headlineFontSize * 0.02,
        lineSpacing: headlineFontSize * 0.06,
        maxWidth: maxTextWidth,
        topYFromBottom: headlineTopY
    )

    // Subtitle
    let subtitleGap: CGFloat = slot.isIPad ? 18 : (slot.isCompactPhone ? 12 : 18)
    let subtitleTopY = headlineTopY - headlineHeight - subtitleGap
    let subtitleFont = makeDisplayFont(size: subtitleFontSize, weight: .medium)
    let subtitleHeight = drawAttributedCenteredText(
        in: ctx,
        text: frame.subtitle,
        font: subtitleFont,
        color: RGBA(hex: 0xCBD5E1, alpha: 0.94),
        tracking: 0,
        lineSpacing: subtitleFontSize * 0.12,
        maxWidth: W * 0.84,
        topYFromBottom: subtitleTopY
    )

    // 3. Realistic Rounded Device Bezel + Raw Screenshot Viewport
    let headerBottomY = subtitleTopY - subtitleHeight
    let deviceTopGap: CGFloat = slot.isIPad ? 46 : (slot.isCompactPhone ? 28 : 48)
    let deviceTopY = headerBottomY - deviceTopGap

    let rawAspect = CGFloat(rawImage.width) / CGFloat(rawImage.height)

    let bezelThickness: CGFloat = slot.isIPad ? 30.0 : (slot.isCompactPhone ? 22.0 : 26.0)
    let outerRadius: CGFloat = slot.isIPad ? 76.0 : (slot.isCompactPhone ? 88.0 : 104.0)
    let innerRadius: CGFloat = max(24.0, outerRadius - bezelThickness * 0.85)

    // Compute device frame geometry cleanly without stretching the screenshot
    let targetOuterWidth: CGFloat
    let targetOuterHeight: CGFloat
    let deviceOriginY: CGFloat

    if slot.isIPad {
        // iPad fits fully inside canvas with elegant bottom breathing room
        let bottomPad: CGFloat = 68.0
        let maxAvailHeight = deviceTopY - bottomPad
        let maxAvailWidth = W * 0.83
        let innerWFromH = (maxAvailHeight - bezelThickness * 2) * rawAspect
        let innerW = min(maxAvailWidth - bezelThickness * 2, innerWFromH)
        let innerH = innerW / rawAspect
        targetOuterWidth = innerW + bezelThickness * 2
        targetOuterHeight = innerH + bezelThickness * 2
        deviceOriginY = deviceTopY - targetOuterHeight
    } else if slot.isCompactPhone {
        // On 5.5" (16:9), let the modern tall iPhone bleed tastefully slightly below bottom edge
        // so the top & middle of the UI stay large, readable, and crisp!
        let maxW = W * 0.72
        let innerW = maxW - bezelThickness * 2
        let innerH = innerW / rawAspect
        targetOuterWidth = maxW
        targetOuterHeight = innerH + bezelThickness * 2
        deviceOriginY = deviceTopY - targetOuterHeight
    } else {
        // Modern 6.9" & 6.5" tall iPhones: fit gracefully with sleek bottom margin
        let bottomPad: CGFloat = 58.0
        let maxAvailHeight = deviceTopY - bottomPad
        let maxAvailWidth = W * 0.80
        let innerWFromH = (maxAvailHeight - bezelThickness * 2) * rawAspect
        let innerW = min(maxAvailWidth - bezelThickness * 2, innerWFromH)
        let innerH = innerW / rawAspect
        targetOuterWidth = innerW + bezelThickness * 2
        targetOuterHeight = innerH + bezelThickness * 2
        deviceOriginY = deviceTopY - targetOuterHeight
    }

    let outerRect = CGRect(
        x: (W - targetOuterWidth) / 2.0,
        y: deviceOriginY,
        width: targetOuterWidth,
        height: targetOuterHeight
    )
    let screenRect = outerRect.insetBy(dx: bezelThickness, dy: bezelThickness)

    // Multi-layer soft luxury drop shadow under device frame
    ctx.saveGState()
    let outerPath = roundedRectPath(outerRect, radius: outerRadius)
    ctx.setShadow(
        offset: CGSize(width: 0, height: -36),
        blur: 96,
        color: RGBA(hex: 0x020617, alpha: 0.72).cgColor
    )
    ctx.addPath(outerPath)
    ctx.setFillColor(RGBA(hex: 0x0B0F19).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Outer metallic titanium rim gradient
    ctx.saveGState()
    ctx.addPath(outerPath)
    ctx.clip()
    drawLinearGradient(
        in: ctx,
        colors: [
            RGBA(hex: 0x475569),
            RGBA(hex: 0x1E293B),
            RGBA(hex: 0x0F172A),
            RGBA(hex: 0x334155)
        ],
        locations: [0.0, 0.25, 0.75, 1.0],
        start: CGPoint(x: outerRect.minX, y: outerRect.maxY),
        end: CGPoint(x: outerRect.maxX, y: outerRect.minY)
    )
    ctx.restoreGState()

    // Inner obsidian glass bezel inset (6px inside metallic edge)
    let glassInset: CGFloat = slot.isIPad ? 7.0 : 6.0
    let glassRect = outerRect.insetBy(dx: glassInset, dy: glassInset)
    let glassPath = roundedRectPath(glassRect, radius: max(16.0, outerRadius - glassInset))
    ctx.saveGState()
    ctx.addPath(glassPath)
    ctx.setFillColor(RGBA(hex: 0x05070B).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Crisp rim highlight around outer titanium bezel
    ctx.saveGState()
    ctx.addPath(outerPath)
    ctx.setStrokeColor(RGBA(hex: 0xFFFFFF, alpha: 0.24).cgColor)
    ctx.setLineWidth(3.0)
    ctx.strokePath()
    ctx.restoreGState()

    // Draw Raw Simulator Screenshot clipped to inner rounded display viewport (aspect-fill, zero distortion)
    ctx.saveGState()
    let screenPath = roundedRectPath(screenRect, radius: innerRadius)
    ctx.addPath(screenPath)
    ctx.clip()

    let srcAspect = CGFloat(rawImage.width) / CGFloat(rawImage.height)
    let dstAspect = screenRect.width / screenRect.height
    var drawRect = screenRect
    if abs(srcAspect - dstAspect) > 0.001 {
        if srcAspect > dstAspect {
            let scaledW = screenRect.height * srcAspect
            drawRect = CGRect(
                x: screenRect.midX - scaledW / 2.0,
                y: screenRect.minY,
                width: scaledW,
                height: screenRect.height
            )
        } else {
            let scaledH = screenRect.width / srcAspect
            // Pin to top so status bar & header remain cleanly anchored at top of display
            drawRect = CGRect(
                x: screenRect.minX,
                y: screenRect.maxY - scaledH,
                width: screenRect.width,
                height: scaledH
            )
        }
    }
    ctx.interpolationQuality = .high
    ctx.draw(rawImage, in: drawRect)

    // Hairline subtle inner display glass border
    ctx.addPath(screenPath)
    ctx.setStrokeColor(RGBA(hex: 0xFFFFFF, alpha: 0.08).cgColor)
    ctx.setLineWidth(2.0)
    ctx.strokePath()
    ctx.restoreGState()

    return ctx.makeImage()!
}

func composeAllScreenshots(rawDir: URL, outDir: URL) throws {
    print("Compositing App Store screenshots from \(rawDir.path) -> \(outDir.path)...")
    var totalGenerated = 0
    var missing: [String] = []

    for slot in exportSlots {
        let slotDir = outDir.appendingPathComponent(slot.folderName)
        try FileManager.default.createDirectory(at: slotDir, withIntermediateDirectories: true)

        for frame in storyboardFrames {
            guard let rawURL = resolveRawScreenshotURL(rawDir: rawDir, frameKey: frame.key, isIPad: slot.isIPad),
                  let rawImage = loadCGImage(from: rawURL) else {
                missing.append("\(slot.folderName)/\(frame.key).png")
                continue
            }

            let composed = compositeScreenshot(rawImage: rawImage, frame: frame, slot: slot)
            let outURL = slotDir.appendingPathComponent("\(frame.key).png")
            try saveOpaquePNG(composed, to: outURL)
            totalGenerated += 1
        }
    }

    print("Composited \(totalGenerated) App Store screenshot PNGs (sRGB, opaque).")
    if !missing.isEmpty {
        print("WARNING: Missing raw screenshots for \(missing.count) outputs: \(missing.joined(separator: ", "))")
        exit(1)
    }
}

// MARK: - CLI Entrypoint

func printUsage() {
    print("""
    Usage:
      swift scripts/generate_assets.swift --icons [--root <project_root>]
      swift scripts/generate_assets.swift --compose-screenshots <raw_dir> <out_dir>
    """)
}

let args = Array(CommandLine.arguments.dropFirst())
if args.isEmpty {
    printUsage()
    exit(1)
}

// Default project root = parent of `scripts/` directory containing this script
let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
let defaultRoot = scriptURL.deletingLastPathComponent().deletingLastPathComponent()

do {
    switch args[0] {
    case "--icons":
        var root = defaultRoot
        if args.count >= 3 && args[1] == "--root" {
            root = URL(fileURLWithPath: args[2]).standardizedFileURL
        }
        try generateAllIcons(projectRoot: root)

    case "--compose-screenshots", "--composite":
        guard args.count >= 3 else {
            printUsage()
            exit(1)
        }
        let rawDir = URL(fileURLWithPath: args[1]).standardizedFileURL
        let outDir = URL(fileURLWithPath: args[2]).standardizedFileURL
        try composeAllScreenshots(rawDir: rawDir, outDir: outDir)

    default:
        printUsage()
        exit(1)
    }
} catch {
    fputs("ERROR: \(error.localizedDescription)\n", stderr)
    exit(1)
}
