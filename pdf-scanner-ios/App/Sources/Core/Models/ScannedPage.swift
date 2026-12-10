import Foundation
import SwiftData

@Model
public final class ScannedPage {
    public var id: UUID = UUID()
    public var pageIndex: Int = 0
    public var imageFileName: String = ""
    public var thumbnailFileName: String = ""
    public var filterRaw: String = ScanFilterPreset.magicColor.rawValue
    public var rotationDegrees: Int = 0
    public var ocrText: String = ""
    public var ocrBlocksJSON: String = "[]"
    public var ocrUpdatedAt: Date?
    public var signatureImageFileName: String?
    public var signatureRectJSON: String?
    public var createdAt: Date = Date()

    public var document: ScannedDocument?

    public init(
        id: UUID = UUID(),
        pageIndex: Int,
        imageFileName: String,
        thumbnailFileName: String = "",
        filterPreset: ScanFilterPreset = .magicColor,
        rotationDegrees: Int = 0,
        ocrText: String = "",
        ocrBlocks: [OCRTextBlock] = [],
        ocrUpdatedAt: Date? = nil,
        signatureImageFileName: String? = nil,
        signatureRect: NormalizedRect? = nil,
        createdAt: Date = Date(),
        document: ScannedDocument? = nil
    ) {
        self.id = id
        self.pageIndex = pageIndex
        self.imageFileName = imageFileName
        self.thumbnailFileName = thumbnailFileName.isEmpty ? imageFileName : thumbnailFileName
        self.filterRaw = filterPreset.rawValue
        self.rotationDegrees = Self.normalizedRotation(rotationDegrees)
        self.ocrText = ocrText
        self.ocrBlocksJSON = Self.encodeBlocks(ocrBlocks)
        self.ocrUpdatedAt = ocrUpdatedAt
        self.signatureImageFileName = signatureImageFileName
        self.signatureRectJSON = signatureRect.flatMap(Self.encodeRect)
        self.createdAt = createdAt
        self.document = document
    }

    public var filterPreset: ScanFilterPreset {
        get { ScanFilterPreset(rawValue: filterRaw) ?? .magicColor }
        set { filterRaw = newValue.rawValue }
    }

    public var ocrBlocks: [OCRTextBlock] {
        get { Self.decodeBlocks(ocrBlocksJSON) }
        set { ocrBlocksJSON = Self.encodeBlocks(newValue) }
    }

    public var signatureRect: NormalizedRect? {
        get { signatureRectJSON.flatMap(Self.decodeRect) }
        set { signatureRectJSON = newValue.flatMap(Self.encodeRect) }
    }

    public var hasOCRText: Bool {
        !ocrText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var hasSignature: Bool {
        guard let name = signatureImageFileName else { return false }
        return !name.isEmpty
    }

    public func rotateClockwise90() {
        rotationDegrees = Self.normalizedRotation(rotationDegrees + 90)
    }

    public static func normalizedRotation(_ degrees: Int) -> Int {
        let mod = degrees % 360
        return mod < 0 ? mod + 360 : mod
    }

    private static func encodeBlocks(_ blocks: [OCRTextBlock]) -> String {
        guard let data = try? JSONEncoder().encode(blocks),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }

    private static func decodeBlocks(_ json: String) -> [OCRTextBlock] {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([OCRTextBlock].self, from: data) else {
            return []
        }
        return decoded
    }

    private static func encodeRect(_ rect: NormalizedRect) -> String? {
        guard let data = try? JSONEncoder().encode(rect),
              let string = String(data: data, encoding: .utf8) else {
            return nil
        }
        return string
    }

    private static func decodeRect(_ json: String) -> NormalizedRect? {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(NormalizedRect.self, from: data) else {
            return nil
        }
        return decoded
    }
}
