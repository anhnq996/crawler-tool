import SwiftData
import XCTest
@testable import TVRemote

final class TVBackupServiceTests: XCTestCase {
    func testCSVFormulaInjectionEscaping() {
        let maliciousTV = TVDevice(
            name: "=CMD|'/C calc'!A0",
            roomName: "+Living",
            brand: .samsungTizen,
            ipAddress: "192.168.1.50"
        )
        let csv = TVBackupService.makeCSVString(devices: [maliciousTV])
        XCTAssertTrue(csv.contains("\"'=CMD"))
        XCTAssertTrue(csv.contains("\"'+Living"))
    }

    @MainActor
    func testJSONBackupRoundTripAndDeduplication() throws {
        let schema = Schema([TVDevice.self, TVMacro.self])
        let config1 = ModelConfiguration("backup-test-1-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config1])
        let context = container.mainContext

        let tv = TVDevice(
            name: "Bedroom Roku",
            roomName: "Bedroom",
            brand: .roku,
            ipAddress: "192.168.1.77",
            pairingToken: "secret-token"
        )
        let macro = TVMacro(
            name: "Evening Watch",
            steps: [TVMacroStep(command: .launchApp(.netflix), delayMilliseconds: 500)]
        )
        context.insert(tv)
        context.insert(macro)
        try context.save()

        let jsonData = try TVBackupService.makeJSONData(devices: [tv], macros: [macro], includePairingTokens: false)
        let decoded = try TVBackupService.decodeJSONBackup(jsonData)
        XCTAssertEqual(decoded.devices.count, 1)
        XCTAssertEqual(decoded.devices.first?.pairingToken, "")
        XCTAssertEqual(decoded.macros.count, 1)

        // Restore into the same context should skip already existing IDs
        let firstPass = TVBackupService.restore(decoded, into: context)
        XCTAssertEqual(firstPass.devicesInserted, 0)
        XCTAssertEqual(firstPass.macrosInserted, 0)

        // Restore into a fresh isolated container inserts cleanly
        let config2 = ModelConfiguration("backup-test-2-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let freshContainer = try ModelContainer(for: schema, configurations: [config2])
        let secondPass = TVBackupService.restore(decoded, into: freshContainer.mainContext)
        XCTAssertEqual(secondPass.devicesInserted, 1)
        XCTAssertEqual(secondPass.macrosInserted, 1)
    }
}
