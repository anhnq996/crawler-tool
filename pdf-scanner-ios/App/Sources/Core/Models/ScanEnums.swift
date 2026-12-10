import CoreGraphics
import Foundation

public enum ScanFilterPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case original
    case magicColor
    case crispDocument
    case grayscale
    case blackAndWhite

    public var id: String { rawValue }

    public var localizedTitleKey: String {
        switch self {
        case .original: return "Original"
        case .magicColor: return "Magic Color"
        case .crispDocument: return "Crisp Document"
        case .grayscale: return "Grayscale"
        case .blackAndWhite: return "Black & White"
        }
    }

    public var shortLabelKey: String {
        switch self {
        case .original: return "Original"
        case .magicColor: return "Magic"
        case .crispDocument: return "Crisp"
        case .grayscale: return "Gray"
        case .blackAndWhite: return "B&W"
        }
    }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        L10n.tr(localizedTitleKey, locale: locale)
    }

    public var shortLabel: String {
        shortLabel(locale: L10n.activeLocale)
    }

    public func shortLabel(locale: Locale) -> String {
        L10n.tr(shortLabelKey, locale: locale)
    }

    public var sfSymbol: String {
        switch self {
        case .original: return "photo"
        case .magicColor: return "wand.and.stars"
        case .crispDocument: return "doc.text.viewfinder"
        case .grayscale: return "circle.lefthalf.filled"
        case .blackAndWhite: return "doc.plaintext"
        }
    }
}

public enum PDFPageSize: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto
    case a4
    case usLetter

    public var id: String { rawValue }

    public var localizedTitleKey: String {
        switch self {
        case .auto: return "Auto Fit"
        case .a4: return "A4"
        case .usLetter: return "US Letter"
        }
    }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        L10n.tr(localizedTitleKey, locale: locale)
    }

    /// Standard 72-pt/inch page size for fixed paper formats; nil for `.auto`.
    public var fixedPointSize: CGSize? {
        switch self {
        case .auto: return nil
        case .a4: return CGSize(width: 595.2, height: 841.8)
        case .usLetter: return CGSize(width: 612.0, height: 792.0)
        }
    }
}

public enum PDFExportDPI: Int, Codable, CaseIterable, Identifiable, Sendable {
    case balanced150 = 150
    case archival300 = 300

    public var id: Int { rawValue }

    public var localizedTitleKey: String {
        switch self {
        case .balanced150: return "150 DPI · Balanced"
        case .archival300: return "300 DPI · Archival"
        }
    }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        L10n.tr(localizedTitleKey, locale: locale)
    }

    public var maxPixelDimension: CGFloat {
        switch self {
        case .balanced150: return 1754
        case .archival300: return 3508
        }
    }
}

public enum ExportFormat: String, CaseIterable, Identifiable, Sendable {
    case standardPDF
    case searchablePDF
    case passwordPDF
    case plainText
    case markdown
    case jpegImages

    public var id: String { rawValue }

    public var requiresPro: Bool {
        switch self {
        case .searchablePDF, .passwordPDF:
            return true
        case .standardPDF, .plainText, .markdown, .jpegImages:
            return false
        }
    }

    public var localizedTitleKey: String {
        switch self {
        case .standardPDF: return "Standard PDF"
        case .searchablePDF: return "Searchable OCR PDF"
        case .passwordPDF: return "Password-Protected PDF"
        case .plainText: return "Plain Text (.txt)"
        case .markdown: return "Markdown (.md)"
        case .jpegImages: return "JPEG Images"
        }
    }

    public var localizedSubtitleKey: String {
        switch self {
        case .standardPDF: return "Crisp multi-page PDF · Zero watermarks · Always free"
        case .searchablePDF: return "Embeds invisible selectable & Spotlight-searchable OCR text layer"
        case .passwordPDF: return "AES/RC4 PDF encryption requiring password to open"
        case .plainText: return "Extracted OCR text from all indexed pages"
        case .markdown: return "Structured document summary with page headings and OCR text"
        case .jpegImages: return "High-resolution filtered JPEG image per page"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .standardPDF: return "doc.richtext"
        case .searchablePDF: return "doc.text.magnifyingglass"
        case .passwordPDF: return "lock.doc"
        case .plainText: return "doc.plaintext"
        case .markdown: return "text.badge.checkmark"
        case .jpegImages: return "photo.stack"
        }
    }
}

public enum DocumentSortOrder: String, Codable, CaseIterable, Identifiable, Sendable {
    case newestFirst
    case oldestFirst
    case titleAZ
    case pageCountDesc

    public var id: String { rawValue }

    public var localizedTitleKey: String {
        switch self {
        case .newestFirst: return "Newest First"
        case .oldestFirst: return "Oldest First"
        case .titleAZ: return "Title A–Z"
        case .pageCountDesc: return "Most Pages"
        }
    }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        L10n.tr(localizedTitleKey, locale: locale)
    }
}

public struct NormalizedRect: Codable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = max(0, min(1, x))
        self.y = max(0, min(1, y))
        self.width = max(0.05, min(1, width))
        self.height = max(0.03, min(1, height))
    }

    public var cgRect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

public enum SignaturePlacement: String, Codable, CaseIterable, Identifiable, Sendable {
    case bottomRight
    case bottomCenter
    case bottomLeft

    public var id: String { rawValue }

    public var localizedTitleKey: String {
        switch self {
        case .bottomRight: return "Bottom Right"
        case .bottomCenter: return "Bottom Center"
        case .bottomLeft: return "Bottom Left"
        }
    }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        L10n.tr(localizedTitleKey, locale: locale)
    }

    /// Top-left normalized coordinates [0, 1] inside the page bounds.
    public var normalizedRect: NormalizedRect {
        switch self {
        case .bottomRight:
            return NormalizedRect(x: 0.56, y: 0.80, width: 0.34, height: 0.11)
        case .bottomCenter:
            return NormalizedRect(x: 0.33, y: 0.80, width: 0.34, height: 0.11)
        case .bottomLeft:
            return NormalizedRect(x: 0.10, y: 0.80, width: 0.34, height: 0.11)
        }
    }
}

public struct OCRTextBlock: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let text: String
    /// Vision normalized bounding box (origin bottom-left, range 0...1).
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double
    public let confidence: Float

    public init(
        id: UUID = UUID(),
        text: String,
        x: Double,
        y: Double,
        width: Double,
        height: Double,
        confidence: Float = 1.0
    ) {
        self.id = id
        self.text = text
        self.x = max(0, min(1, x))
        self.y = max(0, min(1, y))
        self.width = max(0.001, min(1, width))
        self.height = max(0.001, min(1, height))
        self.confidence = confidence
    }

    public init(id: UUID = UUID(), text: String, visionBoundingBox: CGRect, confidence: Float = 1.0) {
        self.init(
            id: id,
            text: text,
            x: Double(visionBoundingBox.origin.x),
            y: Double(visionBoundingBox.origin.y),
            width: Double(visionBoundingBox.size.width),
            height: Double(visionBoundingBox.size.height),
            confidence: confidence
        )
    }

    public var boundingBox: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

public struct OCRSearchResult: Identifiable, Hashable, Sendable {
    public let id: String
    public let documentID: UUID
    public let pageID: UUID?
    public let pageIndex: Int
    public let documentTitle: String
    public let folderName: String
    public let snippet: String
    public let matchedTerm: String
    public let score: Int
    public let matchCount: Int
    public let updatedAt: Date

    public init(
        id: String,
        documentID: UUID,
        pageID: UUID?,
        pageIndex: Int,
        documentTitle: String,
        folderName: String,
        snippet: String,
        matchedTerm: String,
        score: Int,
        matchCount: Int,
        updatedAt: Date
    ) {
        self.id = id
        self.documentID = documentID
        self.pageID = pageID
        self.pageIndex = pageIndex
        self.documentTitle = documentTitle
        self.folderName = folderName
        self.snippet = snippet
        self.matchedTerm = matchedTerm
        self.score = score
        self.matchCount = matchCount
        self.updatedAt = updatedAt
    }
}

public enum FolderAppearancePresets {
    public static let colorHexes: [String] = [
        "#1D4ED8", // Archival Cobalt
        "#059669", // Emerald
        "#D97706", // Amber Seal
        "#7C3AED", // Royal Violet
        "#DC2626", // Crimson
        "#0F766E"  // Deep Teal
    ]

    public static let iconNames: [String] = [
        "folder.fill",
        "briefcase.fill",
        "person.text.rectangle.fill",
        "receipt.fill",
        "building.columns.fill",
        "heart.text.square.fill",
        "graduationcap.fill",
        "shield.checkered"
    ]
}
