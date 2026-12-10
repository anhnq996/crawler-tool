import PDFKit
import SwiftData
import XCTest
@testable import WorkHoursTracker

final class PayrollExportServiceTests: XCTestCase {
    func testCSVFormulaInjectionEscapingRawAndTrimmed() {
        let job = JobProfile(name: "  =CMD|'/C calc'!A0", employerName: "\t+Employer")
        let start = Date(timeIntervalSince1970: 1_796_900_000)
        let shift = WorkShift(
            jobID: job.id,
            clockInAt: start,
            clockOutAt: start.addingTimeInterval(14_400),
            isCompleted: true,
            notes: "-Note\r\nNext",
            tagsCSV: " @NightShift",
            job: job
        )

        let csv = PayrollExportService.makeCSVString(jobs: [job], shifts: [shift])
        XCTAssertTrue(csv.hasPrefix("Shift ID,Job Name,Employer,Clock In,Clock Out"))
        XCTAssertTrue(csv.contains("\"'  =CMD"))
        XCTAssertTrue(csv.contains("\"'\t+Employer\""))
        XCTAssertTrue(csv.contains("\"'-Note"))
        XCTAssertTrue(csv.contains("\"' @NightShift\""))

        // Direct escaping check across all 6 dangerous prefixes raw & whitespace-trimmed (including leading newlines)
        for prefix in ["=", "+", "-", "@", "\t", "\r"] {
            let rawEscaped = PayrollExportService.csvEscape("\(prefix)1+1", guardFormula: true)
            XCTAssertTrue(rawEscaped.hasPrefix("\"'\(prefix)"), "Failed raw escape for \(prefix)")
            let paddedEscaped = PayrollExportService.csvEscape("  \(prefix)1+1", guardFormula: true)
            XCTAssertTrue(paddedEscaped.hasPrefix("\"'  \(prefix)"), "Failed trimmed escape for \(prefix)")
            let newlinePaddedEscaped = PayrollExportService.csvEscape("\n\(prefix)1+1", guardFormula: true)
            XCTAssertTrue(newlinePaddedEscaped.hasPrefix("\"'\n\(prefix)"), "Failed newline-padded escape for \(prefix)")
        }

        let multiNewlineFormula = PayrollExportService.csvEscape("\r\n-SUM(A1:A2)", guardFormula: true)
        XCTAssertTrue(multiNewlineFormula.hasPrefix("\"'\r\n-SUM"))
    }

    @MainActor
    func testJSONBackupRoundTripDeduplicationAcrossIsolatedContainers() throws {
        let schema = Schema([JobProfile.self, WorkShift.self, BreakInterval.self])
        let config1 = ModelConfiguration("workhours-export-1-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container1 = try ModelContainer(for: schema, configurations: [config1])
        let context1 = container1.mainContext

        let job = JobProfile(
            name: "Logistics Driver",
            employerName: "Pacific Freight",
            hourlyRate: 31.5,
            dailyExpenseStipend: 20.0,
            payPeriodFrequency: .weekly,
            payPeriodStartWeekday: .thursday
        )
        context1.insert(job)

        let start = Date(timeIntervalSince1970: 1_796_900_000)
        let shift = WorkShift(
            jobID: job.id,
            clockInAt: start,
            clockOutAt: start.addingTimeInterval(32_400),
            isCompleted: true,
            tipsAmount: 15.0,
            notes: "Route 101 delivery",
            job: job
        )
        context1.insert(shift)

        let br = BreakInterval(
            shiftID: shift.id,
            startedAt: start.addingTimeInterval(14_400),
            endedAt: start.addingTimeInterval(16_200),
            isPaid: false,
            label: "Lunch",
            shift: shift
        )
        context1.insert(br)
        shift.breaks = [br]
        job.shifts = [shift]
        try context1.save()

        let jsonData = try PayrollExportService.makeJSONData(jobs: [job], shifts: [shift])
        let decoded = try PayrollExportService.decodeJSONBackup(jsonData)
        XCTAssertEqual(decoded.jobs.count, 1)
        XCTAssertEqual(decoded.shifts.count, 1)
        XCTAssertEqual(decoded.shifts.first?.breaks.count, 1)

        // Restore into same context skips duplicates
        let sameResult = PayrollExportService.restore(decoded, into: context1)
        XCTAssertEqual(sameResult.jobsInserted, 0)
        XCTAssertEqual(sameResult.shiftsInserted, 0)
        XCTAssertEqual(sameResult.breaksInserted, 0)

        // Restore into a second isolated container inserts everything cleanly
        let config2 = ModelConfiguration("workhours-export-2-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container2 = try ModelContainer(for: schema, configurations: [config2])
        let freshResult = PayrollExportService.restore(decoded, into: container2.mainContext)
        XCTAssertEqual(freshResult.jobsInserted, 1)
        XCTAssertEqual(freshResult.shiftsInserted, 1)
        XCTAssertEqual(freshResult.breaksInserted, 1)
    }

    func testInvalidJSONThrowsFormatError() {
        let badData = Data("{\"invalid\": true}".utf8)
        XCTAssertThrowsError(try PayrollExportService.decodeJSONBackup(badData)) { error in
            XCTAssertTrue(error is PayrollExportError)
        }
    }

    @MainActor
    func testTimesheetPDFGenerationProducesValidPDF() throws {
        let schema = Schema([JobProfile.self, WorkShift.self, BreakInterval.self])
        let config = ModelConfiguration("workhours-pdf-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let inserted = DemoDataSeeder.seedIfNeeded(into: context, locale: Locale(identifier: "en_US"))
        XCTAssertGreaterThan(inserted, 0)

        let jobs = try context.fetch(FetchDescriptor<JobProfile>())
        let job = try XCTUnwrap(jobs.first)
        let shifts = try context.fetch(FetchDescriptor<WorkShift>()).filter { ($0.job?.id ?? $0.jobID) == job.id }
        let summary = PayrollCalculator.calculatePayroll(
            shifts: shifts.map(PayrollShiftInput.init(from:)),
            job: PayrollJobConfig(from: job)
        )

        let pdfData = PayrollExportService.makeTimesheetPDFData(
            job: job,
            shifts: shifts,
            summary: summary,
            periodTitle: "Current Pay Period",
            locale: Locale(identifier: "en_US")
        )

        XCTAssertGreaterThan(pdfData.count, 1_500)
        XCTAssertEqual(String(data: pdfData.prefix(5), encoding: .ascii), "%PDF-")

        let document = try XCTUnwrap(PDFDocument(data: pdfData))
        XCTAssertGreaterThanOrEqual(document.pageCount, 1)
        XCTAssertTrue((document.string ?? "").contains("ShiftLedger"))
    }
}
