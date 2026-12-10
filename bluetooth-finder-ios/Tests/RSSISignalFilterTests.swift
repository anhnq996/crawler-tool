import XCTest
@testable import BluetoothFinder

final class RSSISignalFilterTests: XCTestCase {
    func testInvalidOutlierReadingsAreRejected() {
        XCTAssertFalse(RSSISignalFilter.isValidRSSI(127))
        XCTAssertFalse(RSSISignalFilter.isValidRSSI(15))
        XCTAssertFalse(RSSISignalFilter.isValidRSSI(-135))
        XCTAssertTrue(RSSISignalFilter.isValidRSSI(-59))
        XCTAssertTrue(RSSISignalFilter.isValidRSSI(-95))
        XCTAssertTrue(RSSISignalFilter.isValidRSSI(0))

        // Invalid initial reading returns nil
        XCTAssertNil(RSSISignalFilter.kalmanStep(previous: nil, rawRSSI: 127))

        // Valid baseline followed by 127 preserves prior smoothed estimate unchanged
        let initial = RSSISignalFilter.kalmanStep(previous: nil, rawRSSI: -62)
        XCTAssertNotNil(initial)
        let afterOutlier = RSSISignalFilter.kalmanStep(previous: initial, rawRSSI: 127)
        XCTAssertEqual(afterOutlier?.estimate, initial?.estimate)
        XCTAssertEqual(afterOutlier?.sampleCount, 1)
    }

    func testKalmanSmoothingReducesSingleSpike() {
        var state = RSSISignalFilter.kalmanStep(previous: nil, rawRSSI: -60)
        state = RSSISignalFilter.kalmanStep(previous: state, rawRSSI: -61)
        state = RSSISignalFilter.kalmanStep(previous: state, rawRSSI: -59)
        let beforeSpike = state?.estimate ?? -60.0

        let afterSpike = RSSISignalFilter.kalmanStep(previous: state, rawRSSI: -92)
        XCTAssertNotNil(afterSpike)
        if let est = afterSpike?.estimate {
            XCTAssertGreaterThan(est, -72.0)
            XCTAssertLessThan(est, beforeSpike)
        }
    }

    func testLogDistancePathLossAndZoneMapping() {
        // At calibrated TX power (-59 dBm), estimated distance is ~1.0 meter
        let oneMeter = RSSISignalFilter.estimateDistanceMeters(filteredRSSI: -59.0, txPower: -59)
        XCTAssertEqual(oneMeter, 1.0, accuracy: 0.05)

        let feet = RSSISignalFilter.metersToFeet(1.0)
        XCTAssertEqual(feet, 3.28084, accuracy: 0.01)

        XCTAssertEqual(RSSISignalFilter.zone(forScore: 15), .cold)
        XCTAssertEqual(RSSISignalFilter.zone(forScore: 45), .warm)
        XCTAssertEqual(RSSISignalFilter.zone(forScore: 75), .hot)
        XCTAssertEqual(RSSISignalFilter.zone(forScore: 95), .found)
    }

    func testSlidingWindowTrendDetection() {
        let now = Date()
        let closerSamples = (0..<8).map { idx in
            RSSISample(
                timestamp: now.addingTimeInterval(Double(idx)),
                rawRSSI: -80 + idx * 3,
                filteredRSSI: Double(-80 + idx * 3)
            )
        }
        XCTAssertEqual(RSSISignalFilter.computeTrend(samples: closerSamples), .gettingCloser)

        let awaySamples = (0..<8).map { idx in
            RSSISample(
                timestamp: now.addingTimeInterval(Double(idx)),
                rawRSSI: -50 - idx * 3,
                filteredRSSI: Double(-50 - idx * 3)
            )
        }
        XCTAssertEqual(RSSISignalFilter.computeTrend(samples: awaySamples), .movingAway)

        let steadySamples = (0..<8).map { idx in
            RSSISample(
                timestamp: now.addingTimeInterval(Double(idx)),
                rawRSSI: -65,
                filteredRSSI: -65.0
            )
        }
        XCTAssertEqual(RSSISignalFilter.computeTrend(samples: steadySamples), .steady)
    }
}
