import XCTest
@testable import OutfitPlanner

final class CanvasPlacementTests: XCTestCase {
    func testClampingBoundsAndAngleNormalization() {
        let id = UUID()
        let outOfBounds = CanvasLayerPlacement(
            itemID: id,
            normalizedX: 1.8,
            normalizedY: -0.4,
            scale: 9.0,
            rotationDegrees: 270.0,
            zIndex: 2
        )

        XCTAssertEqual(outOfBounds.normalizedX, CanvasLayerPlacement.maxPosition, accuracy: 0.0001)
        XCTAssertEqual(outOfBounds.normalizedY, CanvasLayerPlacement.minPosition, accuracy: 0.0001)
        XCTAssertEqual(outOfBounds.scale, CanvasLayerPlacement.maxScale, accuracy: 0.0001)
        XCTAssertEqual(outOfBounds.rotationDegrees, -90.0, accuracy: 0.0001)
    }

    func testDragScaleAndRotationCommitWithoutSnapBack() {
        let id = UUID()
        var placement = CanvasLayerPlacement(
            itemID: id,
            normalizedX: 0.50,
            normalizedY: 0.50,
            scale: 1.0,
            rotationDegrees: 0.0,
            zIndex: 1
        )

        // Simulate dragging +80pt right and -40pt up on a 400x400 canvas
        placement.applyTranslation(dx: 80, dy: -40, canvasWidth: 400, canvasHeight: 400)
        placement.applyScale(1.35)
        placement.applyRotation(deltaDegrees: 22.5)

        XCTAssertEqual(placement.normalizedX, 0.70, accuracy: 0.0001)
        XCTAssertEqual(placement.normalizedY, 0.40, accuracy: 0.0001)
        XCTAssertEqual(placement.scale, 1.35, accuracy: 0.0001)
        XCTAssertEqual(placement.rotationDegrees, 22.5, accuracy: 0.0001)

        let outfit = OutfitCombination(name: "Canvas Test", itemIDs: [id], placements: [placement])
        outfit.updatePlacement(placement)

        // Read back from persisted JSON raw string
        let readBack = outfit.placement(for: id)
        XCTAssertNotNil(readBack)
        XCTAssertEqual(readBack!.normalizedX, 0.70, accuracy: 0.0001)
        XCTAssertEqual(readBack!.normalizedY, 0.40, accuracy: 0.0001)
        XCTAssertEqual(readBack!.scale, 1.35, accuracy: 0.0001)
        XCTAssertEqual(readBack!.rotationDegrees, 22.5, accuracy: 0.0001)
    }

    func testSetItemsPreservesExistingPlacementsAndBringToFront() {
        let top = ClothingItem(name: "Linen Shirt", category: .tops)
        let bottom = ClothingItem(name: "Trousers", category: .bottoms)
        let bag = ClothingItem(name: "Leather Tote", category: .accessories, accessoryType: .bags)

        let outfit = OutfitCombination(
            name: "Layered Look",
            itemIDs: [top.id, bottom.id],
            placements: [
                CanvasLayerPlacement(itemID: top.id, normalizedX: 0.33, normalizedY: 0.25, scale: 1.1, rotationDegrees: 5, zIndex: 1),
                CanvasLayerPlacement(itemID: bottom.id, normalizedX: 0.52, normalizedY: 0.68, scale: 1.0, rotationDegrees: 0, zIndex: 2)
            ]
        )

        // Bring top to front
        outfit.bringToFront(itemID: top.id)
        XCTAssertEqual(outfit.placements.last?.itemID, top.id)

        // Add bag while preserving custom positions of top & bottom
        outfit.setItems([top, bottom, bag], preserveExistingPlacements: true)
        XCTAssertEqual(outfit.itemIDs.count, 3)
        XCTAssertEqual(outfit.placement(for: top.id)?.normalizedX ?? 0, 0.33, accuracy: 0.0001)
        XCTAssertEqual(outfit.placement(for: bottom.id)?.normalizedY ?? 0, 0.68, accuracy: 0.0001)
        XCTAssertNotNil(outfit.placement(for: bag.id))
    }

    func testCustomTagsPersistAndDeduplicateCaseInsensitively() {
        let item = ClothingItem(
            name: "Work Blazer",
            category: .outerwear,
            customTags: ["Work", "  work  ", "Capsule", ""]
        )

        XCTAssertEqual(item.customTags, ["Work", "Capsule"])

        item.addTag("travel")
        item.addTag("TRAVEL")
        XCTAssertEqual(item.customTags, ["Work", "Capsule", "travel"])

        item.removeTag("work")
        XCTAssertEqual(item.customTags, ["Capsule", "travel"])
    }
}
