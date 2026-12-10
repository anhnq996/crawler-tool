import XCTest
@testable import DecibelMeter

final class NoiseDoseCalculatorTests: XCTestCase {
    func testNIOSHDoseAtCriterionAndDoublingLevels() {
        // NIOSH criterion: 85 dBA for 8 hours = 100% dose (3 dB exchange rate)
        let eightHoursAt85 = AcousticDSP.calculateNoiseDose(
            averageDB: 85.0,
            durationSeconds: 8.0 * 3_600.0,
            standard: .niosh
        )
        XCTAssertEqual(eightHoursAt85.dosePercent, 100.0, accuracy: 0.01)
        XCTAssertEqual(eightHoursAt85.allowableHoursAtAverage, 8.0, accuracy: 0.01)
        XCTAssertTrue(eightHoursAt85.isOverExposureLimit)

        // +3 dB halves allowable time: 88 dBA for 4 hours = 100% dose
        let fourHoursAt88 = AcousticDSP.calculateNoiseDose(
            averageDB: 88.0,
            durationSeconds: 4.0 * 3_600.0,
            standard: .niosh
        )
        XCTAssertEqual(fourHoursAt88.dosePercent, 100.0, accuracy: 0.01)

        // +6 dB quarters allowable time: 91 dBA for 2 hours = 100% dose
        let twoHoursAt91 = AcousticDSP.calculateNoiseDose(
            averageDB: 91.0,
            durationSeconds: 2.0 * 3_600.0,
            standard: .niosh
        )
        XCTAssertEqual(twoHoursAt91.dosePercent, 100.0, accuracy: 0.01)
    }

    func testOSHADoseAtCriterionAnd5dBExchangeRate() {
        // OSHA criterion: 90 dBA for 8 hours = 100% dose (5 dB exchange rate)
        let eightHoursAt90 = AcousticDSP.calculateNoiseDose(
            averageDB: 90.0,
            durationSeconds: 8.0 * 3_600.0,
            standard: .osha
        )
        XCTAssertEqual(eightHoursAt90.dosePercent, 100.0, accuracy: 0.01)
        XCTAssertTrue(eightHoursAt90.isOverExposureLimit)

        // +5 dB halves allowable time: 95 dBA for 4 hours = 100% dose
        let fourHoursAt95 = AcousticDSP.calculateNoiseDose(
            averageDB: 95.0,
            durationSeconds: 4.0 * 3_600.0,
            standard: .osha
        )
        XCTAssertEqual(fourHoursAt95.dosePercent, 100.0, accuracy: 0.01)
    }

    func testQuietEnvironmentYieldsZeroDoseAndAccurateZoneClassification() {
        let quietResult = AcousticDSP.calculateNoiseDose(
            averageDB: 45.0,
            durationSeconds: 8.0 * 3_600.0,
            standard: .niosh
        )
        XCTAssertEqual(quietResult.dosePercent, 0.0, accuracy: 1e-6)
        XCTAssertFalse(quietResult.isOverExposureLimit)

        XCTAssertEqual(NoiseExposureZone.from(decibels: 40.0), .quiet)
        XCTAssertEqual(NoiseExposureZone.from(decibels: 55.0), .moderate)
        XCTAssertEqual(NoiseExposureZone.from(decibels: 75.0), .loud)
        XCTAssertEqual(NoiseExposureZone.from(decibels: 88.0), .hazardous)
        XCTAssertEqual(NoiseExposureZone.from(decibels: 105.0), .extreme)
    }
}
