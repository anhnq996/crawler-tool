import XCTest
@testable import BloodPressureTracker

final class BPReadingParserTests: XCTestCase {
    func testSlashNotationWithPulse() {
        let result = BPReadingParser.parse(lines: ["BP Reading", "128 / 82 mmHg", "Pulse 72 bpm"])
        XCTAssertEqual(result.systolic, 128)
        XCTAssertEqual(result.diastolic, 82)
        XCTAssertEqual(result.pulse, 72)
        XCTAssertTrue(result.isPhysiologicallyValid)
        XCTAssertGreaterThanOrEqual(result.confidence, 0.90)
        XCTAssertTrue(result.needsConfirmation)
    }

    func testLabeledOmronMonitorDisplayEnglish() {
        let lines = [
            "OMRON HEM-7120",
            "SYS mmHg",
            "134",
            "DIA mmHg",
            "86",
            "PUL /min",
            "71"
        ]
        let result = BPReadingParser.parse(lines: lines)
        XCTAssertEqual(result.systolic, 134)
        XCTAssertEqual(result.diastolic, 86)
        XCTAssertEqual(result.pulse, 71)
        XCTAssertTrue(result.isPhysiologicallyValid)
        XCTAssertTrue(result.warnings.isEmpty)
    }

    func testLabeledVietnameseBloodPressureDisplay() {
        let lines = [
            "Tâm thu: 138",
            "Tâm trương: 88",
            "Nhịp tim: 76 bpm"
        ]
        let result = BPReadingParser.parse(lines: lines)
        XCTAssertEqual(result.systolic, 138)
        XCTAssertEqual(result.diastolic, 88)
        XCTAssertEqual(result.pulse, 76)
        XCTAssertTrue(result.isPhysiologicallyValid)
    }

    func testStackedUnlabeledLCDStripsDatesTimesAndModelNoise() {
        let lines = [
            "BP7450",
            "12/10/2026 08:30 AM",
            "MEM 14",
            "126",
            "81",
            "68"
        ]
        let result = BPReadingParser.parse(lines: lines)
        XCTAssertEqual(result.systolic, 126)
        XCTAssertEqual(result.diastolic, 81)
        XCTAssertEqual(result.pulse, 68)
        XCTAssertTrue(result.isPhysiologicallyValid)
    }

    func testSevenSegmentOCRDigitCorrection() {
        let lines = ["12O", "8O", "7l"]
        let result = BPReadingParser.parse(lines: lines)
        XCTAssertEqual(result.systolic, 120)
        XCTAssertEqual(result.diastolic, 80)
        XCTAssertEqual(result.pulse, 71)
        XCTAssertTrue(result.isPhysiologicallyValid)
    }

    func testMergedBPLabelsAndSevenSegmentSlashPairs() {
        let merged = BPReadingParser.parse(lines: ["HEM-7120", "SYS128", "DIA82", "PUL72"])
        XCTAssertEqual(merged.systolic, 128)
        XCTAssertEqual(merged.diastolic, 82)
        XCTAssertEqual(merged.pulse, 72)
        XCTAssertTrue(merged.isPhysiologicallyValid)

        let mergedHR = BPReadingParser.parse(lines: ["SYS:134", "DIA=86", "HR68"])
        XCTAssertEqual(mergedHR.systolic, 134)
        XCTAssertEqual(mergedHR.diastolic, 86)
        XCTAssertEqual(mergedHR.pulse, 68)
        XCTAssertTrue(mergedHR.isPhysiologicallyValid)

        let slashSevenSeg = BPReadingParser.parse(lines: ["12O/8O", "Pulse 7l"])
        XCTAssertEqual(slashSevenSeg.systolic, 120)
        XCTAssertEqual(slashSevenSeg.diastolic, 80)
        XCTAssertEqual(slashSevenSeg.pulse, 71)
        XCTAssertTrue(slashSevenSeg.isPhysiologicallyValid)
    }

    func testAmbiguousDiastolicVsPulseEmitsVerificationWarning() {
        // Unlabeled 3-line stack where bottom pulse (86) > middle diastolic (74)
        let lines = ["126", "74", "86"]
        let result = BPReadingParser.parse(lines: lines)
        XCTAssertEqual(result.systolic, 126)
        XCTAssertEqual(result.diastolic, 74)
        XCTAssertEqual(result.pulse, 86)
        XCTAssertFalse(result.warnings.isEmpty)
        XCTAssertTrue(result.needsConfirmation)
    }

    func testInvalidInvertedLabeledValuesAreNeverSilentlySwapped() {
        let lines = ["SYS 78", "DIA 124", "PUL 70"]
        let result = BPReadingParser.parse(lines: lines)
        XCTAssertNil(result.systolic)
        XCTAssertNil(result.diastolic)
        XCTAssertFalse(result.isPhysiologicallyValid)
        XCTAssertFalse(result.warnings.isEmpty)
    }

    func testObservationSpatialSortingTopToBottom() {
        // Vision bottom-left origin: highest midY is top of screen (SYS)
        let observations = [
            RecognizedTextObservation(text: "69", midY: 0.20, minX: 0.4, height: 0.12),
            RecognizedTextObservation(text: "122", midY: 0.80, minX: 0.4, height: 0.15),
            RecognizedTextObservation(text: "79", midY: 0.50, minX: 0.4, height: 0.15)
        ]
        let result = BPReadingParser.parse(observations: observations)
        XCTAssertEqual(result.systolic, 122)
        XCTAssertEqual(result.diastolic, 79)
        XCTAssertEqual(result.pulse, 69)
        XCTAssertTrue(result.isPhysiologicallyValid)
    }

    func testEmptyOrGarbageLinesFailGracefully() {
        let empty = BPReadingParser.parse(lines: [])
        XCTAssertFalse(empty.hasCompleteBP)
        XCTAssertEqual(empty.confidence, 0.0)

        let noise = BPReadingParser.parse(lines: ["OMRON", "OK", "12/10/2026", "08:45"])
        XCTAssertFalse(noise.hasCompleteBP)
        XCTAssertFalse(noise.warnings.isEmpty)
    }
}
