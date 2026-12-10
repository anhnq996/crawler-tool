import Foundation
import SwiftData

@Model
public final class ScannedDocument {
    public var id: UUID = UUID()
    public var title: String = ""
    public var notes: String = ""
    public var tagsJSON: String = "[]"
    public var defaultFilterRaw: String = ScanFilterPreset.magicColor.rawValue
    public var isDemo: Bool = false
    public var isFavorite: Bool = false
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    public var folder: ScanFolder?

    @Relationship(deleteRule: .cascade, inverse: \ScannedPage.document)
    public var pages: [ScannedPage] = []

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        tags: [String] = [],
        defaultFilter: ScanFilterPreset = .magicColor,
        isDemo: Bool = false,
        isFavorite: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        folder: ScanFolder? = nil
    ) {
        self.id = id
        self.title = Self.sanitizeTitle(title)
        self.notes = notes
        self.tagsJSON = Self.encodeTags(tags)
        self.defaultFilterRaw = defaultFilter.rawValue
        self.isDemo = isDemo
        self.isFavorite = isFavorite
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.folder = folder
    }

    public var tags: [String] {
        get { Self.decodeTags(tagsJSON) }
        set { tagsJSON = Self.encodeTags(newValue) }
    }

    public var defaultFilter: ScanFilterPreset {
        get { ScanFilterPreset(rawValue: defaultFilterRaw) ?? .magicColor }
        set { defaultFilterRaw = newValue.rawValue }
    }

    public var sortedPages: [ScannedPage] {
        pages.sorted {
            if $0.pageIndex != $1.pageIndex {
                return $0.pageIndex < $1.pageIndex
            }
            return $0.createdAt < $1.createdAt
        }
    }

    public var totalOCRCharacterCount: Int {
        pages.reduce(0) { $0 + $1.ocrText.trimmingCharacters(in: .whitespacesAndNewlines).count }
    }

    public var ocrIndexedPageCount: Int {
        pages.filter(\.hasOCRText).count
    }

    public var hasOCRText: Bool {
        pages.contains(where: \.hasOCRText)
    }

    public var coverThumbnailFileName: String? {
        sortedPages.first?.thumbnailFileName ?? sortedPages.first?.imageFileName
    }

    public func reindexPages() {
        let ordered = sortedPages
        for (idx, page) in ordered.enumerated() {
            page.pageIndex = idx
        }
        updatedAt = Date()
    }

    public func toWidgetSummary() -> WidgetDocumentSummary {
        WidgetDocumentSummary(
            id: id,
            title: title,
            pageCount: pages.count,
            folderName: folder?.name ?? "",
            hasOCR: hasOCRText,
            updatedAt: updatedAt
        )
    }

    public static func sanitizeTitle(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? L10n.tr("Untitled Scan") : trimmed
    }

    public static func cleanTags(_ rawTags: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for tag in rawTags {
            let clean = tag.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            let key = clean.lowercased()
            if seen.insert(key).inserted {
                result.append(clean)
            }
        }
        return result
    }

    private static func encodeTags(_ tags: [String]) -> String {
        let cleaned = cleanTags(tags)
        guard let data = try? JSONEncoder().encode(cleaned),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }

    private static func decodeTags(_ json: String) -> [String] {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return decoded
    }
}
