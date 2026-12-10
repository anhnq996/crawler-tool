import Foundation

public struct WardrobeSummary: Hashable, Sendable {
    public let totalItems: Int
    public let totalOutfits: Int
    public let inLaundryCount: Int
    public let totalClosetValue: Decimal
    public let averageCostPerWear: Decimal?
    public let unwornItemCount: Int
    public let neglectedItemCount: Int
    public let totalWearsLogged: Int

    public init(
        totalItems: Int,
        totalOutfits: Int,
        inLaundryCount: Int,
        totalClosetValue: Decimal,
        averageCostPerWear: Decimal?,
        unwornItemCount: Int,
        neglectedItemCount: Int,
        totalWearsLogged: Int
    ) {
        self.totalItems = totalItems
        self.totalOutfits = totalOutfits
        self.inLaundryCount = inLaundryCount
        self.totalClosetValue = totalClosetValue
        self.averageCostPerWear = averageCostPerWear
        self.unwornItemCount = unwornItemCount
        self.neglectedItemCount = neglectedItemCount
        self.totalWearsLogged = totalWearsLogged
    }
}

public struct CostPerWearEntry: Identifiable, Hashable, Sendable {
    public let itemID: UUID
    public let name: String
    public let brand: String
    public let category: ClothingCategory
    public let colorHex: String
    public let symbolName: String
    public let thumbnailFilename: String?
    public let purchasePrice: Decimal
    public let wearCount: Int
    public let costPerWear: Decimal
    public let lastWornDate: Date?

    public var id: UUID { itemID }

    public init(
        itemID: UUID,
        name: String,
        brand: String,
        category: ClothingCategory,
        colorHex: String,
        symbolName: String,
        thumbnailFilename: String?,
        purchasePrice: Decimal,
        wearCount: Int,
        costPerWear: Decimal,
        lastWornDate: Date?
    ) {
        self.itemID = itemID
        self.name = name
        self.brand = brand
        self.category = category
        self.colorHex = colorHex
        self.symbolName = symbolName
        self.thumbnailFilename = thumbnailFilename
        self.purchasePrice = purchasePrice
        self.wearCount = wearCount
        self.costPerWear = costPerWear
        self.lastWornDate = lastWornDate
    }
}

public struct CategoryBreakdown: Identifiable, Hashable, Sendable {
    public let category: ClothingCategory
    public let itemCount: Int
    public let totalValue: Decimal
    public let share: Double

    public var id: String { category.rawValue }

    public init(category: ClothingCategory, itemCount: Int, totalValue: Decimal, share: Double) {
        self.category = category
        self.itemCount = itemCount
        self.totalValue = totalValue
        self.share = share
    }
}

public struct ColorBreakdown: Identifiable, Hashable, Sendable {
    public let color: WardrobeColor
    public let itemCount: Int
    public let share: Double

    public var id: String { color.rawValue }

    public init(color: WardrobeColor, itemCount: Int, share: Double) {
        self.color = color
        self.itemCount = itemCount
        self.share = share
    }
}

public struct PackingGarmentEntry: Identifiable {
    public let item: ClothingItem
    public let outfitUsageCount: Int
    public let isPacked: Bool

    public var id: UUID { item.id }

    public init(item: ClothingItem, outfitUsageCount: Int, isPacked: Bool) {
        self.item = item
        self.outfitUsageCount = outfitUsageCount
        self.isPacked = isPacked
    }
}

public struct PackingDeduplicationResult {
    public let entries: [PackingGarmentEntry]
    public let usageCountByItemID: [UUID: Int]
    public let packedGarmentsCount: Int
    public let totalGarmentsCount: Int
    public let packedExtrasCount: Int
    public let totalExtrasCount: Int

    public var totalChecklistCount: Int {
        totalGarmentsCount + totalExtrasCount
    }

    public var totalPackedCount: Int {
        packedGarmentsCount + packedExtrasCount
    }

    public var progressFraction: Double {
        guard totalChecklistCount > 0 else { return 0 }
        return Double(totalPackedCount) / Double(totalChecklistCount)
    }

    public init(
        entries: [PackingGarmentEntry],
        usageCountByItemID: [UUID: Int],
        packedGarmentsCount: Int,
        totalGarmentsCount: Int,
        packedExtrasCount: Int,
        totalExtrasCount: Int
    ) {
        self.entries = entries
        self.usageCountByItemID = usageCountByItemID
        self.packedGarmentsCount = packedGarmentsCount
        self.totalGarmentsCount = totalGarmentsCount
        self.packedExtrasCount = packedExtrasCount
        self.totalExtrasCount = totalExtrasCount
    }
}

public enum WardrobeAnalyticsService {
    public static let defaultNeglectedDays = 60

    public static func summary(
        items: [ClothingItem],
        outfits: [OutfitCombination],
        logs: [OutfitLogEntry],
        neglectedDays: Int = defaultNeglectedDays,
        referenceDate: Date = Date()
    ) -> WardrobeSummary {
        let totalValue = items.reduce(Decimal(0)) { $0 + $1.purchasePrice }
        let laundryCount = items.filter(\.isInLaundry).count
        let unwornCount = items.filter { $0.wearCount == 0 }.count
        let cutoff = referenceDate.addingTimeInterval(-TimeInterval(max(1, neglectedDays) * 86_400))
        let neglectedCount = items.filter { item in
            if item.wearCount == 0 { return true }
            if let lastWorn = item.lastWornDate {
                return lastWorn < cutoff
            }
            return true
        }.count

        let pricedAndWorn = items.compactMap(\.costPerWear)
        let avgCPW: Decimal?
        if !pricedAndWorn.isEmpty {
            let sum = pricedAndWorn.reduce(Decimal(0), +)
            avgCPW = sum / Decimal(pricedAndWorn.count)
        } else {
            avgCPW = nil
        }

        let wearsFromItems = items.reduce(0) { $0 + $1.wearCount }
        let totalWears = max(logs.count, wearsFromItems)

        return WardrobeSummary(
            totalItems: items.count,
            totalOutfits: outfits.count,
            inLaundryCount: laundryCount,
            totalClosetValue: totalValue,
            averageCostPerWear: avgCPW,
            unwornItemCount: unwornCount,
            neglectedItemCount: neglectedCount,
            totalWearsLogged: totalWears
        )
    }

    /// Items worn at least once with purchase price > 0, ranked by lowest Cost-Per-Wear first.
    public static func bestValueItems(
        from items: [ClothingItem],
        limit: Int = 10
    ) -> [CostPerWearEntry] {
        guard limit > 0 else { return [] }
        let entries = items.compactMap { item -> CostPerWearEntry? in
            guard let cpw = item.costPerWear else { return nil }
            return CostPerWearEntry(
                itemID: item.id,
                name: item.name,
                brand: item.brand,
                category: item.category,
                colorHex: item.colorHex,
                symbolName: item.symbolName,
                thumbnailFilename: item.thumbnailFilename ?? item.imageFilename,
                purchasePrice: item.purchasePrice,
                wearCount: item.wearCount,
                costPerWear: cpw,
                lastWornDate: item.lastWornDate
            )
        }

        let sorted = entries.sorted { lhs, rhs in
            if lhs.costPerWear != rhs.costPerWear {
                return lhs.costPerWear < rhs.costPerWear
            }
            if lhs.wearCount != rhs.wearCount {
                return lhs.wearCount > rhs.wearCount
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
        return Array(sorted.prefix(limit))
    }

    /// Unworn garments or garments not worn in `neglectedDays`, ordered by highest purchase price first.
    public static func neglectedItems(
        from items: [ClothingItem],
        neglectedDays: Int = defaultNeglectedDays,
        referenceDate: Date = Date(),
        limit: Int = 10
    ) -> [CostPerWearEntry] {
        guard limit > 0 else { return [] }
        let cutoff = referenceDate.addingTimeInterval(-TimeInterval(max(1, neglectedDays) * 86_400))

        let neglected = items.filter { item in
            if item.wearCount == 0 { return true }
            if let lastWorn = item.lastWornDate {
                return lastWorn < cutoff
            }
            return true
        }

        let entries = neglected.map { item in
            CostPerWearEntry(
                itemID: item.id,
                name: item.name,
                brand: item.brand,
                category: item.category,
                colorHex: item.colorHex,
                symbolName: item.symbolName,
                thumbnailFilename: item.thumbnailFilename ?? item.imageFilename,
                purchasePrice: item.purchasePrice,
                wearCount: item.wearCount,
                costPerWear: item.effectiveCostPerWear,
                lastWornDate: item.lastWornDate
            )
        }

        let sorted = entries.sorted { lhs, rhs in
            if (lhs.wearCount == 0) != (rhs.wearCount == 0) {
                return lhs.wearCount == 0
            }
            if lhs.purchasePrice != rhs.purchasePrice {
                return lhs.purchasePrice > rhs.purchasePrice
            }
            let lDate = lhs.lastWornDate ?? .distantPast
            let rDate = rhs.lastWornDate ?? .distantPast
            if lDate != rDate {
                return lDate < rDate
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }

        return Array(sorted.prefix(limit))
    }

    public static func categoryBreakdown(from items: [ClothingItem]) -> [CategoryBreakdown] {
        guard !items.isEmpty else { return [] }
        let grouped = Dictionary(grouping: items, by: \.category)
        let total = Double(items.count)

        return ClothingCategory.allCases.compactMap { category in
            guard let group = grouped[category], !group.isEmpty else { return nil }
            let value = group.reduce(Decimal(0)) { $0 + $1.purchasePrice }
            return CategoryBreakdown(
                category: category,
                itemCount: group.count,
                totalValue: value,
                share: Double(group.count) / total
            )
        }.sorted { lhs, rhs in
            if lhs.itemCount != rhs.itemCount {
                return lhs.itemCount > rhs.itemCount
            }
            return lhs.category.sortOrder < rhs.category.sortOrder
        }
    }

    public static func colorBreakdown(from items: [ClothingItem]) -> [ColorBreakdown] {
        guard !items.isEmpty else { return [] }
        let grouped = Dictionary(grouping: items, by: \.wardrobeColor)
        let total = Double(items.count)

        return grouped.map { color, group in
            ColorBreakdown(
                color: color,
                itemCount: group.count,
                share: Double(group.count) / total
            )
        }.sorted { lhs, rhs in
            if lhs.itemCount != rhs.itemCount {
                return lhs.itemCount > rhs.itemCount
            }
            return lhs.color.rawValue < rhs.color.rawValue
        }
    }

    /// Deduplicates all garments required across a trip packing list's selected outfits
    /// and tracks how many outfits reuse each garment (highlighting versatile pieces).
    public static func deduplicatedPackingItems(
        for packingList: PackingList,
        outfits: [OutfitCombination],
        allItems: [ClothingItem]
    ) -> PackingDeduplicationResult {
        let outfitsByID = Dictionary(outfits.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let itemsByID = Dictionary(allItems.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let packedSet = packingList.packedItemIDs

        var usageCountByItemID: [UUID: Int] = [:]
        var orderedUniqueIDs: [UUID] = []

        for outfitID in packingList.outfitIDs {
            guard let outfit = outfitsByID[outfitID] else { continue }
            // Count each garment once per outfit even if an outfit somehow repeated an ID
            var seenInOutfit = Set<UUID>()
            for itemID in outfit.itemIDs where itemsByID[itemID] != nil {
                guard seenInOutfit.insert(itemID).inserted else { continue }
                if usageCountByItemID[itemID] == nil {
                    orderedUniqueIDs.append(itemID)
                }
                usageCountByItemID[itemID, default: 0] += 1
            }
        }

        let entries = orderedUniqueIDs.compactMap { id -> PackingGarmentEntry? in
            guard let item = itemsByID[id] else { return nil }
            return PackingGarmentEntry(
                item: item,
                outfitUsageCount: usageCountByItemID[id] ?? 1,
                isPacked: packedSet.contains(id)
            )
        }.sorted { lhs, rhs in
            if lhs.item.category.sortOrder != rhs.item.category.sortOrder {
                return lhs.item.category.sortOrder < rhs.item.category.sortOrder
            }
            if lhs.outfitUsageCount != rhs.outfitUsageCount {
                return lhs.outfitUsageCount > rhs.outfitUsageCount
            }
            return lhs.item.name.localizedCaseInsensitiveCompare(rhs.item.name) == .orderedAscending
        }

        let packedGarmentsCount = entries.filter(\.isPacked).count
        let extras = packingList.extraChecklistItems
        let packedExtrasCount = extras.filter(\.isPacked).count

        return PackingDeduplicationResult(
            entries: entries,
            usageCountByItemID: usageCountByItemID,
            packedGarmentsCount: packedGarmentsCount,
            totalGarmentsCount: entries.count,
            packedExtrasCount: packedExtrasCount,
            totalExtrasCount: extras.count
        )
    }

    // MARK: - Wear Count Synchronization

    /// Increments wear counts and updates `lastWornDate` when an `OutfitLogEntry` is recorded.
    public static func applyLogEntry(_ entry: OutfitLogEntry, to items: [ClothingItem]) {
        let itemsByID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let uniqueIDs = Set(entry.itemIDs)
        for id in uniqueIDs {
            itemsByID[id]?.recordWear(on: entry.date)
        }
    }

    /// Decrements wear counts and recalculates `lastWornDate` cleanly when a wear log is removed.
    public static func revertLogEntry(
        _ removedEntry: OutfitLogEntry,
        remainingLogs: [OutfitLogEntry],
        on items: [ClothingItem]
    ) {
        let itemsByID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let affectedIDs = Set(removedEntry.itemIDs)
        for id in affectedIDs {
            guard let item = itemsByID[id] else { continue }
            let latestRemainingDate = remainingLogs
                .filter { $0.id != removedEntry.id && $0.itemIDs.contains(id) }
                .map(\.date)
                .max()
            item.decrementWear(newLastWornDate: latestRemainingDate)
        }
    }
}
