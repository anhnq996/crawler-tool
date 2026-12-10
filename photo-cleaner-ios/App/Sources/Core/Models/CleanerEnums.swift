import Foundation

public enum CleanerCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case exactDuplicates = "exact_duplicates"
    case similarBursts = "similar_bursts"
    case blurryPhotos = "blurry_photos"
    case screenshots = "screenshots"
    case largeVideos = "large_videos"

    public var id: String { rawValue }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .exactDuplicates:
            return L10n.tr("Duplicates", locale: locale)
        case .similarBursts:
            return L10n.tr("Similar", locale: locale)
        case .blurryPhotos:
            return L10n.tr("Blurry", locale: locale)
        case .screenshots:
            return L10n.tr("Screenshots", locale: locale)
        case .largeVideos:
            return L10n.tr("Large Videos", locale: locale)
        }
    }

    public var localizedLongTitle: String {
        localizedLongTitle(locale: L10n.activeLocale)
    }

    public func localizedLongTitle(locale: Locale) -> String {
        switch self {
        case .exactDuplicates:
            return L10n.tr("Exact Duplicates", locale: locale)
        case .similarBursts:
            return L10n.tr("Similar Bursts", locale: locale)
        case .blurryPhotos:
            return L10n.tr("Blurry Shots", locale: locale)
        case .screenshots:
            return L10n.tr("Screenshots", locale: locale)
        case .largeVideos:
            return L10n.tr("Large Videos", locale: locale)
        }
    }

    public var sfSymbol: String {
        switch self {
        case .exactDuplicates:
            return "square.on.square.fill"
        case .similarBursts:
            return "photo.stack.fill"
        case .blurryPhotos:
            return "camera.aperture"
        case .screenshots:
            return "iphone"
        case .largeVideos:
            return "video.fill"
        }
    }

    public var accentHex: String {
        switch self {
        case .exactDuplicates:
            return "#4F46E5"
        case .similarBursts:
            return "#6366F1"
        case .blurryPhotos:
            return "#F59E0B"
        case .screenshots:
            return "#0EA5E9"
        case .largeVideos:
            return "#F43F5E"
        }
    }
}

public enum SensitivityPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case strict
    case balanced
    case broad

    public var id: String { rawValue }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .strict:
            return L10n.tr("Strict", locale: locale)
        case .balanced:
            return L10n.tr("Balanced", locale: locale)
        case .broad:
            return L10n.tr("Broad", locale: locale)
        }
    }

    public var localizedDescription: String {
        localizedDescription(locale: L10n.activeLocale)
    }

    public func localizedDescription(locale: Locale) -> String {
        switch self {
        case .strict:
            return L10n.tr("Matches near-identical shots with very high visual confidence.", locale: locale)
        case .balanced:
            return L10n.tr("Recommended balance for bursts, duplicate edits, and out-of-focus shots.", locale: locale)
        case .broad:
            return L10n.tr("Groups wider camera angles and flags softer focus aggressively.", locale: locale)
        }
    }

    public var exactHammingThreshold: Int {
        switch self {
        case .strict: return 1
        case .balanced: return 2
        case .broad: return 3
        }
    }

    public var similarHammingThreshold: Int {
        switch self {
        case .strict: return 4
        case .balanced: return 7
        case .broad: return 10
        }
    }

    public var featurePrintDistanceThreshold: Float {
        switch self {
        case .strict: return 0.35
        case .balanced: return 0.50
        case .broad: return 0.65
        }
    }

    public var blurVarianceThreshold: Double {
        switch self {
        case .strict: return 45.0
        case .balanced: return 65.0
        case .broad: return 85.0
        }
    }
}

public enum VideoCompressionPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case smallFile = "small_file"
    case balanced720p = "balanced_720p"
    case crisp1080p = "crisp_1080p"

    public var id: String { rawValue }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .smallFile:
            return L10n.tr("Max Space Savings (Medium)", locale: locale)
        case .balanced720p:
            return L10n.tr("Balanced HD (720p)", locale: locale)
        case .crisp1080p:
            return L10n.tr("High Quality (1080p)", locale: locale)
        }
    }

    public var estimatedRetentionRatio: Double {
        switch self {
        case .smallFile: return 0.35
        case .balanced720p: return 0.48
        case .crisp1080p: return 0.68
        }
    }
}

public enum SwipeDeckFilter: String, Codable, CaseIterable, Identifiable, Sendable {
    case all
    case duplicatesAndSimilar
    case blurry
    case screenshots

    public var id: String { rawValue }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .all:
            return L10n.tr("All Items", locale: locale)
        case .duplicatesAndSimilar:
            return L10n.tr("Duplicates & Similar", locale: locale)
        case .blurry:
            return L10n.tr("Blurry Shots", locale: locale)
        case .screenshots:
            return L10n.tr("Screenshots", locale: locale)
        }
    }
}

public enum ScreenshotAgeFilter: String, Codable, CaseIterable, Identifiable, Sendable {
    case all
    case olderThan30Days
    case olderThan90Days

    public var id: String { rawValue }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .all:
            return L10n.tr("All", locale: locale)
        case .olderThan30Days:
            return L10n.tr("> 30 Days", locale: locale)
        case .olderThan90Days:
            return L10n.tr("> 90 Days", locale: locale)
        }
    }
}

public struct PhotoAssetItem: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let title: String
    public let creationDate: Date
    public let pixelWidth: Int
    public let pixelHeight: Int
    public let fileSizeBytes: Int64
    public let dHash: UInt64
    public let sharpnessScore: Double
    public let blurVariance: Double
    public let isFavorite: Bool
    public let isScreenshot: Bool
    public let isVideo: Bool
    public let durationSeconds: Double
    public let isDemo: Bool
    public let demoStyle: String?
    public let demoSeedColorHex: String?
    public let primaryCategory: CleanerCategory

    public init(
        id: String,
        title: String,
        creationDate: Date,
        pixelWidth: Int,
        pixelHeight: Int,
        fileSizeBytes: Int64,
        dHash: UInt64,
        sharpnessScore: Double,
        blurVariance: Double,
        isFavorite: Bool,
        isScreenshot: Bool,
        isVideo: Bool,
        durationSeconds: Double = 0,
        isDemo: Bool = false,
        demoStyle: String? = nil,
        demoSeedColorHex: String? = nil,
        primaryCategory: CleanerCategory = .similarBursts
    ) {
        self.id = id
        self.title = title
        self.creationDate = creationDate
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.fileSizeBytes = fileSizeBytes
        self.dHash = dHash
        self.sharpnessScore = sharpnessScore
        self.blurVariance = blurVariance
        self.isFavorite = isFavorite
        self.isScreenshot = isScreenshot
        self.isVideo = isVideo
        self.durationSeconds = durationSeconds
        self.isDemo = isDemo
        self.demoStyle = demoStyle
        self.demoSeedColorHex = demoSeedColorHex
        self.primaryCategory = primaryCategory
    }

    public var pixelCount: Int {
        max(0, pixelWidth) * max(0, pixelHeight)
    }

    public var formattedSize: String {
        ByteFormatting.formatCompactMB(fileSizeBytes)
    }

    public var resolutionLabel: String {
        "\(pixelWidth) × \(pixelHeight)"
    }

    public var formattedDuration: String {
        ByteFormatting.formatDuration(durationSeconds)
    }

    public var monthKey: String {
        let calendar = Calendar.current
        let year = calendar.component(.year, from: creationDate)
        let month = calendar.component(.month, from: creationDate)
        return String(format: "%04d-%02d", year, month)
    }

    public func withCategory(_ category: CleanerCategory) -> PhotoAssetItem {
        PhotoAssetItem(
            id: id,
            title: title,
            creationDate: creationDate,
            pixelWidth: pixelWidth,
            pixelHeight: pixelHeight,
            fileSizeBytes: fileSizeBytes,
            dHash: dHash,
            sharpnessScore: sharpnessScore,
            blurVariance: blurVariance,
            isFavorite: isFavorite,
            isScreenshot: isScreenshot,
            isVideo: isVideo,
            durationSeconds: durationSeconds,
            isDemo: isDemo,
            demoStyle: demoStyle,
            demoSeedColorHex: demoSeedColorHex,
            primaryCategory: category
        )
    }
}

public struct PhotoCluster: Identifiable, Hashable, Sendable {
    public let id: String
    public let category: CleanerCategory
    public let items: [PhotoAssetItem]
    public let bestShotID: String?

    public init(
        id: String,
        category: CleanerCategory,
        items: [PhotoAssetItem],
        bestShotID: String?
    ) {
        self.id = id
        self.category = category
        self.items = items
        self.bestShotID = bestShotID
    }

    public var totalBytes: Int64 {
        items.reduce(0) { $0 + max(0, $1.fileSizeBytes) }
    }

    public var reclaimableBytesIfKeepBest: Int64 {
        items
            .filter { $0.id != bestShotID }
            .reduce(0) { $0 + max(0, $1.fileSizeBytes) }
    }
}

public struct StorageBreakdown: Equatable, Sendable {
    public let totalDeviceBytes: Int64
    public let usedDeviceBytes: Int64
    public let availableDeviceBytes: Int64
    public let scannedLibraryBytes: Int64
    public let reclaimableDuplicateBytes: Int64
    public let reclaimableSimilarBytes: Int64
    public let reclaimableBlurryBytes: Int64
    public let reclaimableScreenshotBytes: Int64
    public let reclaimableVideoBytes: Int64

    public init(
        totalDeviceBytes: Int64,
        usedDeviceBytes: Int64,
        availableDeviceBytes: Int64,
        scannedLibraryBytes: Int64,
        reclaimableDuplicateBytes: Int64,
        reclaimableSimilarBytes: Int64,
        reclaimableBlurryBytes: Int64,
        reclaimableScreenshotBytes: Int64,
        reclaimableVideoBytes: Int64
    ) {
        self.totalDeviceBytes = totalDeviceBytes
        self.usedDeviceBytes = usedDeviceBytes
        self.availableDeviceBytes = availableDeviceBytes
        self.scannedLibraryBytes = scannedLibraryBytes
        self.reclaimableDuplicateBytes = reclaimableDuplicateBytes
        self.reclaimableSimilarBytes = reclaimableSimilarBytes
        self.reclaimableBlurryBytes = reclaimableBlurryBytes
        self.reclaimableScreenshotBytes = reclaimableScreenshotBytes
        self.reclaimableVideoBytes = reclaimableVideoBytes
    }

    public var totalReclaimableBytes: Int64 {
        reclaimableDuplicateBytes
            + reclaimableSimilarBytes
            + reclaimableBlurryBytes
            + reclaimableScreenshotBytes
            + reclaimableVideoBytes
    }

    public var usedFraction: Double {
        guard totalDeviceBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(usedDeviceBytes) / Double(totalDeviceBytes)))
    }

    public var reclaimableFraction: Double {
        guard totalDeviceBytes > 0 else { return 0 }
        return min(usedFraction, max(0.0, Double(totalReclaimableBytes) / Double(totalDeviceBytes)))
    }

    public static let empty = StorageBreakdown(
        totalDeviceBytes: 128 * 1024 * 1024 * 1024,
        usedDeviceBytes: 84 * 1024 * 1024 * 1024,
        availableDeviceBytes: 44 * 1024 * 1024 * 1024,
        scannedLibraryBytes: 0,
        reclaimableDuplicateBytes: 0,
        reclaimableSimilarBytes: 0,
        reclaimableBlurryBytes: 0,
        reclaimableScreenshotBytes: 0,
        reclaimableVideoBytes: 0
    )
}
