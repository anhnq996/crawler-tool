import XCTest
@testable import BluetoothFinder

final class BLEManufacturerParserTests: XCTestCase {
    func testAppleContinuityAirPodsAndFindMyParsing() {
        // Apple (0x004C little-endian: 4C 00) + Continuity 0x07 (Proximity Pairing / AirPods)
        let airpodsData = Data([0x4C, 0x00, 0x07, 0x19, 0x01, 0x0E])
        let airpods = BLEManufacturerParser.parse(
            manufacturerData: airpodsData,
            serviceUUIDs: [],
            localName: nil
        )
        XCTAssertEqual(airpods.companyID, 0x004C)
        XCTAssertEqual(airpods.companyName, "Apple")
        XCTAssertEqual(airpods.appleContinuitySubtype, "AirPods / Beats Proximity")
        XCTAssertEqual(airpods.inferredCategory, .audio)
        XCTAssertFalse(airpods.isLikelyTrackerBeacon)

        // Apple (0x004C) + Continuity 0x12 (FindMy / AirTag)
        let findMyData = Data([0x4C, 0x00, 0x12, 0x19, 0x00, 0x11])
        let findMy = BLEManufacturerParser.parse(
            manufacturerData: findMyData,
            serviceUUIDs: ["FD44"],
            localName: nil
        )
        XCTAssertEqual(findMy.companyID, 0x004C)
        XCTAssertEqual(findMy.appleContinuitySubtype, "FindMy / AirTag Beacon")
        XCTAssertEqual(findMy.inferredCategory, .tracker)
        XCTAssertTrue(findMy.isLikelyTrackerBeacon)
    }

    func testMultiVendorCompanyIDsAndServiceUUIDInference() {
        // Sony 0x012D -> [0x2D, 0x01]
        let sony = BLEManufacturerParser.parse(
            manufacturerData: Data([0x2D, 0x01, 0x03, 0x00]),
            serviceUUIDs: [],
            localName: "WH-1000XM5"
        )
        XCTAssertEqual(sony.companyName, "Sony")
        XCTAssertEqual(sony.inferredCategory, .audio)

        // Fitbit 0x026B -> [0x6B, 0x02]
        let fitbit = BLEManufacturerParser.parse(
            manufacturerData: Data([0x6B, 0x02, 0x01]),
            serviceUUIDs: ["0000180D-0000-1000-8000-00805F9B34FB"],
            localName: nil
        )
        XCTAssertEqual(fitbit.companyName, "Fitbit")
        XCTAssertEqual(fitbit.inferredCategory, .watchFitness)
        XCTAssertEqual(fitbit.advertisement.serviceUUIDs.first, "180D")

        // Tile 0x067C -> [0x7C, 0x06]
        let tile = BLEManufacturerParser.parse(
            manufacturerData: Data([0x7C, 0x06, 0x02]),
            serviceUUIDs: ["FEED"],
            localName: nil
        )
        XCTAssertEqual(tile.companyName, "Tile")
        XCTAssertEqual(tile.inferredCategory, .tracker)
        XCTAssertTrue(tile.isLikelyTrackerBeacon)

        // Apple Pencil via HID UUID 1812 + name
        let pencil = BLEManufacturerParser.parse(
            manufacturerData: Data([0x4C, 0x00, 0x19, 0x02]),
            serviceUUIDs: ["1812"],
            localName: "Apple Pencil"
        )
        XCTAssertEqual(pencil.inferredCategory, .stylus)
    }

    func testUnknownTrackerWatchPersistenceThreshold() {
        let start = Date()
        let tooShort = BLEScannerService.evaluateTrackerAlert(
            isLikelyTracker: true,
            isSavedOrWhitelisted: false,
            sightingCount: 10,
            firstSeenAt: start,
            lastSeenAt: start.addingTimeInterval(15),
            companyName: "Apple"
        )
        XCTAssertFalse(tooShort.flagged)

        let persistentUnknown = BLEScannerService.evaluateTrackerAlert(
            isLikelyTracker: true,
            isSavedOrWhitelisted: false,
            sightingCount: AppConstants.trackerMinSightings,
            firstSeenAt: start,
            lastSeenAt: start.addingTimeInterval(AppConstants.trackerPersistenceSeconds + 5),
            companyName: "Tile"
        )
        XCTAssertTrue(persistentUnknown.flagged)
        XCTAssertNotNil(persistentUnknown.reason)

        let ownedTracker = BLEScannerService.evaluateTrackerAlert(
            isLikelyTracker: true,
            isSavedOrWhitelisted: true,
            sightingCount: 20,
            firstSeenAt: start,
            lastSeenAt: start.addingTimeInterval(120),
            companyName: "Apple"
        )
        XCTAssertFalse(ownedTracker.flagged)
    }
}
