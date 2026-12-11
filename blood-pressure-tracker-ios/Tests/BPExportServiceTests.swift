import PDFKit
import XCTest
@testable import BloodPressureTracker

final class BPExportServiceTests: XCTestCase {
    func testCSVEscapingFormulaInjectionGuardAndHeaders() throws {
        let profile = BPProfile(name: "=Mom, \"VIP\"", isPrimary: true)
        let reading = BPReading(
            profileID: profile.id,
            systolic: 128,
            diastolic: 82,
            pulse: 71,
            arm: .left,
            posture: .seated,
            tags: [.morning, .afterMedication],
            medicationNote: "+Amlodipine 5mg",
            notes: "@Check with Dr. Smith\nLine 2"
        )

        let csv = BPExportService.makeCSVString(readings: [reading], profiles: [profile])
        XCTAssertTrue(csv.hasPrefix("ID,DateTime,Profile,Systolic(mmHg),Diastolic(mmHg),Pulse(bpm),Category,PulsePressure,MAP"))
        XCTAssertTrue(csv.contains("\"'=Mom, \"\"VIP\"\"\""))
        XCTAssertTrue(csv.contains("'+Amlodipine 5mg"))
        XCTAssertTrue(csv.contains("\"'@Check with Dr. Smith\nLine 2\""))

        let url = try BPExportService.writeCSVFile(readings: [reading], profiles: [profile])
        XCTAssertEqual(url.pathExtension, "csv")
        let readBack = try String(contentsOf: url, encoding: .utf8)
        XCTAssertEqual(readBack, csv)
    }

    func testJSONBackupRoundTripDeduplicationAndSanitization() throws {
        let profile = BPProfile(name: "Dad", relationshipLabel: "Father", targetSystolic: 130, targetDiastolic: 80, isPrimary: true)
        let r1 = BPReading(
            profileID: profile.id,
            systolic: 132,
            diastolic: 84,
            pulse: 72,
            measuredAt: Date(timeIntervalSince1970: 1_796_900_000),
            arm: .right,
            posture: .seated,
            tags: [.evening],
            medicationNote: "Losartan 50mg",
            notes: "Felt relaxed"
        )

        let jsonData = try BPExportService.makeJSONData(profiles: [profile], readings: [r1])
        let decoded = try BPExportService.decodeJSONBackup(jsonData)
        XCTAssertEqual(decoded.profiles.count, 1)
        XCTAssertEqual(decoded.readings.count, 1)

        let restoredProfile = decoded.profiles[0].toBPProfile()
        let restoredReading = decoded.readings[0].toBPReading()
        XCTAssertEqual(restoredProfile.id, profile.id)
        XCTAssertEqual(restoredProfile.name, "Dad")
        XCTAssertEqual(restoredReading.id, r1.id)
        XCTAssertEqual(restoredReading.systolic, 132)
        XCTAssertEqual(restoredReading.diastolic, 84)
        XCTAssertEqual(restoredReading.pulse, 72)
        XCTAssertEqual(restoredReading.arm, .right)
        XCTAssertEqual(restoredReading.medicationNote, "Losartan 50mg")

        // Verify duplicate IDs & corrupt readings inside JSON payload are deduplicated/dropped
        let corruptDTO = BPReadingBackupDTO(
            id: UUID(),
            profileID: profile.id,
            systolic: 0,
            diastolic: -10,
            pulse: nil,
            measuredAt: Date(),
            armRaw: "left",
            postureRaw: "seated",
            tagsRaw: [],
            medicationNote: "",
            notes: ""
        )
        let envelopeWithDups = PulseLogBackupEnvelope(
            profiles: [BPProfileBackupDTO(from: profile), BPProfileBackupDTO(from: profile)],
            readings: [BPReadingBackupDTO(from: r1), BPReadingBackupDTO(from: r1), corruptDTO]
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let dupData = try encoder.encode(envelopeWithDups)
        let sanitized = try BPExportService.decodeJSONBackup(dupData)
        XCTAssertEqual(sanitized.profiles.count, 1)
        XCTAssertEqual(sanitized.readings.count, 1)
        XCTAssertEqual(sanitized.readings[0].id, r1.id)
    }

    func testInvalidJSONThrowsFormatError() {
        let badData = Data("{\"not_valid\": 123}".utf8)
        XCTAssertThrowsError(try BPExportService.decodeJSONBackup(badData)) { error in
            XCTAssertTrue(error is BPExportError)
        }
    }

    func testDoctorMultiPagePDFGenerationAndDisclaimer() throws {
        let profileID = UUID()
        let now = Date()
        var readings: [BPReading] = []
        for idx in 0..<36 {
            readings.append(
                BPReading(
                    profileID: profileID,
                    systolic: 118 + (idx % 24),
                    diastolic: 74 + (idx % 16),
                    pulse: 65 + (idx % 12),
                    measuredAt: now.addingTimeInterval(TimeInterval(-idx * 43_200)),
                    arm: idx % 2 == 0 ? .left : .right,
                    posture: .seated,
                    tags: idx % 2 == 0 ? [.morning] : [.evening],
                    medicationNote: idx % 3 == 0 ? "Lisinopril 10mg" : "",
                    notes: "Check #\(idx + 1)"
                )
            )
        }

        let pdfData = BPExportService.makeDoctorPDFData(
            readings: readings,
            profileName: "Nguyen Van A",
            rangeTitle: "Last 30 Days",
            locale: Locale(identifier: "en_US")
        )

        XCTAssertGreaterThan(pdfData.count, 1500)
        let header = String(data: pdfData.prefix(5), encoding: .ascii)
        XCTAssertEqual(header, "%PDF-")

        let doc = try XCTUnwrap(PDFDocument(data: pdfData))
        XCTAssertGreaterThanOrEqual(doc.pageCount, 2)
        let fullText = doc.string ?? ""
        XCTAssertTrue(fullText.contains("PulseLog"))
        XCTAssertTrue(fullText.contains("Nguyen Van A"))
        XCTAssertTrue(fullText.contains("Medical Disclaimer"))

        let fileURL = try BPExportService.writeDoctorPDFFile(
            readings: Array(readings.prefix(5)),
            profileName: "Nguyen Van A",
            rangeTitle: "Last 7 Days",
            targetSystolic: 130,
            targetDiastolic: 85,
            locale: Locale(identifier: "en_US")
        )
        XCTAssertEqual(fileURL.pathExtension, "pdf")
        let diskData = try Data(contentsOf: fileURL)
        let diskDoc = try XCTUnwrap(PDFDocument(data: diskData))
        XCTAssertGreaterThanOrEqual(diskDoc.pageCount, 1)
        let diskText = diskDoc.string ?? ""
        XCTAssertTrue(diskText.contains("130/85"))
        XCTAssertTrue(diskText.contains("Trends"))
    }
}
