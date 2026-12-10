import XCTest
@testable import OutfitPlanner

final class OutfitSuggestionEngineTests: XCTestCase {
    private func makeSampleWardrobe() -> [ClothingItem] {
        [
            ClothingItem(
                name: "Ivory Linen Shirt",
                category: .tops,
                colorName: WardrobeColor.ivory.rawValue,
                colorHex: WardrobeColor.ivory.hex,
                seasons: [.spring, .summer, .autumn],
                occasions: [.casual, .work],
                wearCount: 2
            ),
            ClothingItem(
                name: "Charcoal Knit Tee",
                category: .tops,
                colorName: WardrobeColor.charcoal.rawValue,
                colorHex: WardrobeColor.charcoal.hex,
                seasons: [.allSeason],
                occasions: [.casual, .work],
                wearCount: 0
            ),
            ClothingItem(
                name: "Navy Tailored Trousers",
                category: .bottoms,
                colorName: WardrobeColor.navy.rawValue,
                colorHex: WardrobeColor.navy.hex,
                seasons: [.allSeason],
                occasions: [.work, .casual],
                wearCount: 3
            ),
            ClothingItem(
                name: "Blue Denim Jeans",
                category: .bottoms,
                colorName: WardrobeColor.blue.rawValue,
                colorHex: WardrobeColor.blue.hex,
                seasons: [.allSeason],
                occasions: [.casual],
                wearCount: 1
            ),
            ClothingItem(
                name: "Olive Midi Dress",
                category: .dresses,
                colorName: WardrobeColor.olive.rawValue,
                colorHex: WardrobeColor.olive.hex,
                seasons: [.spring, .summer, .autumn],
                occasions: [.dateNight, .formal],
                wearCount: 0
            ),
            ClothingItem(
                name: "Camel Trench Coat",
                category: .outerwear,
                colorName: WardrobeColor.camel.rawValue,
                colorHex: WardrobeColor.camel.hex,
                seasons: [.spring, .autumn, .winter],
                occasions: [.work, .casual, .dateNight],
                wearCount: 1
            ),
            ClothingItem(
                name: "Brown Leather Loafers",
                category: .shoes,
                colorName: WardrobeColor.brown.rawValue,
                colorHex: WardrobeColor.brown.hex,
                seasons: [.allSeason],
                occasions: [.work, .casual, .dateNight],
                wearCount: 2
            ),
            ClothingItem(
                name: "Leather Tote Bag",
                category: .accessories,
                accessoryType: .bags,
                colorName: WardrobeColor.brown.rawValue,
                colorHex: WardrobeColor.brown.hex,
                seasons: [.allSeason],
                occasions: [.work, .casual],
                wearCount: 1
            ),
            ClothingItem(
                name: "Canvas Crossbody Bag",
                category: .accessories,
                accessoryType: .bags,
                colorName: WardrobeColor.beige.rawValue,
                colorHex: WardrobeColor.beige.hex,
                seasons: [.allSeason],
                occasions: [.casual],
                wearCount: 0
            ),
            ClothingItem(
                name: "Gold Hoop Earrings",
                category: .accessories,
                accessoryType: .jewelry,
                colorName: WardrobeColor.mustard.rawValue,
                colorHex: WardrobeColor.mustard.hex,
                seasons: [.allSeason],
                occasions: [.work, .casual, .dateNight],
                wearCount: 0
            ),
            ClothingItem(
                name: "Woven Leather Belt",
                category: .accessories,
                accessoryType: .belts,
                colorName: WardrobeColor.black.rawValue,
                colorHex: WardrobeColor.black.hex,
                seasons: [.allSeason],
                occasions: [.work, .casual],
                wearCount: 0
            )
        ]
    }

    func testIncludeAccessoriesToggleAddsDistinctAccessoryTypes() {
        let wardrobe = makeSampleWardrobe()
        let request = OutfitSuggestionRequest(
            season: .autumn,
            occasion: .work,
            pinnedItemIDs: [],
            includeAccessories: true,
            maxAccessories: 2,
            excludeLaundry: true,
            seed: 0
        )

        let suggestions = OutfitSuggestionEngine.generateSuggestions(from: wardrobe, request: request, count: 3)
        XCTAssertFalse(suggestions.isEmpty)

        for suggestion in suggestions {
            let accessories = suggestion.items.filter { $0.category == .accessories }
            XCTAssertFalse(accessories.isEmpty, "Expected accessories when includeAccessories is enabled")
            XCTAssertLessThanOrEqual(accessories.count, 2)

            // Verify we never pair two bags or two identical accessory sub-types
            let accessoryTypes = accessories.compactMap(\.accessoryType)
            XCTAssertEqual(Set(accessoryTypes).count, accessoryTypes.count)
        }
    }

    func testExcludeAccessoriesOmitsUnpinnedAccessories() {
        let wardrobe = makeSampleWardrobe()
        let request = OutfitSuggestionRequest(
            season: .autumn,
            occasion: .casual,
            pinnedItemIDs: [],
            includeAccessories: false,
            excludeLaundry: true,
            seed: 0
        )

        let suggestions = OutfitSuggestionEngine.generateSuggestions(from: wardrobe, request: request, count: 3)
        XCTAssertFalse(suggestions.isEmpty)
        for suggestion in suggestions {
            let accessories = suggestion.items.filter { $0.category == .accessories }
            XCTAssertTrue(accessories.isEmpty, "Unpinned accessories must be excluded when includeAccessories is false")
        }
    }

    func testPinnedItemsAlwaysPreservedAndUnpinnedLaundryExcluded() {
        let wardrobe = makeSampleWardrobe()
        // Put the Navy Trousers in laundry, and pin the Gold Hoop Earrings (also marked in laundry)
        guard let laundryTrousers = wardrobe.first(where: { $0.name == "Navy Tailored Trousers" }),
              let pinnedEarrings = wardrobe.first(where: { $0.name == "Gold Hoop Earrings" }) else {
            XCTFail("Expected sample items")
            return
        }

        laundryTrousers.isInLaundry = true
        pinnedEarrings.isInLaundry = true

        let request = OutfitSuggestionRequest(
            season: .autumn,
            occasion: .casual,
            pinnedItemIDs: [pinnedEarrings.id],
            includeAccessories: false, // Even if false, an explicitly pinned accessory stays locked in!
            excludeLaundry: true,
            seed: 1
        )

        let suggestions = OutfitSuggestionEngine.generateSuggestions(from: wardrobe, request: request, count: 3)
        XCTAssertFalse(suggestions.isEmpty)

        for suggestion in suggestions {
            XCTAssertTrue(suggestion.itemIDs.contains(pinnedEarrings.id), "Pinned item must always appear")
            XCTAssertFalse(suggestion.itemIDs.contains(laundryTrousers.id), "Unpinned laundry item must be excluded")
        }
    }

    func testPinnedDressSelectsDressPathWithoutAddingSeparates() {
        let wardrobe = makeSampleWardrobe()
        guard let dress = wardrobe.first(where: { $0.category == .dresses }) else {
            XCTFail("Expected dress")
            return
        }

        let request = OutfitSuggestionRequest(
            season: .autumn,
            occasion: .dateNight,
            pinnedItemIDs: [dress.id],
            includeAccessories: true,
            seed: 0
        )

        let suggestion = OutfitSuggestionEngine.suggestSingle(from: wardrobe, request: request)
        XCTAssertNotNil(suggestion)
        XCTAssertTrue(suggestion!.itemIDs.contains(dress.id))
        XCTAssertFalse(suggestion!.items.contains { $0.category == .bottoms })
        XCTAssertFalse(suggestion!.placements.isEmpty)
    }

    func testDeterministicGenerationMatchesSameSeed() {
        let wardrobe = makeSampleWardrobe()
        let request = OutfitSuggestionRequest(
            season: .spring,
            occasion: .work,
            includeAccessories: true,
            seed: 42
        )

        let run1 = OutfitSuggestionEngine.generateSuggestions(from: wardrobe, request: request, count: 3)
        let run2 = OutfitSuggestionEngine.generateSuggestions(from: wardrobe, request: request, count: 3)

        XCTAssertEqual(run1.map(\.itemIDs), run2.map(\.itemIDs))
    }
}
