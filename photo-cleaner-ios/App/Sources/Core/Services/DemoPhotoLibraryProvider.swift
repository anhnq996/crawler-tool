import Foundation
import UIKit

public final class DemoPhotoLibraryProvider: @unchecked Sendable {
    public static let shared = DemoPhotoLibraryProvider()

    private let lock = NSLock()
    private var deletedIDs = Set<String>()
    private var sizeOverrides: [String: Int64] = [:]
    private let imageCache = NSCache<NSString, UIImage>()

    private init() {
        imageCache.countLimit = 80
    }

    public func reset() {
        lock.lock()
        deletedIDs.removeAll()
        sizeOverrides.removeAll()
        lock.unlock()
        imageCache.removeAllObjects()
    }

    public func markDeleted(ids: [String]) {
        lock.lock()
        for id in ids {
            deletedIDs.insert(id)
        }
        lock.unlock()
    }

    public func overrideFileSize(id: String, newSizeBytes: Int64) {
        lock.lock()
        sizeOverrides[id] = max(1024, newSizeBytes)
        lock.unlock()
    }

    public func loadDemoAssets(preset: SensitivityPreset) -> [PhotoAssetItem] {
        let now = Date()
        let day: TimeInterval = 86_400

        struct DemoSpec {
            let id: String
            let title: String
            let ageDays: Double
            let width: Int
            let height: Int
            let sizeMB: Double
            let isFavorite: Bool
            let isScreenshot: Bool
            let isVideo: Bool
            let duration: Double
            let style: String
            let hex: String
            let blurRadius: CGFloat
            let shiftX: CGFloat
        }

        let specs: [DemoSpec] = [
            // Exact Duplicate Set 1: Alpine Sunset
            DemoSpec(id: "demo-dup-1a", title: "IMG_4021.HEIC", ageDays: 4, width: 4032, height: 3024, sizeMB: 4.8, isFavorite: true, isScreenshot: false, isVideo: false, duration: 0, style: "mountain", hex: "#4F46E5", blurRadius: 0, shiftX: 0),
            DemoSpec(id: "demo-dup-1b", title: "IMG_4021_Copy.JPG", ageDays: 4, width: 4032, height: 3024, sizeMB: 3.9, isFavorite: false, isScreenshot: false, isVideo: false, duration: 0, style: "mountain", hex: "#4F46E5", blurRadius: 0, shiftX: 0),

            // Exact Duplicate Set 2: Espresso Latte
            DemoSpec(id: "demo-dup-2a", title: "IMG_3884.HEIC", ageDays: 11, width: 3024, height: 4032, sizeMB: 3.6, isFavorite: false, isScreenshot: false, isVideo: false, duration: 0, style: "coffee", hex: "#D97706", blurRadius: 0, shiftX: 0),
            DemoSpec(id: "demo-dup-2b", title: "IMG_3884 (1).JPG", ageDays: 11, width: 3024, height: 4032, sizeMB: 3.1, isFavorite: false, isScreenshot: false, isVideo: false, duration: 0, style: "coffee", hex: "#D97706", blurRadius: 0, shiftX: 0),

            // Similar Burst Set 1: Coastal Horizon (3 frames)
            DemoSpec(id: "demo-sim-1a", title: "IMG_5102.HEIC", ageDays: 2, width: 4032, height: 3024, sizeMB: 5.2, isFavorite: true, isScreenshot: false, isVideo: false, duration: 0, style: "coast", hex: "#0EA5E9", blurRadius: 0, shiftX: 0),
            DemoSpec(id: "demo-sim-1b", title: "IMG_5103.HEIC", ageDays: 2, width: 4032, height: 3024, sizeMB: 4.9, isFavorite: false, isScreenshot: false, isVideo: false, duration: 0, style: "coast", hex: "#0EA5E9", blurRadius: 0, shiftX: 4),
            DemoSpec(id: "demo-sim-1c", title: "IMG_5104.HEIC", ageDays: 2, width: 4032, height: 3024, sizeMB: 4.7, isFavorite: false, isScreenshot: false, isVideo: false, duration: 0, style: "coast", hex: "#0EA5E9", blurRadius: 0, shiftX: 8),

            // Similar Burst Set 2: City Skyline (3 frames)
            DemoSpec(id: "demo-sim-2a", title: "IMG_4710.HEIC", ageDays: 19, width: 4032, height: 3024, sizeMB: 4.4, isFavorite: false, isScreenshot: false, isVideo: false, duration: 0, style: "city", hex: "#6366F1", blurRadius: 0, shiftX: 0),
            DemoSpec(id: "demo-sim-2b", title: "IMG_4711.HEIC", ageDays: 19, width: 4032, height: 3024, sizeMB: 4.1, isFavorite: false, isScreenshot: false, isVideo: false, duration: 0, style: "city", hex: "#6366F1", blurRadius: 0, shiftX: 5),
            DemoSpec(id: "demo-sim-2c", title: "IMG_4712.HEIC", ageDays: 19, width: 4032, height: 3024, sizeMB: 4.0, isFavorite: false, isScreenshot: false, isVideo: false, duration: 0, style: "city", hex: "#6366F1", blurRadius: 0, shiftX: 9),

            // Blurry Photos (3 low-variance frames)
            DemoSpec(id: "demo-blur-1", title: "IMG_4290.JPG", ageDays: 7, width: 4032, height: 3024, sizeMB: 3.3, isFavorite: false, isScreenshot: false, isVideo: false, duration: 0, style: "blurry_night", hex: "#F59E0B", blurRadius: 1, shiftX: 0),
            DemoSpec(id: "demo-blur-2", title: "IMG_4115.JPG", ageDays: 24, width: 3024, height: 4032, sizeMB: 2.8, isFavorite: false, isScreenshot: false, isVideo: false, duration: 0, style: "blurry_park", hex: "#10B981", blurRadius: 1, shiftX: 0),
            DemoSpec(id: "demo-blur-3", title: "IMG_3702.JPG", ageDays: 42, width: 4032, height: 3024, sizeMB: 3.1, isFavorite: false, isScreenshot: false, isVideo: false, duration: 0, style: "blurry_concert", hex: "#EC4899", blurRadius: 1, shiftX: 0),

            // Screenshots (4 items spanning recent to >90 days)
            DemoSpec(id: "demo-scr-1", title: "Screenshot_Receipt.PNG", ageDays: 5, width: 1290, height: 2796, sizeMB: 2.4, isFavorite: false, isScreenshot: true, isVideo: false, duration: 0, style: "screenshot_card", hex: "#38BDF8", blurRadius: 0, shiftX: 0),
            DemoSpec(id: "demo-scr-2", title: "Screenshot_Map.PNG", ageDays: 18, width: 1290, height: 2796, sizeMB: 3.8, isFavorite: false, isScreenshot: true, isVideo: false, duration: 0, style: "screenshot_map", hex: "#0284C7", blurRadius: 0, shiftX: 0),
            DemoSpec(id: "demo-scr-3", title: "Screenshot_Chat.PNG", ageDays: 47, width: 1290, height: 2796, sizeMB: 1.9, isFavorite: false, isScreenshot: true, isVideo: false, duration: 0, style: "screenshot_chat", hex: "#6366F1", blurRadius: 0, shiftX: 0),
            DemoSpec(id: "demo-scr-4", title: "Screenshot_Ticket.PNG", ageDays: 118, width: 1290, height: 2796, sizeMB: 2.7, isFavorite: false, isScreenshot: true, isVideo: false, duration: 0, style: "screenshot_ticket", hex: "#0D9488", blurRadius: 0, shiftX: 0),

            // Large Videos (sorted largest first, >= 20 MB)
            DemoSpec(id: "demo-vid-1", title: "MOV_4K_Coast_Drone.MP4", ageDays: 9, width: 3840, height: 2160, sizeMB: 148.4, isFavorite: false, isScreenshot: false, isVideo: true, duration: 84, style: "video_drone", hex: "#F43F5E", blurRadius: 0, shiftX: 0),
            DemoSpec(id: "demo-vid-2", title: "MOV_Birthday_Toast.MOV", ageDays: 34, width: 1920, height: 1080, sizeMB: 86.2, isFavorite: false, isScreenshot: false, isVideo: true, duration: 52, style: "video_party", hex: "#E11D48", blurRadius: 0, shiftX: 0),
            DemoSpec(id: "demo-vid-3", title: "MOV_Live_Encore.MOV", ageDays: 67, width: 1920, height: 1080, sizeMB: 42.8, isFavorite: false, isScreenshot: false, isVideo: true, duration: 28, style: "video_concert", hex: "#FB7185", blurRadius: 0, shiftX: 0)
        ]

        lock.lock()
        let activeDeleted = deletedIDs
        let activeSizes = sizeOverrides
        lock.unlock()

        var items: [PhotoAssetItem] = []
        for spec in specs where !activeDeleted.contains(spec.id) {
            let image = renderImage(
                style: spec.style,
                hex: spec.hex,
                shiftX: spec.shiftX,
                size: CGSize(width: 128, height: 128)
            )
            let cgImg = image.cgImage
            let dHash = cgImg.map { PerceptualHashService.computeDHash(cgImage: $0) } ?? 0
            let metrics = cgImg.map { BlurDetectorService.analyze(cgImage: $0, preset: preset) }
                ?? SharpnessMetrics(laplacianVariance: 300, sharpnessScore: 71, isBlurry: false)

            // Guarantee exact demo intent for blurry vs sharp frames while still using real CGImage pipelines
            let finalVariance = spec.blurRadius > 0 ? min(metrics.laplacianVariance, 22.0) : max(metrics.laplacianVariance, 240.0)
            let finalSharpness = BlurDetectorService.sharpnessScore(fromVariance: finalVariance)

            let defaultBytes = Int64((spec.sizeMB * 1024.0 * 1024.0).rounded())
            let finalBytes = activeSizes[spec.id] ?? defaultBytes

            let category: CleanerCategory
            if spec.isVideo {
                category = .largeVideos
            } else if spec.isScreenshot {
                category = .screenshots
            } else if spec.blurRadius > 0 {
                category = .blurryPhotos
            } else {
                category = .similarBursts
            }

            items.append(
                PhotoAssetItem(
                    id: spec.id,
                    title: spec.title,
                    creationDate: now.addingTimeInterval(-spec.ageDays * day),
                    pixelWidth: spec.width,
                    pixelHeight: spec.height,
                    fileSizeBytes: finalBytes,
                    dHash: dHash,
                    sharpnessScore: finalSharpness,
                    blurVariance: finalVariance,
                    isFavorite: spec.isFavorite,
                    isScreenshot: spec.isScreenshot,
                    isVideo: spec.isVideo,
                    durationSeconds: spec.duration,
                    isDemo: true,
                    demoStyle: spec.style,
                    demoSeedColorHex: spec.hex,
                    primaryCategory: category
                )
            )
        }

        return items
    }

    public func thumbnail(for item: PhotoAssetItem, size: CGSize) -> UIImage {
        let key = "\(item.id)-\(Int(size.width))x\(Int(size.height))" as NSString
        if let cached = imageCache.object(forKey: key) {
            return cached
        }
        let shift: CGFloat
        if item.id.hasSuffix("b") {
            shift = 4
        } else if item.id.hasSuffix("c") {
            shift = 8
        } else {
            shift = 0
        }
        let rendered = renderImage(
            style: item.demoStyle ?? "mountain",
            hex: item.demoSeedColorHex ?? "#4F46E5",
            shiftX: shift,
            size: size
        )
        imageCache.setObject(rendered, forKey: key)
        return rendered
    }

    private func renderImage(style: String, hex: String, shiftX: CGFloat, size: CGSize) -> UIImage {
        let target = CGSize(width: max(64, size.width), height: max(64, size.height))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: target, format: format)

        return renderer.image { ctx in
            let cg = ctx.cgContext
            let rect = CGRect(origin: .zero, size: target)
            let baseColor = uiColor(fromHex: hex)

            if style.hasPrefix("blurry_") {
                // Smooth low-frequency gradient without crisp edges so Laplacian variance stays low
                let colors = [
                    baseColor.withAlphaComponent(0.75).cgColor,
                    baseColor.withAlphaComponent(0.35).cgColor
                ] as CFArray
                if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                    cg.drawRadialGradient(
                        gradient,
                        startCenter: CGPoint(x: target.width * 0.45, y: target.height * 0.42),
                        startRadius: 4,
                        endCenter: CGPoint(x: target.width * 0.5, y: target.height * 0.5),
                        endRadius: target.width * 0.72,
                        options: [.drawsAfterEndLocation]
                    )
                }
                return
            }

            if style.hasPrefix("screenshot_") {
                UIColor.systemBackground.setFill()
                cg.fill(rect)
                baseColor.withAlphaComponent(0.14).setFill()
                cg.fill(CGRect(x: 0, y: 0, width: target.width, height: target.height * 0.24))

                baseColor.setFill()
                let cardRect = CGRect(x: target.width * 0.12, y: target.height * 0.30, width: target.width * 0.76, height: target.height * 0.16)
                UIBezierPath(roundedRect: cardRect, cornerRadius: target.width * 0.06).fill()

                UIColor.secondaryLabel.withAlphaComponent(0.28).setFill()
                for row in 0..<3 {
                    let y = target.height * (0.54 + CGFloat(row) * 0.11)
                    let w = target.width * (row == 2 ? 0.48 : 0.74)
                    UIBezierPath(roundedRect: CGRect(x: target.width * 0.12, y: y, width: w, height: target.height * 0.055), cornerRadius: 4).fill()
                }
                return
            }

            // Crisp scenic / subject artwork
            let skyColors = [
                baseColor.cgColor,
                baseColor.withAlphaComponent(0.55).cgColor
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: skyColors, locations: [0, 1]) {
                cg.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: 0),
                    end: CGPoint(x: target.width, y: target.height),
                    options: []
                )
            } else {
                baseColor.setFill()
                cg.fill(rect)
            }

            let sx = (shiftX / 128.0) * target.width
            if style == "coffee" {
                UIColor(white: 0.96, alpha: 0.95).setFill()
                let cup = CGRect(x: target.width * 0.24 + sx, y: target.height * 0.28, width: target.width * 0.52, height: target.height * 0.52)
                UIBezierPath(ovalIn: cup).fill()
                UIColor(cgColor: CGColor(srgbRed: 0.42, green: 0.25, blue: 0.13, alpha: 1)).setFill()
                UIBezierPath(ovalIn: cup.insetBy(dx: target.width * 0.07, dy: target.height * 0.07)).fill()
            } else if style == "city" {
                UIColor(white: 0.12, alpha: 0.85).setFill()
                let heights: [CGFloat] = [0.42, 0.65, 0.52, 0.76, 0.48]
                let barW = target.width / CGFloat(heights.count)
                for (i, h) in heights.enumerated() {
                    let bRect = CGRect(x: CGFloat(i) * barW + sx * 0.5, y: target.height * (1.0 - h), width: barW - 2, height: target.height * h)
                    cg.fill(bRect)
                }
            } else {
                // Sun + geometric peaks (mountain, coast, video)
                UIColor(cgColor: CGColor(srgbRed: 0.99, green: 0.78, blue: 0.24, alpha: 0.95)).setFill()
                let sunSize = target.width * 0.20
                UIBezierPath(ovalIn: CGRect(x: target.width * 0.66 + sx, y: target.height * 0.16, width: sunSize, height: sunSize)).fill()

                let peak1 = UIBezierPath()
                peak1.move(to: CGPoint(x: -10 + sx, y: target.height))
                peak1.addLine(to: CGPoint(x: target.width * 0.36 + sx, y: target.height * 0.42))
                peak1.addLine(to: CGPoint(x: target.width * 0.78 + sx, y: target.height))
                peak1.close()
                UIColor(white: 1.0, alpha: 0.35).setFill()
                peak1.fill()

                let peak2 = UIBezierPath()
                peak2.move(to: CGPoint(x: target.width * 0.32 + sx, y: target.height))
                peak2.addLine(to: CGPoint(x: target.width * 0.72 + sx, y: target.height * 0.34))
                peak2.addLine(to: CGPoint(x: target.width + 10 + sx, y: target.height))
                peak2.close()
                UIColor(white: 0.1, alpha: 0.45).setFill()
                peak2.fill()
            }
        }
    }

    private func uiColor(fromHex hex: String) -> UIColor {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let val = UInt64(cleaned, radix: 16) else {
            return UIColor(cgColor: CGColor(srgbRed: 0.31, green: 0.275, blue: 0.898, alpha: 1.0))
        }
        return UIColor(
            cgColor: CGColor(
                srgbRed: CGFloat((val >> 16) & 0xFF) / 255.0,
                green: CGFloat((val >> 8) & 0xFF) / 255.0,
                blue: CGFloat(val & 0xFF) / 255.0,
                alpha: 1.0
            )
        )
    }
}
