import Foundation
import SwiftData

@Model
public final class OutfitCombination {
    public var id: UUID = UUID()
    public var name: String = ""
    public var occasionRaw: String = Occasion.casual.rawValue
    public var seasonRaw: String = Season.allSeason.rawValue
    public var itemIDsRaw: String = "[]"
    public var placementsRaw: String = "[]"
    public var isFavorite: Bool = false
    public var notes: String = ""
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    public init(
        id: UUID = UUID(),
        name: String,
        occasion: Occasion = .casual,
        season: Season = .allSeason,
        itemIDs: [UUID] = [],
        placements: [CanvasLayerPlacement] = [],
        isFavorite: Bool = false,
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.occasionRaw = occasion.rawValue
        self.seasonRaw = season.rawValue
        let uniqueIDs = Self.deduplicatedUUIDs(itemIDs)
        self.itemIDsRaw = Self.encodeUUIDs(uniqueIDs)
        let sanitizedPlacements = Self.reconciledPlacements(placements, itemIDs: uniqueIDs)
        self.placementsRaw = Self.encodePlacements(sanitizedPlacements)
        self.isFavorite = isFavorite
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    // MARK: - Typed Accessors

    public var occasion: Occasion {
        get { Occasion(rawValue: occasionRaw) ?? .casual }
        set {
            occasionRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var season: Season {
        get { Season(rawValue: seasonRaw) ?? .allSeason }
        set {
            seasonRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var itemIDs: [UUID] {
        get { Self.decodeUUIDs(itemIDsRaw) }
        set {
            let unique = Self.deduplicatedUUIDs(newValue)
            itemIDsRaw = Self.encodeUUIDs(unique)
            let reconciled = Self.reconciledPlacements(placements, itemIDs: unique)
            placementsRaw = Self.encodePlacements(reconciled)
            updatedAt = Date()
        }
    }

    /// Persisted canvas layer placements ordered by `zIndex` ascending.
    public var placements: [CanvasLayerPlacement] {
        get {
            Self.decodePlacements(placementsRaw)
                .map { $0.clamped() }
                .sorted { $0.zIndex < $1.zIndex }
        }
        set {
            let sanitized = newValue.map { $0.clamped() }
            placementsRaw = Self.encodePlacements(sanitized)
            // Keep itemIDs synchronized with placement order if placements introduce an item
            let placementIDs = sanitized.map(\.itemID)
            let existingIDs = Set(Self.decodeUUIDs(itemIDsRaw))
            if Set(placementIDs) != existingIDs && !placementIDs.isEmpty {
                itemIDsRaw = Self.encodeUUIDs(Self.deduplicatedUUIDs(placementIDs))
            }
            updatedAt = Date()
        }
    }

    // MARK: - Canvas Manipulation Helpers

    public func placement(for itemID: UUID) -> CanvasLayerPlacement? {
        placements.first { $0.itemID == itemID }
    }

    /// Atomically updates or appends one garment's persisted canvas placement (zero snap-back).
    public func updatePlacement(_ updated: CanvasLayerPlacement) {
        var current = placements
        let clean = updated.clamped()
        if let idx = current.firstIndex(where: { $0.itemID == clean.itemID }) {
            current[idx] = clean
        } else {
            current.append(clean)
        }
        placementsRaw = Self.encodePlacements(current)
        var ids = itemIDs
        if !ids.contains(clean.itemID) {
            ids.append(clean.itemID)
            itemIDsRaw = Self.encodeUUIDs(ids)
        }
        updatedAt = Date()
    }

    public func bringToFront(itemID: UUID) {
        var current = placements
        guard let idx = current.firstIndex(where: { $0.itemID == itemID }) else { return }
        let maxZ = current.map(\.zIndex).max() ?? 0
        current[idx].zIndex = maxZ + 1
        // Compact zIndex values cleanly to 1...N
        let sorted = current.sorted { $0.zIndex < $1.zIndex }
        let compacted = sorted.enumerated().map { offset, layer -> CanvasLayerPlacement in
            var copy = layer
            copy.zIndex = offset + 1
            return copy
        }
        placementsRaw = Self.encodePlacements(compacted)
        updatedAt = Date()
    }

    /// Updates the garments in this outfit while optionally preserving the exact canvas coordinates
    /// of garments that remain in the outfit and laying out newly added garments cleanly.
    public func setItems(_ items: [ClothingItem], preserveExistingPlacements: Bool = true) {
        let uniqueItems = Self.deduplicatedItems(items)
        let newIDs = uniqueItems.map(\.id)
        itemIDsRaw = Self.encodeUUIDs(newIDs)

        let defaultsByID = Dictionary(
            CanvasLayerPlacement.defaultLayout(for: uniqueItems).map { ($0.itemID, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        if !preserveExistingPlacements {
            placementsRaw = Self.encodePlacements(CanvasLayerPlacement.defaultLayout(for: uniqueItems))
            updatedAt = Date()
            return
        }

        let existingByID = Dictionary(
            placements.map { ($0.itemID, $0) },
            uniquingKeysWith: { _, latest in latest }
        )
        var maxZ = existingByID.values.map(\.zIndex).max() ?? 0
        var merged: [CanvasLayerPlacement] = []

        for item in uniqueItems {
            if let kept = existingByID[item.id] {
                merged.append(kept.clamped())
            } else if var fresh = defaultsByID[item.id] {
                maxZ += 1
                fresh.zIndex = maxZ
                merged.append(fresh.clamped())
            } else {
                maxZ += 1
                merged.append(CanvasLayerPlacement(itemID: item.id, zIndex: maxZ))
            }
        }

        placementsRaw = Self.encodePlacements(merged)
        updatedAt = Date()
    }

    public func syncPlacements(with allItems: [ClothingItem]) {
        let itemMap = Dictionary(allItems.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let resolved = itemIDs.compactMap { itemMap[$0] }
        setItems(resolved, preserveExistingPlacements: true)
    }

    public func resolvedItems(from allItems: [ClothingItem]) -> [ClothingItem] {
        let itemMap = Dictionary(allItems.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return itemIDs.compactMap { itemMap[$0] }
    }

    // MARK: - Serialization Helpers

    public static func encodeUUIDs(_ ids: [UUID]) -> String {
        let strings = ids.map(\.uuidString)
        guard let data = try? JSONEncoder().encode(strings),
              let raw = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return raw
    }

    public static func decodeUUIDs(_ raw: String) -> [UUID] {
        guard let data = raw.data(using: .utf8),
              let strings = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return strings.compactMap(UUID.init(uuidString:))
    }

    public static func encodePlacements(_ placements: [CanvasLayerPlacement]) -> String {
        guard let data = try? JSONEncoder().encode(placements),
              let raw = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return raw
    }

    public static func decodePlacements(_ raw: String) -> [CanvasLayerPlacement] {
        guard let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([CanvasLayerPlacement].self, from: data) else {
            return []
        }
        return decoded
    }

    private static func deduplicatedUUIDs(_ ids: [UUID]) -> [UUID] {
        var seen = Set<UUID>()
        var result: [UUID] = []
        for id in ids where !seen.contains(id) {
            seen.insert(id)
            result.append(id)
        }
        return result
    }

    private static func deduplicatedItems(_ items: [ClothingItem]) -> [ClothingItem] {
        var seen = Set<UUID>()
        var result: [ClothingItem] = []
        for item in items where !seen.contains(item.id) {
            seen.insert(item.id)
            result.append(item)
        }
        return result
    }

    private static func reconciledPlacements(
        _ placements: [CanvasLayerPlacement],
        itemIDs: [UUID]
    ) -> [CanvasLayerPlacement] {
        let byID = Dictionary(placements.map { ($0.itemID, $0.clamped()) }, uniquingKeysWith: { _, latest in latest })
        var result: [CanvasLayerPlacement] = []
        var nextZ = (byID.values.map(\.zIndex).max() ?? 0) + 1

        for (index, id) in itemIDs.enumerated() {
            if let existing = byID[id] {
                result.append(existing)
            } else {
                // Deterministic staggered fallback when only itemIDs were supplied
                let y = min(0.85, 0.22 + Double(index) * 0.14)
                result.append(
                    CanvasLayerPlacement(
                        itemID: id,
                        normalizedX: 0.5,
                        normalizedY: y,
                        scale: 0.9,
                        rotationDegrees: 0,
                        zIndex: nextZ
                    )
                )
                nextZ += 1
            }
        }
        return result
    }
}
