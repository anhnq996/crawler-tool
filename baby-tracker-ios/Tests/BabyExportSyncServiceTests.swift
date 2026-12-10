import PDFKit
import SwiftData
import XCTest
@testable import BabyTracker

final class BabyExportSyncServiceTests: XCTestCase {
    @MainActor
    func testCSVFormulaInjectionProtectionAndRFC4180Quoting() throws {
        let schema = Schema([
            BabyProfile.self,
            FeedingLog.self,
            SleepSession.self,
            DiaperLog.self,
            PumpingLog.self,
            GrowthMeasurement.self
        ])
        let config = ModelConfiguration("cribnote-csv-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let baby = BabyProfile(name: "=MaliciousBaby", isPrimary: true)
        context.insert(baby)

        let feed = FeedingLog(
            babyID: baby.id,
            timestamp: Date(timeIntervalSince1970: 1_796_900_000),
            feedingType: .solid,
            solidFoodName: "  +Oatmeal",
            notes: "@Caregiver\tNote, \"quoted\"",
            baby: baby
        )
        let newlineFeed = FeedingLog(
            babyID: baby.id,
            timestamp: Date(timeIntervalSince1970: 1_796_900_120),
            feedingType: .solid,
            solidFoodName: "\n=1+1",
            notes: "\r\n-SUM(A1:A2)",
            baby: baby
        )
        context.insert(feed)
        context.insert(newlineFeed)
        baby.feedingLogs.append(feed)
        baby.feedingLogs.append(newlineFeed)
        try context.save()

        let csv = BabyExportSyncService.makeCSVString(baby: baby, volumeUnit: .oz, locale: Locale(identifier: "en_US"))
        XCTAssertTrue(csv.hasPrefix("ID,Baby Name,Category,Timestamp"))
        XCTAssertTrue(csv.contains("\"'=MaliciousBaby\""))
        XCTAssertTrue(csv.contains("\"'  +Oatmeal\""))
        XCTAssertTrue(csv.contains("\"'\n=1+1\""))
        XCTAssertTrue(csv.contains("\"'\r\n-SUM(A1:A2)\""))
        XCTAssertTrue(csv.contains("\"'@Caregiver\tNote, \"\"quoted\"\"\""))
    }

    @MainActor
    func testPartnerSyncPackUUIDDeduplicationAndConflictResolutionAcrossIsolatedStores() throws {
        let schema = Schema([
            BabyProfile.self,
            FeedingLog.self,
            SleepSession.self,
            DiaperLog.self,
            PumpingLog.self,
            GrowthMeasurement.self
        ])

        let configA = ModelConfiguration("cribnote-sync-a-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let containerA = try ModelContainer(for: schema, configurations: [configA])
        let contextA = containerA.mainContext

        let configB = ModelConfiguration("cribnote-sync-b-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let containerB = try ModelContainer(for: schema, configurations: [configB])
        let contextB = containerB.mainContext

        let t0 = Date(timeIntervalSince1970: 1_796_900_000)
        let baby = BabyProfile(
            name: "Leo",
            birthDate: t0.addingTimeInterval(-60 * 86_400),
            sex: .boy,
            isPrimary: true,
            createdAt: t0,
            updatedAt: t0
        )
        contextA.insert(baby)

        let feed = FeedingLog(
            babyID: baby.id,
            timestamp: t0,
            feedingType: .nursing,
            leftDurationSeconds: 420,
            rightDurationSeconds: 300,
            lastSide: .right,
            notes: "Initial note",
            updatedAt: t0,
            baby: baby
        )
        let diaper = DiaperLog(babyID: baby.id, timestamp: t0.addingTimeInterval(600), kind: .wet, updatedAt: t0, baby: baby)
        let sleep = SleepSession(babyID: baby.id, startedAt: t0, endedAt: t0.addingTimeInterval(3600), sleepType: .nap, updatedAt: t0, baby: baby)
        let pump = PumpingLog(babyID: baby.id, timestamp: t0, durationSeconds: 600, leftAmountML: 50, rightAmountML: 60, updatedAt: t0, baby: baby)
        let growth = GrowthMeasurement(babyID: baby.id, measuredAt: t0, weightKg: 5.4, lengthCm: 58.2, updatedAt: t0, baby: baby)

        contextA.insert(feed)
        contextA.insert(diaper)
        contextA.insert(sleep)
        contextA.insert(pump)
        contextA.insert(growth)
        baby.feedingLogs = [feed]
        baby.diaperLogs = [diaper]
        baby.sleepSessions = [sleep]
        baby.pumpingLogs = [pump]
        baby.growthMeasurements = [growth]
        try contextA.save()

        // Mom exports .cribnote Partner Sync Pack
        let data1 = try BabyExportSyncService.makeSyncArchiveData(babies: [baby], senderLabel: "Mom")
        let decoded1 = try BabyExportSyncService.decodeSyncArchive(data1)

        // Dad imports into fresh containerB -> inserts 1 baby + 5 logs
        let firstMerge = BabyExportSyncService.mergeArchive(decoded1, into: contextB)
        XCTAssertEqual(firstMerge.babiesInserted, 1)
        XCTAssertEqual(firstMerge.logsInserted, 5)
        XCTAssertEqual(firstMerge.logsSkipped, 0)

        // Importing the identical pack again skips all 5 logs (zero duplicates!)
        let repeatMerge = BabyExportSyncService.mergeArchive(decoded1, into: contextB)
        XCTAssertEqual(repeatMerge.babiesInserted, 0)
        XCTAssertEqual(repeatMerge.logsInserted, 0)
        XCTAssertEqual(repeatMerge.logsSkipped, 5)

        // Mom edits the feeding note with newer updatedAt and adds a new diaper -> merges cleanly
        feed.notes = "Updated note after burping"
        feed.updatedAt = t0.addingTimeInterval(1800)
        let newDiaper = DiaperLog(babyID: baby.id, timestamp: t0.addingTimeInterval(2400), kind: .mixed, updatedAt: t0.addingTimeInterval(2400), baby: baby)
        contextA.insert(newDiaper)
        baby.diaperLogs.append(newDiaper)
        try contextA.save()

        let data2 = try BabyExportSyncService.makeSyncArchiveData(babies: [baby], senderLabel: "Mom")
        let decoded2 = try BabyExportSyncService.decodeSyncArchive(data2)
        let secondMerge = BabyExportSyncService.mergeArchive(decoded2, into: contextB)

        XCTAssertEqual(secondMerge.logsInserted, 1)
        XCTAssertEqual(secondMerge.logsUpdated, 1)
        XCTAssertEqual(secondMerge.logsSkipped, 4)

        let mergedFeedings = try contextB.fetch(FetchDescriptor<FeedingLog>())
        XCTAssertEqual(mergedFeedings.count, 1)
        XCTAssertEqual(mergedFeedings.first?.notes, "Updated note after burping")
    }

    @MainActor
    func testPediatricianVisitPDFGenerationProducesValidDocument() throws {
        let schema = Schema([
            BabyProfile.self,
            FeedingLog.self,
            SleepSession.self,
            DiaperLog.self,
            PumpingLog.self,
            GrowthMeasurement.self
        ])
        let config = ModelConfiguration("cribnote-pdf-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let seeded = DemoDataSeeder.seedIfNeeded(into: context, locale: Locale(identifier: "en_US"))
        XCTAssertGreaterThan(seeded, 10)

        let babies = try context.fetch(FetchDescriptor<BabyProfile>())
        let baby = try XCTUnwrap(babies.first)
        let pdfData = BabyExportSyncService.makePediatricianPDFData(
            baby: baby,
            reportDays: 14,
            volumeUnit: .oz,
            growthSystem: .imperial,
            locale: Locale(identifier: "en_US")
        )

        XCTAssertGreaterThan(pdfData.count, 1_500)
        XCTAssertEqual(String(data: pdfData.prefix(5), encoding: .ascii), "%PDF-")

        let document = try XCTUnwrap(PDFDocument(data: pdfData))
        XCTAssertGreaterThanOrEqual(document.pageCount, 1)
        let text = document.string ?? ""
        XCTAssertTrue(text.contains("CribNote"))
        XCTAssertTrue(text.contains("Maya"))
        XCTAssertTrue(text.contains("not medical advice"))
    }
}
