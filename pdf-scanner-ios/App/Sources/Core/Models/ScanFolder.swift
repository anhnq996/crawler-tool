import Foundation
import SwiftData

@Model
public final class ScanFolder {
    public var id: UUID = UUID()
    public var name: String = ""
    public var iconName: String = "folder.fill"
    public var colorHex: String = "#1D4ED8"
    public var sortOrder: Int = 0
    public var createdAt: Date = Date()

    @Relationship(deleteRule: .nullify, inverse: \ScannedDocument.folder)
    public var documents: [ScannedDocument] = []

    public init(
        id: UUID = UUID(),
        name: String,
        iconName: String = "folder.fill",
        colorHex: String = "#1D4ED8",
        sortOrder: Int = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = Self.sanitizeName(name)
        self.iconName = iconName.isEmpty ? "folder.fill" : iconName
        self.colorHex = colorHex.isEmpty ? "#1D4ED8" : colorHex
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }

    public static func sanitizeName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? L10n.tr("Untitled Folder") : trimmed
    }
}
