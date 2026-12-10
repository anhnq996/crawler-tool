import PDFKit
import SwiftData
import XCTest
@testable import DecibelMeter

final class NoiseBackupServiceTests: XCTestCase {
    func testCSVFormulaInjectionEscapingAndHeaders() throws {
        let maliciousSession = NoiseSession(
            title: "=CMD|'/C calc'!A0",
            locationLabel: "+Nursery",
            preset: .babyNursery,
            weighting: .aWeighted,
            responseSpeed: .fast,
            startedAt: Date(timeIntervalSince1970: 1_796_900_000),
            endedAt: Date(timeIntervalSince1970: 1_796_900_060),
            durationSeconds: 60,
            minDB: 40.0,
            avgDB: 44.5,
            maxDB: 52.0,
            laeqDB: 45.2,
            notes: "@Check\tReport"
        )

        let csv = NoiseReportPDFService.makeCSVString(sessions: [maliciousSession])
        XCTAssertTrue(csv.hasPrefix("ID,Started At,Title,Location,Preset,Weighting"))
        XCTAssertTrue(csv.contains("\"'=CMD"))
        XCTAssertTrue(csv.contains("\"'+Nursery\""))
        XCTAssertTrue(csv.contains("\"'@Check\tReport\""))
    }

    @MainActor
    func testJSONBackupRoundTripDeduplicationAcrossIsolatedContainers() throws {
        let schema = Schema([NoiseSession.self, NoiseSamplePoint.self])
        let config1 = ModelConfiguration("decibel-backup-1-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container1 = try ModelContainer(for: schema, configurations: [config1])
        let context1 = container1.mainContext

        let start = Date(timeIntervalSince1970: 1_796_900_000)
        let session = NoiseSession(
            title: "Living Room Check",
            locationLabel: "Living Room",
            preset: .neighborDispute,
            weighting: .cWeighted,
            responseSpeed: .fast,
            startedAt: start,
            endedAt: start.addingTimeInterval(30),
            durationSeconds: 30,
            minDB: 52.0,
            avgDB: 64.0,
            maxDB: 78.5,
            laeqDB: 66.2,
            thresholdDB: 65.0,
            exceedanceCount: 1,
            notes: "Bass vibration test"
        )
        context1.insert(session)

        let sample = NoiseSamplePoint(
            sessionID: session.id,
            timestamp: start.addingTimeInterval(10),
            elapsedSeconds: 10,
            decibelValue: 72.4,
            peakDecibelValue: 78.5,
            weighting: .cWeighted,
            isExceedance: true,
            session: session
        )
        context1.insert(sample)
        session.samplePoints = [sample]
        try context1.save()

        let jsonData = try NoiseReportPDFService.makeJSONData(sessions: [session])
        let decoded = try NoiseReportPDFService.decodeJSONBackup(jsonData)
        XCTAssertEqual(decoded.sessions.count, 1)
        XCTAssertEqual(decoded.sessions.first?.samples.count, 1)

        // Restore into the same context skips existing UUIDs
        let sameResult = NoiseReportPDFService.restore(decoded, into: context1)
        XCTAssertEqual(sameResult.sessionsInserted, 0)
        XCTAssertEqual(sameResult.samplesInserted, 0)

        // Restore into a second isolated container inserts cleanly
        let config2 = ModelConfiguration("decibel-backup-2-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container2 = try ModelContainer(for: schema, configurations: [config2])
        let freshResult = NoiseReportPDFService.restore(decoded, into: container2.mainContext)
        XCTAssertEqual(freshResult.sessionsInserted, 1)
        XCTAssertEqual(freshResult.samplesInserted, 1)
    }

    func testInvalidJSONThrowsFormatError() {
        let badData = Data("{\"invalid\": true}".utf8)
        XCTAssertThrowsError(try NoiseReportPDFService.decodeJSONBackup(badData)) { error in
            XCTAssertTrue(error is NoiseExportError)
        }
    }

    @MainActor
    func testEvidencePDFGenerationProducesValidPDF() throws {
        let schema = Schema([NoiseSession.self, NoiseSamplePoint.self])
        let config = ModelConfiguration("decibel-pdf-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let inserted = DemoDataSeeder.seedIfNeeded(into: context, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(inserted, 4)

        let sessions = try context.fetch(FetchDescriptor<NoiseSession>())
        let session = try XCTUnwrap(sessions.first)
        let pdfData = NoiseReportPDFService.makeEvidencePDFData(session: session, locale: Locale(identifier: "en_US"))

        XCTAssertGreaterThan(pdfData.count, 1_500)
        XCTAssertEqual(String(data: pdfData.prefix(5), encoding: .ascii), "%PDF-")

        let document = try XCTUnwrap(PDFDocument(data: pdfData))
        XCTAssertGreaterThanOrEqual(document.pageCount, 1)
        XCTAssertTrue((document.string ?? "").contains("DecibelLab"))
    }
}
