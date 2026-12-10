import SwiftData
import XCTest
@testable import VideoCompressor

final class VCBackupServiceTests: XCTestCase {
    func testCSVFormulaInjectionEscaping() {
        let records = [
            CompressionJobRecord(fileName: "=CMD|'/C calc'!A0", sourceBytes: 10_000_000, outputBytes: 2_500_000),
            CompressionJobRecord(fileName: "+SUM(1,2)", sourceBytes: 5_000_000, outputBytes: 1_000_000),
            CompressionJobRecord(fileName: "-1+1", sourceBytes: 5_000_000, outputBytes: 1_000_000),
            CompressionJobRecord(fileName: "@import", sourceBytes: 5_000_000, outputBytes: 1_000_000)
        ]

        let csv = VCBackupService.makeCSVString(jobs: records)
        XCTAssertTrue(csv.contains("\"'=CMD"))
        XCTAssertTrue(csv.contains("\"'+SUM"))
        XCTAssertTrue(csv.contains("\"'-1+1"))
        XCTAssertTrue(csv.contains("\"'@import"))
        XCTAssertEqual(VCBackupService.csvEscape("\tTabLead"), "\"'\tTabLead\"")
        XCTAssertEqual(VCBackupService.csvEscape("\rCRLead"), "\"'\rCRLead\"")
    }

    @MainActor
    func testJSONBackupRoundTripAndDeduplication() throws {
        let schema = Schema([CompressionJobRecord.self])
        let config1 = ModelConfiguration(
            "vc-backup-test-1-\(UUID().uuidString)",
            schema: schema,
            isStoredInMemoryOnly: true
        )
        let container1 = try ModelContainer(for: schema, configurations: [config1])
        let context1 = container1.mainContext

        let job = CompressionJobRecord(
            fileName: "Vacation_4K.mov",
            preset: .discord10MB,
            codec: .h264,
            resolutionLabel: "1280×720",
            durationSeconds: 32.5,
            sourceBytes: 85_000_000,
            outputBytes: 9_100_000,
            savedToPhotos: true,
            preservedMetadata: true
        )
        context1.insert(job)
        try context1.save()

        let jsonData = try VCBackupService.makeJSONData(jobs: [job])
        let decoded = try VCBackupService.decodeJSONBackup(jsonData)
        XCTAssertEqual(decoded.jobs.count, 1)
        XCTAssertEqual(decoded.jobs.first?.fileName, "Vacation_4K.mov")
        XCTAssertEqual(decoded.jobs.first?.preset, .discord10MB)

        // Restoring into the same container skips duplicate IDs
        let firstPass = VCBackupService.restore(decoded, into: context1)
        XCTAssertEqual(firstPass, 0)

        // Restoring into a distinct isolated in-memory container inserts cleanly
        let config2 = ModelConfiguration(
            "vc-backup-test-2-\(UUID().uuidString)",
            schema: schema,
            isStoredInMemoryOnly: true
        )
        let container2 = try ModelContainer(for: schema, configurations: [config2])
        let secondPass = VCBackupService.restore(decoded, into: container2.mainContext)
        XCTAssertEqual(secondPass, 1)
    }

    @MainActor
    func testDemoDataSeederIdempotency() throws {
        let schema = Schema([CompressionJobRecord.self])
        let config = ModelConfiguration(
            "vc-demo-seed-\(UUID().uuidString)",
            schema: schema,
            isStoredInMemoryOnly: true
        )
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let firstCount = DemoDataSeeder.seedIfNeeded(into: context, locale: Locale(identifier: "en"))
        XCTAssertEqual(firstCount, 6)

        let secondCount = DemoDataSeeder.seedIfNeeded(into: context, locale: Locale(identifier: "en"))
        XCTAssertEqual(secondCount, 0)

        let allRecords = try context.fetch(FetchDescriptor<CompressionJobRecord>())
        XCTAssertEqual(allRecords.count, 6)
    }
}
