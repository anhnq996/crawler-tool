import Foundation

public struct RSSIFilterState: Sendable, Hashable {
    public var estimate: Double
    public var errorCovariance: Double
    public var sampleCount: Int

    public init(estimate: Double, errorCovariance: Double, sampleCount: Int) {
        self.estimate = estimate
        self.errorCovariance = errorCovariance
        self.sampleCount = sampleCount
    }
}

public enum RSSISignalFilter {
    /// CoreBluetooth reports `127` when RSSI is unavailable and occasional glitches > 0 or < -120.
    public static func isValidRSSI(_ rssi: Int) -> Bool {
        rssi >= AppConstants.rssiMinValidDBM && rssi <= AppConstants.rssiMaxValidDBM
    }

    /// 1D Kalman filter update that rejects invalid outlier readings (`127`, positive, or `< -120`).
    public static func kalmanStep(
        previous: RSSIFilterState?,
        rawRSSI: Int,
        processNoiseQ: Double = 0.08,
        measurementNoiseR: Double = 4.5
    ) -> RSSIFilterState? {
        guard isValidRSSI(rawRSSI) else {
            return previous
        }

        let measurement = Double(rawRSSI)
        guard let prev = previous else {
            return RSSIFilterState(
                estimate: measurement,
                errorCovariance: 1.0,
                sampleCount: 1
            )
        }

        let predictedCovariance = prev.errorCovariance + max(0.0001, processNoiseQ)
        let gain = predictedCovariance / (predictedCovariance + max(0.01, measurementNoiseR))
        let updatedEstimate = prev.estimate + gain * (measurement - prev.estimate)
        let updatedCovariance = (1.0 - gain) * predictedCovariance

        return RSSIFilterState(
            estimate: updatedEstimate,
            errorCovariance: updatedCovariance,
            sampleCount: prev.sampleCount + 1
        )
    }

    /// Exponential moving average fallback helper for lightweight smoothing.
    public static func emaStep(
        previous: Double?,
        rawRSSI: Int,
        alpha: Double = 0.30
    ) -> Double? {
        guard isValidRSSI(rawRSSI) else { return previous }
        let clampedAlpha = min(1.0, max(0.01, alpha))
        let measurement = Double(rawRSSI)
        guard let prev = previous else { return measurement }
        return clampedAlpha * measurement + (1.0 - clampedAlpha) * prev
    }

    /// Log-Distance Path Loss distance estimate in meters:
    /// `d = 10 ^ ((txPower - rssi) / (10 * n))`
    public static func estimateDistanceMeters(
        filteredRSSI: Double,
        txPower: Int = AppConstants.defaultTxPowerDBM,
        pathLossExponent: Double = AppConstants.pathLossExponent
    ) -> Double {
        let exponentDenominator = 10.0 * max(1.2, pathLossExponent)
        let power = (Double(txPower) - filteredRSSI) / exponentDenominator
        let rawMeters = pow(10.0, power)
        guard rawMeters.isFinite else { return 60.0 }
        return min(60.0, max(0.1, rawMeters))
    }

    public static func metersToFeet(_ meters: Double) -> Double {
        max(0.1, meters) * 3.28084
    }

    /// Maps filtered RSSI into a 0...100 proximity score relative to calibrated TX power.
    public static func proximityScore(
        filteredRSSI: Double,
        txPower: Int = AppConstants.defaultTxPowerDBM
    ) -> Double {
        let minRSSI = -98.0
        let maxRSSI = Double(max(-45, min(-30, txPower + 21)))
        let span = max(10.0, maxRSSI - minRSSI)
        let normalized = (filteredRSSI - minRSSI) / span
        let clamped = min(1.0, max(0.0, normalized))
        return clamped * 100.0
    }

    public static func zone(forScore score: Double) -> ProximityZone {
        ProximityZone.from(score: score)
    }

    /// Ordinary least-squares slope over recent filtered RSSI samples to indicate movement trend.
    public static func computeTrend(
        samples: [RSSISample],
        windowSize: Int = 10,
        deadbandDBPerSample: Double = 0.35
    ) -> TrendDirection {
        let count = min(samples.count, max(4, windowSize))
        guard samples.count >= 4, count >= 4 else { return .steady }

        let window = Array(samples.suffix(count))
        let n = Double(window.count)

        var sumX = 0.0
        var sumY = 0.0
        var sumXY = 0.0
        var sumXX = 0.0

        for (index, sample) in window.enumerated() {
            let x = Double(index)
            let y = sample.filteredRSSI
            sumX += x
            sumY += y
            sumXY += x * y
            sumXX += x * x
        }

        let denominator = (n * sumXX) - (sumX * sumX)
        guard abs(denominator) > 0.0001 else { return .steady }

        let slope = ((n * sumXY) - (sumX * sumY)) / denominator
        if slope >= deadbandDBPerSample {
            return .gettingCloser
        }
        if slope <= -deadbandDBPerSample {
            return .movingAway
        }
        return .steady
    }
}
