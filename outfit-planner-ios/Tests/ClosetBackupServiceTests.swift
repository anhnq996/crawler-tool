import XCTest
@testable import OutfitPlanner

final class ClosetBackupServiceTests: XCTestCase {
    func testJSONBackupRoundTripAllEntitiesIncludingTagsAndPlacements() throws {
        let item = ClothingItem(
            name: "Ivory Linen Shirt",
            category: .accessories,
            accessoryType: .bags,
            colorName: WardrobeColor.brown.rawValue,
            colorHex: WardrobeColor.brown.hex,
            seasons: [.spring, .autumn],
            occasions: [.work, .travel],
            customTags: ["work", "capsule", "leather"],
            brand: "Cuyana",
            purchasePrice: Decimal(string: "228.50")!,
            currencyCode: "USD",
            wearCount: 15,
            lastWornDate: Date(timeIntervalSince1970: 1_800_000_000),
            isInLaundry: false,
            isFavorite: true,
            notes: "Fits 14-inch laptop"
        )

        let placement = CanvasLayerPlacement(
            itemID: item.id,
            normalizedX: 0.72,
            normalizedY: 0.31,
            scale: 1.25,
            rotationDegrees: -12.5,
            zIndex: 3
        )
        let outfit = OutfitCombination(
            name: "Studio Workday",
            occasion: .work,
            season: .autumn,
            itemIDs: [item.id],
            placements: [placement],
            isFavorite: true,
            notes: "Clean monochrome lines"
        )
        let log = OutfitLogEntry(
            date: Date(timeIntervalSince1970: 1_800_050_000),
            timeSlot: .evening,
            outfitID: outfit.id,
            outfitNameSnapshot: outfit.name,
            itemIDs: [item.id],
            notes: "Gallery opening"
        )
        let packing = PackingList(
            tripName: "Osaka Business Trip",
            destination: "Osaka",
            startDate: Date(timeIntervalSince1970: 1_800_100_000),
            endDate: Date(timeIntervalSince1970: 1_800_359_200),
            outfitIDs: [outfit.id],
            extraChecklistItems: [PackingExtraItem(title: "Passport", isPacked: true)],
            packedItemIDs: [item.id]
        )

        let data = try ClosetBackupService.makeJSONData(
            items: [item],
            outfits: [outfit],
            logs: [log],
            packingLists: [packing],
            currencyCode: "USD"
        )

        let decoded = try ClosetBackupService.decodeJSONBackup(data)
        XCTAssertEqual(decoded.items.count, 1)
        XCTAssertEqual(decoded.outfits.count, 1)
        XCTAssertEqual(decoded.logs.count, 1)
        XCTAssertEqual(decoded.packingLists.count, 1)

        let restoredItem = decoded.items[0].toClothingItem()
        XCTAssertEqual(restoredItem.id, item.id)
        XCTAssertEqual(restoredItem.category, .accessories)
        XCTAssertEqual(restoredItem.accessoryType, .bags)
        XCTAssertEqual(restoredItem.customTags, ["work", "capsule", "leather"])
        XCTAssertEqual(restoredItem.purchasePrice, Decimal(string: "228.50")!)
        XCTAssertEqual(restoredItem.wearCount, 15)

        let restoredOutfit = decoded.outfits[0].toOutfitCombination()
        XCTAssertEqual(restoredOutfit.placements.count, 1)
        XCTAssertEqual(restoredOutfit.placements[0].normalizedX, 0.72, accuracy: 0.0001)
        XCTAssertEqual(restoredOutfit.placements[0].normalizedY, 0.31, accuracy: 0.0001)
        XCTAssertEqual(restoredOutfit.placements[0].scale, 1.25, accuracy: 0.0001)
        XCTAssertEqual(restoredOutfit.placements[0].rotationDegrees, -12.5, accuracy: 0.0001)

        let restoredLog = decoded.logs[0].toOutfitLogEntry()
        XCTAssertEqual(restoredLog.timeSlot, .evening)
        XCTAssertEqual(restoredLog.outfitID, outfit.id)

        let restoredPacking = decoded.packingLists[0].toPackingList()
        XCTAssertEqual(restoredPacking.tripName, "Osaka Business Trip")
        XCTAssertEqual(restoredPacking.packedItemIDs, [item.id])
        XCTAssertEqual(restoredPacking.extraChecklistItems.count, 1)
    }

    func testJSONDecodeDeduplicatesAndSanitizesCorruptEntries() throws {
        let valid = ClothingItem(name: "Merino Sweater", purchasePrice: Decimal(95))
        let duplicate = ClothingItem(id: valid.id, name: "Merino Sweater Duplicate", purchasePrice: Decimal(95))
        let blank = ClothingItem(name: "   ", purchasePrice: Decimal(20))

        let data = try ClosetBackupService.makeJSONData(
            items: [valid, duplicate, blank],
            outfits: [],
            logs: [],
            packingLists: [],
            currencyCode: "USD"
        )

        let decoded = try ClosetBackupService.decodeJSONBackup(data)
        XCTAssertEqual(decoded.items.count, 1)
        XCTAssertEqual(decoded.items[0].id, valid.id)
    }

    func testInvalidJSONThrowsClosetBackupError() {
        let badData = Data("{\"corrupt\": true}".utf8)
        XCTAssertThrowsError(try ClosetBackupService.decodeJSONBackup(badData)) { error in
            XCTAssertTrue(error is ClosetBackupError)
        }
    }

    func testCSVExportEscapesFormulaInjectionAndDelimiters() throws {
        let item = ClothingItem(
            name: "=HYPERLINK(\"bad\"), \"Silk\" Top",
            category: .tops,
            customTags: ["-tag1", "@tag2"],
            brand: "+RiskyBrand",
            purchasePrice: Decimal(string: "89.99")!,
            currencyCode: "USD",
            wearCount: 3,
            notes: "Line 1\nLine 2"
        )

        let csv = ClosetBackupService.makeCSVString(items: [item], currencyCode: "USD")
        XCTAssertTrue(csv.hasPrefix("ID,Name,Category,AccessoryType,Color,ColorHex,Brand,PurchasePrice"))
        XCTAssertTrue(csv.contains("\"'=HYPERLINK(\"\"bad\"\"), \"\"Silk\"\" Top\""))
        XCTAssertTrue(csv.contains("\"'+RiskyBrand\""))
        XCTAssertTrue(csv.contains("\"'-tag1; @tag2\""))
        XCTAssertTrue(csv.contains("\"Line 1\nLine 2\""))

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let url = try ClosetBackupService.writeCSVFile(items: [item], currencyCode: "USD", directory: tempDir)
        let readBack = try String(contentsOf: url, encoding: .utf8)
        XCTAssertEqual(readBack, csv)
    }

    func testAutomaticLocalSnapshotRotationAndRecovery() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let item1 = ClothingItem(name: "Trench Coat", category: .outerwear)
        let item2 = ClothingItem(name: "Leather Loafers", category: .shoes)

        XCTAssertFalse(ClosetBackupService.hasAutomaticLocalSnapshot(directory: tempDir))

        let firstSaved = ClosetBackupService.saveAutomaticLocalSnapshot(
            items: [item1],
            outfits: [],
            logs: [],
            packingLists: [],
            currencyCode: "USD",
            directory: tempDir
        )
        XCTAssertTrue(firstSaved)
        XCTAssertTrue(ClosetBackupService.hasAutomaticLocalSnapshot(directory: tempDir))

        let secondSaved = ClosetBackupService.saveAutomaticLocalSnapshot(
            items: [item1, item2],
            outfits: [],
            logs: [],
            packingLists: [],
            currencyCode: "USD",
            directory: tempDir
        )
        XCTAssertTrue(secondSaved)

        // Empty closet save must NOT wipe out the healthy local snapshot!
        let emptySaved = ClosetBackupService.saveAutomaticLocalSnapshot(
            items: [],
            outfits: [],
            logs: [],
            packingLists: [],
            currencyCode: "USD",
            directory: tempDir
        )
        XCTAssertFalse(emptySaved)

        let recovered = ClosetBackupService.loadLatestAutomaticSnapshot(directory: tempDir)
        XCTAssertNotNil(recovered)
        XCTAssertEqual(recovered?.items.count, 2)
    }

    func testStrictCurrencyDecimalParser() {
        XCTAssertEqual(CurrencyFormatting.parseDecimal("$1,299.99", currencyCode: "USD"), Decimal(string: "1299.99"))
        XCTAssertEqual(CurrencyFormatting.parseDecimal("CA$89.99", currencyCode: "CAD"), Decimal(string: "89.99"))
        XCTAssertEqual(CurrencyFormatting.parseDecimal("NT$1,200", currencyCode: "TWD"), Decimal(1_200))
        XCTAssertEqual(CurrencyFormatting.parseDecimal("R$50,25", currencyCode: "BRL"), Decimal(string: "50.25"))
        XCTAssertEqual(CurrencyFormatting.parseDecimal("49,95", currencyCode: "EUR"), Decimal(string: "49.95"))
        XCTAssertEqual(CurrencyFormatting.parseDecimal("299.000 ₫", currencyCode: "VND"), Decimal(299_000))
        XCTAssertNil(CurrencyFormatting.parseDecimal("abc", currencyCode: "USD"))
        XCTAssertNil(CurrencyFormatting.parseDecimal("-15.00", currencyCode: "USD"))
        XCTAssertNil(CurrencyFormatting.parseDecimal("", currencyCode: "USD"))
    }
}
