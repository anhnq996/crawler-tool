import SwiftData
import XCTest
@testable import PhotoCleaner

final class CleanerReportServiceTests: XCTestCase {
    func testCSVFormulaInjectionEscaping() {
        let maliciousEntry = CleaningHistoryEntry(
            category: .screenshots,
            itemsDeleted: 5,
            bytesReclaimed: 12_500_000,
            notes: "=CMD|'/C calc'!A0"
        )
        let tabEntry = CleaningHistoryEntry(
            category: .blurryPhotos,
            itemsDeleted: 2,
            bytesReclaimed: 4_000_000,
            notes: "\t+SUM(1,2)"
        )
        let csv = CleanerReportService.makeCSVString(historyEntries: [maliciousEntry, tabEntry])
        XCTAssertTrue(csv.contains("\"'=CMD"))
        XCTAssertTrue(csv.contains("\"'\t+SUM"))
    }

    @MainActor
    func testJSONBackupRoundTripAndDeduplication() throws {
        let schema = Schema([CleaningHistoryEntry.self, ScanSessionRecord.self])
        let config1 = ModelConfiguration(
            "cleaner-test-1-\(UUID().uuidString)",
            schema: schema,
            isStoredInMemoryOnly: true
        )
        let container1 = try ModelContainer(for: schema, configurations: [config1])
        let context1 = container1.mainContext

        let entry = CleaningHistoryEntry(
            category: .exactDuplicates,
            itemsDeleted: 12,
            bytesReclaimed: 48_000_000,
            isDemo: false,
            notes: "Vacation cleanup"
        )
        let session = ScanSessionRecord(
            totalAssetsScanned: 240,
            duplicateCount: 14,
            similarCount: 22,
            blurryCount: 8,
            screenshotCount: 19,
            largeVideoCount: 3,
            reclaimableBytes: 420_000_000,
            scanDurationSeconds: 2.4,
            isDemo: false
        )
        context1.insert(entry)
        context1.insert(session)
        try context1.save()

        let jsonData = try CleanerReportService.makeJSONData(
            historyEntries: [entry],
            scanSessions: [session]
        )
        let decoded = try CleanerReportService.decodeJSONBackup(jsonData)
        XCTAssertEqual(decoded.historyEntries.count, 1)
        XCTAssertEqual(decoded.scanSessions.count, 1)

        // Restore into the same container skips duplicates cleanly
        let firstPass = CleanerReportService.restore(decoded, into: context1)
        XCTAssertEqual(firstPass.historyInserted, 0)
        XCTAssertEqual(firstPass.sessionsInserted, 0)

        // Restore into an isolated second container inserts cleanly
        let config2 = ModelConfiguration(
            "cleaner-test-2-\(UUID().uuidString)",
            schema: schema,
            isStoredInMemoryOnly: true
        )
        let container2 = try ModelContainer(for: schema, configurations: [config2])
        let secondPass = CleanerReportService.restore(decoded, into: container2.mainContext)
        XCTAssertEqual(secondPass.historyInserted, 1)
        XCTAssertEqual(secondPass.sessionsInserted, 1)
    }
}
