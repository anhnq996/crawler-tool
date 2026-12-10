import XCTest
@testable import DecibelMeter

final class AcousticDSPTests: XCTestCase {
    func testRMSAndDBFSConversions() {
        XCTAssertEqual(AcousticDSP.rms(of: []), 0.0, accuracy: 1e-6)
        XCTAssertEqual(AcousticDSP.rms(of: [0, 0, 0, 0]), 0.0, accuracy: 1e-6)
        XCTAssertEqual(AcousticDSP.rms(of: [1, -1, 1, -1]), 1.0, accuracy: 1e-5)

        // Sine wave of amplitude 0.2 has RMS = 0.2 / sqrt(2)
        let sampleRate = 48_000.0
        let amplitude: Float = 0.2
        let sine = (0..<4_800).map { idx in
            amplitude * sinf(Float(2.0 * Double.pi * 1_000.0 * Double(idx) / sampleRate))
        }
        let expectedRMS = Double(amplitude) / sqrt(2.0)
        XCTAssertEqual(AcousticDSP.rms(of: sine), expectedRMS, accuracy: 1e-3)

        XCTAssertEqual(AcousticDSP.dBFS(fromRMS: 1.0), 0.0, accuracy: 1e-4)
        XCTAssertEqual(AcousticDSP.dBFS(fromRMS: 0.1), -20.0, accuracy: 1e-3)
        XCTAssertEqual(AcousticDSP.dBFS(fromRMS: 0.0), -100.0, accuracy: 1e-4)
    }

    func testCalibratedSPLAndUserOffsetClamping() {
        XCTAssertEqual(
            AcousticDSP.calibratedSPL(dBFS: -40.0, referenceOffsetDB: 100.0, userOffsetDB: 0.0),
            60.0,
            accuracy: 1e-4
        )
        XCTAssertEqual(
            AcousticDSP.calibratedSPL(dBFS: -40.0, referenceOffsetDB: 100.0, userOffsetDB: 5.5),
            65.5,
            accuracy: 1e-4
        )
        XCTAssertEqual(
            AcousticDSP.calibratedSPL(dBFS: -95.0, referenceOffsetDB: 100.0, userOffsetDB: 0.0),
            AppConstants.minDisplayDB,
            accuracy: 1e-4
        )
        XCTAssertEqual(
            AcousticDSP.calibratedSPL(dBFS: 0.0, referenceOffsetDB: 100.0, userOffsetDB: 40.0),
            AppConstants.maxDisplayDB,
            accuracy: 1e-4
        )
    }

    func testFrequencyWeightingCurvesIEC61672() {
        // 1 kHz reference point is ~0.0 dB across A, C, and Z
        XCTAssertEqual(AcousticDSP.weightingGainDB(atFrequencyHz: 1_000.0, weighting: .aWeighted), 0.0, accuracy: 0.1)
        XCTAssertEqual(AcousticDSP.weightingGainDB(atFrequencyHz: 1_000.0, weighting: .cWeighted), 0.0, accuracy: 0.1)
        XCTAssertEqual(AcousticDSP.weightingGainDB(atFrequencyHz: 1_000.0, weighting: .zWeighted), 0.0, accuracy: 1e-6)

        // At 100 Hz, A-weighting attenuates ~ -19.1 dB while C-weighting is near -0.3 dB
        let gainA100 = AcousticDSP.weightingGainDB(atFrequencyHz: 100.0, weighting: .aWeighted)
        let gainC100 = AcousticDSP.weightingGainDB(atFrequencyHz: 100.0, weighting: .cWeighted)
        XCTAssertEqual(gainA100, -19.1, accuracy: 0.4)
        XCTAssertEqual(gainC100, -0.3, accuracy: 0.3)
        XCTAssertEqual(AcousticDSP.weightingGainDB(atFrequencyHz: 100.0, weighting: .zWeighted), 0.0, accuracy: 1e-6)
    }

    func testLAeqLogarithmicAveragingAndTimeSmoothing() {
        XCTAssertEqual(AcousticDSP.laeq(fromSamples: []), 0.0, accuracy: 1e-6)
        XCTAssertEqual(AcousticDSP.laeq(fromSamples: [70.0, 70.0, 70.0]), 70.0, accuracy: 1e-4)

        // Energy average of 80 dB and 83 dB: 10 * log10((10^8 + 10^8.3)/2) ≈ 81.75 dB
        let expected = 10.0 * log10((pow(10.0, 8.0) + pow(10.0, 8.3)) / 2.0)
        XCTAssertEqual(AcousticDSP.laeq(fromSamples: [80.0, 83.0]), expected, accuracy: 1e-4)

        let fastStep = AcousticDSP.smoothedDecibel(previous: 50.0, target: 80.0, deltaTimeSeconds: 0.125, speed: .fast)
        let slowStep = AcousticDSP.smoothedDecibel(previous: 50.0, target: 80.0, deltaTimeSeconds: 0.125, speed: .slow)
        XCTAssertGreaterThan(fastStep, slowStep)
    }

    func testFFTAnalyzeFrameProducesNineBandsAndAttenuatesBassInDBA() {
        let sampleRate = 48_000.0
        let bassSamples = (0..<2_048).map { idx in
            Float(0.1 * sin(2.0 * Double.pi * 63.0 * Double(idx) / sampleRate))
        }

        let zFrame = AcousticDSP.analyzeFrame(samples: bassSamples, sampleRate: sampleRate, weighting: .zWeighted)
        let aFrame = AcousticDSP.analyzeFrame(samples: bassSamples, sampleRate: sampleRate, weighting: .aWeighted)

        XCTAssertEqual(zFrame.bandLevels.count, 9)
        XCTAssertEqual(aFrame.bandLevels.count, 9)
        XCTAssertEqual(zFrame.waveformBars.count, 28)
        XCTAssertGreaterThan(zFrame.instantaneousDB, aFrame.instantaneousDB + 15.0)
    }

    func testShortBufferAndHelpfulBenchURLs() {
        let shortFrame = AcousticDSP.analyzeFrame(samples: [0.05, -0.05, 0.05], sampleRate: 48_000.0, weighting: .cWeighted)
        XCTAssertEqual(shortFrame.bandLevels.count, 9)
        XCTAssertTrue(shortFrame.instantaneousDB.isFinite)

        let emptyFrame = AcousticDSP.analyzeFrame(samples: [], sampleRate: 48_000.0, weighting: .aWeighted)
        XCTAssertEqual(emptyFrame.instantaneousDB, AppConstants.minDisplayDB, accuracy: 1e-6)

        XCTAssertEqual(AppConstants.privacyPolicyURL.absoluteString, "https://helpfulbench.com/apps/decibellab/privacy")
        XCTAssertEqual(AppConstants.supportURL.absoluteString, "https://helpfulbench.com/apps/decibellab/support")
        XCTAssertEqual(AppConstants.appleStandardEULAURL.absoluteString, "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")
        XCTAssertEqual(AppConstants.supportEmail, "support@helpfulbench.com")
    }
}
