import Foundation

public struct OutfitSuggestionRequest: Hashable, Sendable {
    public var season: Season
    public var occasion: Occasion
    public var pinnedItemIDs: Set<UUID>
    public var includeAccessories: Bool
    public var maxAccessories: Int
    public var excludeLaundry: Bool
    public var seed: Int

    public init(
        season: Season = Season.current(),
        occasion: Occasion = .casual,
        pinnedItemIDs: Set<UUID> = [],
        includeAccessories: Bool = true,
        maxAccessories: Int = 2,
        excludeLaundry: Bool = true,
        seed: Int = 0
    ) {
        self.season = season
        self.occasion = occasion
        self.pinnedItemIDs = pinnedItemIDs
        self.includeAccessories = includeAccessories
        self.maxAccessories = max(0, min(4, maxAccessories))
        self.excludeLaundry = excludeLaundry
        self.seed = seed
    }
}

public struct OutfitSuggestion: Identifiable {
    public let id: UUID
    public let items: [ClothingItem]
    public let itemIDs: [UUID]
    public let placements: [CanvasLayerPlacement]
    public let score: Double
    public let suggestedName: String
    public let harmonySummary: String

    public init(
        id: UUID = UUID(),
        items: [ClothingItem],
        placements: [CanvasLayerPlacement],
        score: Double,
        suggestedName: String,
        harmonySummary: String
    ) {
        self.id = id
        self.items = items
        self.itemIDs = items.map(\.id)
        self.placements = placements
        self.score = score
        self.suggestedName = suggestedName
        self.harmonySummary = harmonySummary
    }
}

/// Deterministic smart outfit generator matching season, occasion, color harmony, clean status,
/// least-recently-worn rotation bias, user-pinned garments, and optional Accessories inclusion.
public enum OutfitSuggestionEngine {
    public static func suggestSingle(
        from items: [ClothingItem],
        request: OutfitSuggestionRequest = OutfitSuggestionRequest(),
        referenceDate: Date = Date()
    ) -> OutfitSuggestion? {
        generateSuggestions(from: items, request: request, count: 1, referenceDate: referenceDate).first
    }

    public static func generateSuggestions(
        from allItems: [ClothingItem],
        request: OutfitSuggestionRequest = OutfitSuggestionRequest(),
        count: Int = 3,
        referenceDate: Date = Date()
    ) -> [OutfitSuggestion] {
        guard count > 0, !allItems.isEmpty else { return [] }

        // Sort deterministically by UUID so results never vary based on SwiftData fetch ordering
        let sortedAll = allItems.sorted { $0.id.uuidString < $1.id.uuidString }
        let pinnedIDs = request.pinnedItemIDs

        // Keep explicitly pinned garments even if in laundry; filter laundry out of unpinned pool
        let eligible = sortedAll.filter { item in
            if pinnedIDs.contains(item.id) { return true }
            if request.excludeLaundry && item.isInLaundry { return false }
            return true
        }
        guard !eligible.isEmpty else { return [] }

        let pinnedItems = eligible.filter { pinnedIDs.contains($0.id) }
        let byCategory = Dictionary(grouping: eligible, by: \.category)

        let tops = rankCandidates(byCategory[.tops] ?? [], request: request, referenceDate: referenceDate)
        let bottoms = rankCandidates(byCategory[.bottoms] ?? [], request: request, referenceDate: referenceDate)
        let dresses = rankCandidates(byCategory[.dresses] ?? [], request: request, referenceDate: referenceDate)
        let outerwearPool = rankCandidates(byCategory[.outerwear] ?? [], request: request, referenceDate: referenceDate)
        let shoesPool = rankCandidates(byCategory[.shoes] ?? [], request: request, referenceDate: referenceDate)
        let accessoriesPool = rankCandidates(byCategory[.accessories] ?? [], request: request, referenceDate: referenceDate)

        // Build candidate core silhouettes (either Dress-based or Top+Bottom separates)
        var coreCombos: [[ClothingItem]] = []

        let pinnedDresses = pinnedItems.filter { $0.category == .dresses }
        let pinnedTops = pinnedItems.filter { $0.category == .tops }
        let pinnedBottoms = pinnedItems.filter { $0.category == .bottoms }

        // 1. Separates combinations (skip if a dress is pinned without tops/bottoms)
        let canUseSeparates = pinnedDresses.isEmpty || !pinnedTops.isEmpty || !pinnedBottoms.isEmpty
        if canUseSeparates {
            let candidateTops = pinnedTops.isEmpty ? Array(tops.prefix(6)) : [pinnedTops[0]]
            let candidateBottoms = pinnedBottoms.isEmpty ? Array(bottoms.prefix(6)) : [pinnedBottoms[0]]

            if !candidateTops.isEmpty && !candidateBottoms.isEmpty {
                for top in candidateTops {
                    for bottom in candidateBottoms {
                        var combo = pinnedItems
                        appendUnique(top, to: &combo)
                        appendUnique(bottom, to: &combo)
                        coreCombos.append(combo)
                    }
                }
            }
        }

        // 2. Dress combinations (skip if both a top or bottom is explicitly pinned)
        let canUseDress = pinnedTops.isEmpty && pinnedBottoms.isEmpty
        if canUseDress {
            let candidateDresses = pinnedDresses.isEmpty ? Array(dresses.prefix(5)) : [pinnedDresses[0]]
            for dress in candidateDresses {
                var combo = pinnedItems
                appendUnique(dress, to: &combo)
                coreCombos.append(combo)
            }
        }

        // 3. Fallback if closet is still very small (e.g. only tops + shoes or only pinned items)
        if coreCombos.isEmpty {
            var fallback = pinnedItems
            if fallback.isEmpty, let firstCore = tops.first ?? dresses.first ?? bottoms.first ?? outerwearPool.first ?? eligible.first {
                fallback.append(firstCore)
            }
            if !fallback.isEmpty {
                coreCombos.append(fallback)
            }
        }

        // Enrich each core combo with outerwear, shoes, and accessories (when requested)
        var scoredCandidates: [(items: [ClothingItem], score: Double, harmony: Double)] = []
        var seenSignatures = Set<String>()

        for (comboIndex, core) in coreCombos.enumerated() {
            var outfit = core

            // Outerwear: always keep if pinned; otherwise add for cooler seasons when available
            let hasOuterwear = outfit.contains { $0.category == .outerwear }
            let prefersOuterwear = request.season == .autumn || request.season == .winter || request.season == .spring
            if !hasOuterwear && prefersOuterwear && !outerwearPool.isEmpty {
                if let bestOuter = pickBestAddition(
                    from: outerwearPool,
                    existing: outfit,
                    request: request,
                    referenceDate: referenceDate,
                    salt: comboIndex + request.seed * 7
                ) {
                    appendUnique(bestOuter, to: &outfit)
                }
            }

            // Shoes: include best matching shoes if not already pinned
            if !outfit.contains(where: { $0.category == .shoes }), !shoesPool.isEmpty {
                if let bestShoes = pickBestAddition(
                    from: shoesPool,
                    existing: outfit,
                    request: request,
                    referenceDate: referenceDate,
                    salt: comboIndex + request.seed * 13
                ) {
                    appendUnique(bestShoes, to: &outfit)
                }
            }

            // Accessories: directly addresses user feedback — add up to maxAccessories with distinct AccessoryType
            if request.includeAccessories && request.maxAccessories > 0 && !accessoriesPool.isEmpty {
                let existingAccessories = outfit.filter { $0.category == .accessories }
                var usedTypes = Set(existingAccessories.compactMap(\.accessoryType))
                var remainingSlots = max(0, request.maxAccessories - existingAccessories.count)

                var slotOffset = 0
                while remainingSlots > 0 {
                    let filteredAccessories = accessoriesPool.filter { candidate in
                        !outfit.contains(where: { $0.id == candidate.id })
                            && !usedTypes.contains(candidate.accessoryType ?? .other)
                    }
                    guard let bestAccessory = pickBestAddition(
                        from: filteredAccessories,
                        existing: outfit,
                        request: request,
                        referenceDate: referenceDate,
                        salt: comboIndex + request.seed * 19 + slotOffset * 5
                    ) else {
                        break
                    }
                    appendUnique(bestAccessory, to: &outfit)
                    usedTypes.insert(bestAccessory.accessoryType ?? .other)
                    remainingSlots -= 1
                    slotOffset += 1
                }
            }

            // Deduplicate identical garment sets
            let signature = outfit.map(\.id.uuidString).sorted().joined(separator: "|")
            guard !seenSignatures.contains(signature) else { continue }
            seenSignatures.insert(signature)

            let harmony = averageColorHarmony(for: outfit)
            let baseScore = scoreOutfit(
                outfit,
                harmony: harmony,
                request: request,
                referenceDate: referenceDate
            )
            // Small deterministic seed perturbation so Shuffle yields varied top picks
            let tieBreaker = deterministicNoise(signature: signature, seed: request.seed) * 14.0
            scoredCandidates.append((outfit, baseScore + tieBreaker, harmony))
        }

        scoredCandidates.sort { lhs, rhs in
            if abs(lhs.score - rhs.score) > 0.0001 {
                return lhs.score > rhs.score
            }
            let lSig = lhs.items.map(\.id.uuidString).sorted().joined()
            let rSig = rhs.items.map(\.id.uuidString).sorted().joined()
            return lSig < rSig
        }

        return Array(scoredCandidates.prefix(count)).enumerated().map { idx, entry in
            let sortedItems = entry.items.sorted { $0.category.sortOrder < $1.category.sortOrder }
            let placements = CanvasLayerPlacement.defaultLayout(for: sortedItems)
            let name = buildSuggestedName(
                occasion: request.occasion,
                season: request.season,
                index: idx + 1 + request.seed
            )
            let harmonyText = harmonySummaryText(harmony: entry.harmony, items: sortedItems)
            return OutfitSuggestion(
                items: sortedItems,
                placements: placements,
                score: min(100.0, max(0.0, entry.score)),
                suggestedName: name,
                harmonySummary: harmonyText
            )
        }
    }

    // MARK: - Scoring Helpers

    private static func rankCandidates(
        _ items: [ClothingItem],
        request: OutfitSuggestionRequest,
        referenceDate: Date
    ) -> [ClothingItem] {
        items.sorted { lhs, rhs in
            let lScore = itemScore(lhs, request: request, referenceDate: referenceDate)
                + deterministicNoise(signature: lhs.id.uuidString, seed: request.seed) * 8.0
            let rScore = itemScore(rhs, request: request, referenceDate: referenceDate)
                + deterministicNoise(signature: rhs.id.uuidString, seed: request.seed) * 8.0
            if abs(lScore - rScore) > 0.0001 {
                return lScore > rScore
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    private static func itemScore(
        _ item: ClothingItem,
        request: OutfitSuggestionRequest,
        referenceDate: Date
    ) -> Double {
        var score = 40.0

        // Season compatibility
        if item.seasons.contains(where: { $0.isCompatible(with: request.season) }) {
            score += 25.0
        } else {
            score -= 20.0
        }

        // Occasion compatibility
        if item.occasions.isEmpty || item.occasions.contains(request.occasion) {
            score += 20.0
        } else {
            score -= 10.0
        }

        // Least-recently-worn rotation boost so neglected pieces get styled
        score += rotationBonus(for: item, referenceDate: referenceDate)

        if item.isFavorite {
            score += 3.0
        }

        return score
    }

    private static func rotationBonus(for item: ClothingItem, referenceDate: Date) -> Double {
        if item.wearCount == 0 || item.lastWornDate == nil {
            return 14.0
        }
        guard let lastWorn = item.lastWornDate else { return 14.0 }
        let daysSinceWorn = max(0, referenceDate.timeIntervalSince(lastWorn) / 86_400.0)
        if daysSinceWorn >= 21 {
            return 12.0
        } else if daysSinceWorn >= 7 {
            return 7.0
        } else if daysSinceWorn < 2 {
            return -6.0 // Recently worn penalty
        }
        return 2.0
    }

    private static func pickBestAddition(
        from pool: [ClothingItem],
        existing: [ClothingItem],
        request: OutfitSuggestionRequest,
        referenceDate: Date,
        salt: Int
    ) -> ClothingItem? {
        guard !pool.isEmpty else { return nil }
        return pool.max { lhs, rhs in
            let lHarmony = averagePairHarmony(candidate: lhs, against: existing) * 30.0
            let rHarmony = averagePairHarmony(candidate: rhs, against: existing) * 30.0
            let lTotal = itemScore(lhs, request: request, referenceDate: referenceDate)
                + lHarmony
                + deterministicNoise(signature: lhs.id.uuidString, seed: salt) * 10.0
            let rTotal = itemScore(rhs, request: request, referenceDate: referenceDate)
                + rHarmony
                + deterministicNoise(signature: rhs.id.uuidString, seed: salt) * 10.0
            if abs(lTotal - rTotal) > 0.0001 {
                return lTotal < rTotal
            }
            return lhs.id.uuidString > rhs.id.uuidString
        }
    }

    private static func averagePairHarmony(candidate: ClothingItem, against existing: [ClothingItem]) -> Double {
        guard !existing.isEmpty else { return 0.9 }
        let color = candidate.wardrobeColor
        let total = existing.reduce(0.0) { acc, other in
            acc + WardrobeColor.harmonyScore(between: color, and: other.wardrobeColor)
        }
        return total / Double(existing.count)
    }

    public static func averageColorHarmony(for items: [ClothingItem]) -> Double {
        guard items.count >= 2 else { return 1.0 }
        var sum = 0.0
        var pairCount = 0
        for i in 0..<items.count {
            for j in (i + 1)..<items.count {
                sum += WardrobeColor.harmonyScore(
                    between: items[i].wardrobeColor,
                    and: items[j].wardrobeColor
                )
                pairCount += 1
            }
        }
        return pairCount > 0 ? (sum / Double(pairCount)) : 1.0
    }

    private static func scoreOutfit(
        _ items: [ClothingItem],
        harmony: Double,
        request: OutfitSuggestionRequest,
        referenceDate: Date
    ) -> Double {
        guard !items.isEmpty else { return 0 }
        let avgItemScore = items.reduce(0.0) { acc, item in
            acc + itemScore(item, request: request, referenceDate: referenceDate)
        } / Double(items.count)

        let harmonyPoints = harmony * 30.0
        let accessoryBonus = (request.includeAccessories && items.contains { $0.category == .accessories }) ? 4.0 : 0.0
        return (avgItemScore * 0.65) + harmonyPoints + accessoryBonus
    }

    private static func appendUnique(_ item: ClothingItem, to list: inout [ClothingItem]) {
        if !list.contains(where: { $0.id == item.id }) {
            list.append(item)
        }
    }

    private static func buildSuggestedName(occasion: Occasion, season: Season, index: Int) -> String {
        let seasonPart = season == .allSeason ? "" : "\(season.localizedTitle) "
        return "\(seasonPart)\(occasion.localizedTitle) #\(max(1, index))"
    }

    private static func harmonySummaryText(harmony: Double, items: [ClothingItem]) -> String {
        let accessoryCount = items.filter { $0.category == .accessories }.count
        let paletteLabel: String
        if harmony >= 0.88 {
            paletteLabel = L10n.tr("Balanced color palette")
        } else if harmony >= 0.72 {
            paletteLabel = L10n.tr("Coordinated tones")
        } else {
            paletteLabel = L10n.tr("Bold contrast mix")
        }

        if accessoryCount > 0 {
            return "\(paletteLabel) · \(L10n.tr("%lld accessories", Int64(accessoryCount)))"
        }
        return paletteLabel
    }

    /// Deterministic 0.0 ... 1.0 hash function using FNV-1a + SplitMix64 mixing.
    private static func deterministicNoise(signature: String, seed: Int) -> Double {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in signature.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        hash ^= UInt64(bitPattern: Int64(seed)) &* 0x9E37_79B9_7F4A_7C15
        hash = (hash ^ (hash >> 30)) &* 0xBF58_476D_1CE4_E5B9
        hash = (hash ^ (hash >> 27)) &* 0x94D0_49BB_1331_11EB
        hash = hash ^ (hash >> 31)
        return Double(hash & 0xFFFF) / Double(0xFFFF)
    }
}
