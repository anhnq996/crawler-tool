import Foundation
import SwiftData

public struct PackingExtraItem: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var isPacked: Bool

    public init(id: UUID = UUID(), title: String, isPacked: Bool = false) {
        self.id = id
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.isPacked = isPacked
    }
}

@Model
public final class PackingList {
    public var id: UUID = UUID()
    public var tripName: String = ""
    public var destination: String = ""
    public var startDate: Date = Date()
    public var endDate: Date = Date()
    public var outfitIDsRaw: String = "[]"
    public var extraChecklistItemsRaw: String = "[]"
    public var packedItemIDsRaw: String = "[]"
    public var notes: String = ""
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    public init(
        id: UUID = UUID(),
        tripName: String,
        destination: String = "",
        startDate: Date = Date(),
        endDate: Date = Date().addingTimeInterval(3 * 86_400),
        outfitIDs: [UUID] = [],
        extraChecklistItems: [PackingExtraItem] = [],
        packedItemIDs: Set<UUID> = [],
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.tripName = tripName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.destination = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        self.startDate = startDate
        self.endDate = max(startDate, endDate)
        var seenOutfits = Set<UUID>()
        let uniqueOutfits = outfitIDs.filter { seenOutfits.insert($0).inserted }
        self.outfitIDsRaw = OutfitCombination.encodeUUIDs(uniqueOutfits)
        self.extraChecklistItemsRaw = Self.encodeExtraItems(extraChecklistItems.filter { !$0.title.isEmpty })
        self.packedItemIDsRaw = OutfitCombination.encodeUUIDs(Array(packedItemIDs))
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var outfitIDs: [UUID] {
        get { OutfitCombination.decodeUUIDs(outfitIDsRaw) }
        set {
            var seen = Set<UUID>()
            let unique = newValue.filter { seen.insert($0).inserted }
            outfitIDsRaw = OutfitCombination.encodeUUIDs(unique)
            updatedAt = Date()
        }
    }

    public var extraChecklistItems: [PackingExtraItem] {
        get { Self.decodeExtraItems(extraChecklistItemsRaw) }
        set {
            let clean = newValue.filter { !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            extraChecklistItemsRaw = Self.encodeExtraItems(clean)
            updatedAt = Date()
        }
    }

    public var packedItemIDs: Set<UUID> {
        get { Set(OutfitCombination.decodeUUIDs(packedItemIDsRaw)) }
        set {
            packedItemIDsRaw = OutfitCombination.encodeUUIDs(Array(newValue))
            updatedAt = Date()
        }
    }

    public var tripDaysCount: Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: startDate)
        let end = cal.startOfDay(for: max(startDate, endDate))
        let days = (cal.dateComponents([.day], from: start, to: end).day ?? 0) + 1
        return max(1, days)
    }

    public func togglePacked(itemID: UUID) {
        var set = packedItemIDs
        if set.contains(itemID) {
            set.remove(itemID)
        } else {
            set.insert(itemID)
        }
        packedItemIDs = set
    }

    public func toggleExtraItem(id: UUID) {
        var items = extraChecklistItems
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].isPacked.toggle()
        extraChecklistItems = items
    }

    public func addExtraItem(title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var items = extraChecklistItems
        items.append(PackingExtraItem(title: trimmed, isPacked: false))
        extraChecklistItems = items
    }

    public func removeExtraItem(id: UUID) {
        var items = extraChecklistItems
        items.removeAll { $0.id == id }
        extraChecklistItems = items
    }

    public static func encodeExtraItems(_ items: [PackingExtraItem]) -> String {
        guard let data = try? JSONEncoder().encode(items),
              let raw = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return raw
    }

    public static func decodeExtraItems(_ raw: String) -> [PackingExtraItem] {
        guard let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([PackingExtraItem].self, from: data) else {
            return []
        }
        return decoded
    }
}
