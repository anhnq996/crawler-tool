import SwiftData
import XCTest
@testable import BluetoothFinder

final class BLEBackupServiceTests: XCTestCase {
    func testCSVFormulaInjectionEscaping() {
        let maliciousDevice = SavedBLEDevice(
            peripheralUUIDString: UUID().uuidString,
            name: "=CMD|'/C calc'!A0",
            category: .audio,
            manufacturerName: "+EvilVendor",
            lastPinLabel: "@Home"
        )
        let tabDevice = SavedBLEDevice(
            peripheralUUIDString: UUID().uuidString,
            name: "\tTabPayload",
            category: .tracker,
            manufacturerName: "-DashVendor",
            lastPinLabel: "\rCRPin"
        )
        let csv = BLEBackupService.makeCSVString(devices: [maliciousDevice, tabDevice])
        XCTAssertTrue(csv.contains("\"'=CMD"))
        XCTAssertTrue(csv.contains("\"'+EvilVendor"))
        XCTAssertTrue(csv.contains("\"'@Home"))
        XCTAssertTrue(csv.contains("\"'\tTabPayload"))
        XCTAssertTrue(csv.contains("\"'-DashVendor"))
        XCTAssertTrue(csv.contains("\"'\rCRPin"))
    }

    @MainActor
    func testJSONBackupRoundTripAndDeduplication() throws {
        let schema = Schema([SavedBLEDevice.self, SightingRecord.self])
        let config1 = ModelConfiguration(
            "ble-backup-test-1-\(UUID().uuidString)",
            schema: schema,
            isStoredInMemoryOnly: true
        )
        let container = try ModelContainer(for: schema, configurations: [config1])
        let context = container.mainContext

        let peripheralID = UUID()
        let device = SavedBLEDevice(
            peripheralUUIDString: peripheralID.uuidString,
            name: "Studio AirPods Pro",
            category: .audio,
            manufacturerName: "Apple",
            txPowerCalibration: -58,
            lastKnownRSSI: -60,
            lastKnownDistanceMeters: 1.2,
            lastPinLatitude: 37.3346,
            lastPinLongitude: -122.0090,
            lastPinLabel: "Desk"
        )
        let sighting = SightingRecord(
            deviceID: device.id,
            peripheralUUIDString: peripheralID.uuidString,
            deviceNameSnapshot: device.name,
            rssi: -60,
            estimatedDistanceMeters: 1.2,
            latitude: 37.3346,
            longitude: -122.0090,
            locationLabel: "Desk",
            isManualPin: true
        )
        context.insert(device)
        context.insert(sighting)
        try context.save()

        let jsonData = try BLEBackupService.makeJSONData(devices: [device], sightings: [sighting])
        let decoded = try BLEBackupService.decodeJSONBackup(jsonData)
        XCTAssertEqual(decoded.devices.count, 1)
        XCTAssertEqual(decoded.devices.first?.name, "Studio AirPods Pro")
        XCTAssertEqual(decoded.sightings.count, 1)

        // Restore into the same container skips already present IDs
        let samePass = BLEBackupService.restore(decoded, into: context)
        XCTAssertEqual(samePass.devicesInserted, 0)
        XCTAssertEqual(samePass.sightingsInserted, 0)

        // Restore into a second isolated named in-memory container inserts cleanly
        let config2 = ModelConfiguration(
            "ble-backup-test-2-\(UUID().uuidString)",
            schema: schema,
            isStoredInMemoryOnly: true
        )
        let freshContainer = try ModelContainer(for: schema, configurations: [config2])
        let freshPass = BLEBackupService.restore(decoded, into: freshContainer.mainContext)
        XCTAssertEqual(freshPass.devicesInserted, 1)
        XCTAssertEqual(freshPass.sightingsInserted, 1)
    }
}
