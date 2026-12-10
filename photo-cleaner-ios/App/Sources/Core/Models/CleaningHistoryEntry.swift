import Foundation
import SwiftData

@Model
public final class CleaningHistoryEntry {
    public var id: UUID
    public var cleanedAt: Date
    public var categoryRaw: String
    public var itemsDeleted: Int
    public var bytesReclaimed: Int64
    public var isDemo: Bool
    public var notes: String

    public init(
        id: UUID = UUID(),
        cleanedAt: Date = Date(),
        category: CleanerCategory,
        itemsDeleted: Int,
        bytesReclaimed: Int64,
        isDemo: Bool = false,
        notes: String = ""
    ) {
        self.id = id
        self.cleanedAt = cleanedAt
        self.categoryRaw = category.rawValue
        self.itemsDeleted = max(0, itemsDeleted)
        self.bytesReclaimed = max(0, bytesReclaimed)
        self.isDemo = isDemo
        self.notes = Self.sanitizeNotes(notes)
    }

    public var category: CleanerCategory {
        get { CleanerCategory(rawValue: categoryRaw) ?? .exactDuplicates }
        set { categoryRaw = newValue.rawValue }
    }

    public static func sanitizeNotes(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return String(trimmed.prefix(160))
    }
}
