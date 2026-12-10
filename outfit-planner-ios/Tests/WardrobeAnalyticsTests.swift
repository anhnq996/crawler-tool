import XCTest
@testable import OutfitPlanner

final class WardrobeAnalyticsTests: XCTestCase {
    func testTotalClosetValueCostPerWearAndNeglectedItems() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let ninetyDaysAgo = now.addingTimeInterval(-90 * 86_400)
        let twoDaysAgo = now.addingTimeInterval(-2 * 86_400)

        let shirt = ClothingItem(
            name: "Linen Shirt",
            category: .tops,
            colorName: WardrobeColor.white.rawValue,
            colorHex: WardrobeColor.white.hex,
            purchasePrice: Decimal(60),
            wearCount: 20,
            lastWornDate: twoDaysAgo
        )
        let coat = ClothingItem(
            name: "Wool Trench",
            category: .outerwear,
            colorName: WardrobeColor.camel.rawValue,
            colorHex: WardrobeColor.camel.hex,
            purchasePrice: Decimal(240),
            wearCount: 12,
            lastWornDate: twoDaysAgo
        )
        let unwornBlouse = ClothingItem(
            name: "Silk Blouse",
            category: .tops,
            colorName: WardrobeColor.terracotta.rawValue,
            colorHex: WardrobeColor.terracotta.hex,
            purchasePrice: Decimal(150),
            wearCount: 0,
            lastWornDate: nil
        )
        let neglectedDress = ClothingItem(
            name: "Gala Dress",
            category: .dresses,
            colorName: WardrobeColor.olive.rawValue,
            colorHex: WardrobeColor.olive.hex,
            purchasePrice: Decimal(200),
            wearCount: 2,
            lastWornDate: ninetyDaysAgo
        )

        let items = [shirt, coat, unwornBlouse, neglectedDress]
        let summary = WardrobeAnalyticsService.summary(
            items: items,
            outfits: [],
            logs: [],
            neglectedDays: 60,
            referenceDate: now
        )

        XCTAssertEqual(summary.totalItems, 4)
        XCTAssertEqual(summary.totalClosetValue, Decimal(650))
        XCTAssertEqual(summary.unwornItemCount, 1)
        XCTAssertEqual(summary.neglectedItemCount, 2)

        // Best value ranking: Linen Shirt ($3/wear) -> Wool Trench ($20/wear) -> Gala Dress ($100/wear)
        let bestValue = WardrobeAnalyticsService.bestValueItems(from: items, limit: 5)
        XCTAssertEqual(bestValue.count, 3)
        XCTAssertEqual(bestValue[0].itemID, shirt.id)
        XCTAssertEqual(bestValue[0].costPerWear, Decimal(3))
        XCTAssertEqual(bestValue[1].itemID, coat.id)
        XCTAssertEqual(bestValue[1].costPerWear, Decimal(20))

        // Neglected ranking: Unworn Silk Blouse first, then 90-day-old Gala Dress
        let neglected = WardrobeAnalyticsService.neglectedItems(
            from: items,
            neglectedDays: 60,
            referenceDate: now,
            limit: 5
        )
        XCTAssertEqual(neglected.count, 2)
        XCTAssertEqual(neglected[0].itemID, unwornBlouse.id)
        XCTAssertEqual(neglected[1].itemID, neglectedDress.id)

        // Breakdown shares sum to 1.0
        let catBreakdown = WardrobeAnalyticsService.categoryBreakdown(from: items)
        let catShareSum = catBreakdown.reduce(0.0) { $0 + $1.share }
        XCTAssertEqual(catShareSum, 1.0, accuracy: 0.0001)

        let colorBreakdown = WardrobeAnalyticsService.colorBreakdown(from: items)
        let colorShareSum = colorBreakdown.reduce(0.0) { $0 + $1.share }
        XCTAssertEqual(colorShareSum, 1.0, accuracy: 0.0001)
    }

    func testTripPackingDeduplicationAndProgress() {
        let shirt = ClothingItem(name: "White Tee", category: .tops)
        let jeans = ClothingItem(name: "Denim Jeans", category: .bottoms)
        let jacket = ClothingItem(name: "Camel Trench", category: .outerwear)
        let sneakers = ClothingItem(name: "White Sneakers", category: .shoes)
        let dress = ClothingItem(name: "Olive Dress", category: .dresses)

        let outfit1 = OutfitCombination(name: "Day 1", itemIDs: [shirt.id, jeans.id, jacket.id, sneakers.id])
        let outfit2 = OutfitCombination(name: "Day 2", itemIDs: [dress.id, jacket.id, sneakers.id])

        let packing = PackingList(
            tripName: "Weekend Trip",
            outfitIDs: [outfit1.id, outfit2.id],
            extraChecklistItems: [
                PackingExtraItem(title: "Passport", isPacked: true),
                PackingExtraItem(title: "Charger", isPacked: false)
            ],
            packedItemIDs: [jacket.id, sneakers.id]
        )

        let result = WardrobeAnalyticsService.deduplicatedPackingItems(
            for: packing,
            outfits: [outfit1, outfit2],
            allItems: [shirt, jeans, jacket, sneakers, dress]
        )

        // 7 item references across 2 outfits deduplicate to 5 unique garments
        XCTAssertEqual(result.totalGarmentsCount, 5)
        XCTAssertEqual(result.usageCountByItemID[jacket.id], 2)
        XCTAssertEqual(result.usageCountByItemID[sneakers.id], 2)
        XCTAssertEqual(result.usageCountByItemID[shirt.id], 1)

        // 2 packed garments + 1 packed extra out of 5 + 2 = 7 total checklist items
        XCTAssertEqual(result.packedGarmentsCount, 2)
        XCTAssertEqual(result.packedExtrasCount, 1)
        XCTAssertEqual(result.totalPackedCount, 3)
        XCTAssertEqual(result.totalChecklistCount, 7)
        XCTAssertEqual(result.progressFraction, 3.0 / 7.0, accuracy: 0.0001)
    }

    func testMultipleDailyOutfitLogsUpdateAndRevertWearCounts() {
        var utcCalendar = Calendar(identifier: .gregorian)
        utcCalendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = Date(timeIntervalSince1970: 1_800_000_000) // 2027-01-15 08:00:00 UTC
        let evening = day.addingTimeInterval(6 * 3600)       // 2027-01-15 14:00:00 UTC

        let jacket = ClothingItem(name: "Trench", category: .outerwear, wearCount: 0)
        let trousers = ClothingItem(name: "Trousers", category: .bottoms, wearCount: 0)
        let dress = ClothingItem(name: "Slip Dress", category: .dresses, wearCount: 0)

        let morningLog = OutfitLogEntry(
            date: day,
            timeSlot: .morning,
            outfitNameSnapshot: "Office Look",
            itemIDs: [jacket.id, trousers.id],
            calendar: utcCalendar
        )
        let eveningLog = OutfitLogEntry(
            date: evening,
            timeSlot: .evening,
            outfitNameSnapshot: "Dinner Look",
            itemIDs: [jacket.id, dress.id],
            calendar: utcCalendar
        )

        XCTAssertEqual(morningLog.dayKey, eveningLog.dayKey)
        XCTAssertNotEqual(morningLog.timeSlot, eveningLog.timeSlot)

        let items = [jacket, trousers, dress]
        WardrobeAnalyticsService.applyLogEntry(morningLog, to: items)
        WardrobeAnalyticsService.applyLogEntry(eveningLog, to: items)

        XCTAssertEqual(jacket.wearCount, 2)
        XCTAssertEqual(trousers.wearCount, 1)
        XCTAssertEqual(dress.wearCount, 1)
        XCTAssertEqual(jacket.lastWornDate, evening)

        // Revert evening log: jacket drops to 1 with lastWornDate rolled back to morning
        WardrobeAnalyticsService.revertLogEntry(eveningLog, remainingLogs: [morningLog], on: items)
        XCTAssertEqual(jacket.wearCount, 1)
        XCTAssertEqual(jacket.lastWornDate, day)
        XCTAssertEqual(dress.wearCount, 0)
        XCTAssertNil(dress.lastWornDate)
    }
}
