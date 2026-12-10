import Foundation

public enum WHOGrowthMetric: String, CaseIterable, Hashable, Identifiable, Sendable {
    case weightKg
    case lengthCm
    case headCircumferenceCm

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .weightKg: return L10n.tr("Weight", locale: locale)
        case .lengthCm: return L10n.tr("Length", locale: locale)
        case .headCircumferenceCm: return L10n.tr("Head Circumference", locale: locale)
        }
    }
}

public struct WHOLMSPoint: Hashable, Sendable {
    public let month: Double
    public let l: Double
    public let m: Double
    public let s: Double

    public init(month: Double, l: Double, m: Double, s: Double) {
        self.month = month
        self.l = l
        self.m = m
        self.s = s
    }
}

public struct WHOPercentileBandPoint: Identifiable, Hashable, Sendable {
    public var id: Double { month }
    public let month: Double
    public let p3: Double
    public let p15: Double
    public let p50: Double
    public let p85: Double
    public let p97: Double
}

public struct DailyBabySummary: Equatable, Sendable {
    public let feedCount: Int
    public let nursingCount: Int
    public let nursingSeconds: Int
    public let bottleCount: Int
    public let bottleML: Double
    public let solidCount: Int
    public let totalSleepSeconds: Int
    public let napSeconds: Int
    public let nightSleepSeconds: Int
    public let wetDiaperCount: Int
    public let dirtyDiaperCount: Int
    public let mixedDiaperCount: Int
    public let pumpingCount: Int
    public let pumpingML: Double

    public var totalWetEquivalent: Int {
        wetDiaperCount + mixedDiaperCount
    }

    public var totalDirtyEquivalent: Int {
        dirtyDiaperCount + mixedDiaperCount
    }

    public var totalDiaperCount: Int {
        wetDiaperCount + dirtyDiaperCount + mixedDiaperCount
    }
}

/// Evidence-based WHO 0-24m Child Growth Standards LMS percentile calculator & AAP wake-window advisor.
public enum WHOGrowthCalculator {
    // MARK: - Age-Aware Wake Windows (AAP / Pediatric Sleep Guidelines)

    public static func wakeWindowMinutes(ageDays: Int) -> (min: Int, max: Int) {
        let days = max(0, ageDays)
        switch days {
        case 0..<28:
            return (45, 60)
        case 28..<60:
            return (60, 90)
        case 60..<120:
            return (75, 120)
        case 120..<180:
            return (120, 150)
        case 180..<270:
            return (150, 210)
        case 270..<365:
            return (180, 240)
        default:
            return (210, 300)
        }
    }

    public static func expectedDailyDiapers(ageDays: Int) -> (minWet: Int, minDirty: Int) {
        let days = max(0, ageDays)
        switch days {
        case 0:
            return (1, 1)
        case 1:
            return (2, 1)
        case 2:
            return (3, 2)
        case 3:
            return (4, 3)
        case 4..<30:
            return (6, 3)
        default:
            return (5, 1)
        }
    }

    public static func dailySummary(
        feedings: [FeedingLog],
        sleeps: [SleepSession],
        diapers: [DiaperLog],
        pumpings: [PumpingLog],
        on day: Date = Date(),
        calendar: Calendar = .current
    ) -> DailyBabySummary {
        let dayStart = calendar.startOfDay(for: day)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)

        let dayFeedings = feedings.filter { $0.timestamp >= dayStart && $0.timestamp < dayEnd }
        let dayDiapers = diapers.filter { $0.timestamp >= dayStart && $0.timestamp < dayEnd }
        let dayPumpings = pumpings.filter { $0.timestamp >= dayStart && $0.timestamp < dayEnd }

        var nursingCount = 0
        var nursingSeconds = 0
        var bottleCount = 0
        var bottleML = 0.0
        var solidCount = 0

        for item in dayFeedings {
            switch item.feedingType {
            case .nursing:
                nursingCount += 1
                nursingSeconds += item.totalNursingSeconds
            case .bottle:
                bottleCount += 1
                bottleML += item.amountML
            case .solid:
                solidCount += 1
            }
        }

        var napSeconds = 0
        var nightSleepSeconds = 0
        for session in sleeps {
            let overlapStart = max(session.startedAt, dayStart)
            let overlapEnd = min(session.endedAt, dayEnd)
            let overlapWall = max(0.0, overlapEnd.timeIntervalSince(overlapStart))
            guard overlapWall > 0 else { continue }
            let totalWall = session.endedAt.timeIntervalSince(session.startedAt)
            let overlapSeconds: Int
            if totalWall > 0 {
                let ratio = min(1.0, overlapWall / totalWall)
                overlapSeconds = Int((Double(session.effectiveDurationSeconds) * ratio).rounded())
            } else {
                overlapSeconds = session.effectiveDurationSeconds
            }
            guard overlapSeconds > 0 else { continue }
            switch session.sleepType {
            case .nap:
                napSeconds += overlapSeconds
            case .night:
                nightSleepSeconds += overlapSeconds
            }
        }

        let wetCount = dayDiapers.filter { $0.kind == .wet }.count
        let dirtyCount = dayDiapers.filter { $0.kind == .dirty }.count
        let mixedCount = dayDiapers.filter { $0.kind == .mixed }.count
        let totalPumpingML = dayPumpings.reduce(0.0) { $0 + $1.totalAmountML }

        return DailyBabySummary(
            feedCount: dayFeedings.count,
            nursingCount: nursingCount,
            nursingSeconds: nursingSeconds,
            bottleCount: bottleCount,
            bottleML: bottleML,
            solidCount: solidCount,
            totalSleepSeconds: napSeconds + nightSleepSeconds,
            napSeconds: napSeconds,
            nightSleepSeconds: nightSleepSeconds,
            wetDiaperCount: wetCount,
            dirtyDiaperCount: dirtyCount,
            mixedDiaperCount: mixedCount,
            pumpingCount: dayPumpings.count,
            pumpingML: totalPumpingML
        )
    }

    // MARK: - WHO LMS Reference Tables (0-24 Months)

    private static let boyWeightLMS: [WHOLMSPoint] = [
        WHOLMSPoint(month: 0, l: 0.3487, m: 3.3464, s: 0.14602),
        WHOLMSPoint(month: 1, l: 0.2297, m: 4.4709, s: 0.13395),
        WHOLMSPoint(month: 2, l: 0.1970, m: 5.5675, s: 0.12385),
        WHOLMSPoint(month: 3, l: 0.1738, m: 6.3762, s: 0.11727),
        WHOLMSPoint(month: 4, l: 0.1553, m: 7.0023, s: 0.11316),
        WHOLMSPoint(month: 5, l: 0.1395, m: 7.5105, s: 0.11080),
        WHOLMSPoint(month: 6, l: 0.1257, m: 7.9340, s: 0.10958),
        WHOLMSPoint(month: 9, l: 0.0910, m: 8.9001, s: 0.10881),
        WHOLMSPoint(month: 12, l: 0.0568, m: 9.6479, s: 0.10958),
        WHOLMSPoint(month: 15, l: 0.0235, m: 10.3108, s: 0.11082),
        WHOLMSPoint(month: 18, l: -0.0085, m: 10.9410, s: 0.11218),
        WHOLMSPoint(month: 24, l: -0.0680, m: 12.1515, s: 0.11499)
    ]

    private static let girlWeightLMS: [WHOLMSPoint] = [
        WHOLMSPoint(month: 0, l: 0.3809, m: 3.2322, s: 0.14171),
        WHOLMSPoint(month: 1, l: 0.1714, m: 4.1873, s: 0.13724),
        WHOLMSPoint(month: 2, l: 0.0962, m: 5.1282, s: 0.13000),
        WHOLMSPoint(month: 3, l: 0.0402, m: 5.8458, s: 0.12619),
        WHOLMSPoint(month: 4, l: -0.0050, m: 6.4237, s: 0.12402),
        WHOLMSPoint(month: 5, l: -0.0430, m: 6.8985, s: 0.12274),
        WHOLMSPoint(month: 6, l: -0.0756, m: 7.2970, s: 0.12204),
        WHOLMSPoint(month: 9, l: -0.1507, m: 8.2254, s: 0.12117),
        WHOLMSPoint(month: 12, l: -0.2036, m: 8.9481, s: 0.12055),
        WHOLMSPoint(month: 15, l: -0.2407, m: 9.5998, s: 0.12007),
        WHOLMSPoint(month: 18, l: -0.2662, m: 10.2300, s: 0.11970),
        WHOLMSPoint(month: 24, l: -0.2966, m: 11.4775, s: 0.11926)
    ]

    private static let boyLengthLMS: [WHOLMSPoint] = [
        WHOLMSPoint(month: 0, l: 1.0, m: 49.8842, s: 0.03795),
        WHOLMSPoint(month: 1, l: 1.0, m: 54.7244, s: 0.03557),
        WHOLMSPoint(month: 2, l: 1.0, m: 58.4249, s: 0.03424),
        WHOLMSPoint(month: 3, l: 1.0, m: 61.4292, s: 0.03328),
        WHOLMSPoint(month: 4, l: 1.0, m: 63.8860, s: 0.03257),
        WHOLMSPoint(month: 5, l: 1.0, m: 65.9026, s: 0.03204),
        WHOLMSPoint(month: 6, l: 1.0, m: 67.6236, s: 0.03165),
        WHOLMSPoint(month: 9, l: 1.0, m: 72.0058, s: 0.03117),
        WHOLMSPoint(month: 12, l: 1.0, m: 75.7488, s: 0.03130),
        WHOLMSPoint(month: 15, l: 1.0, m: 79.1458, s: 0.03177),
        WHOLMSPoint(month: 18, l: 1.0, m: 82.2587, s: 0.03240),
        WHOLMSPoint(month: 24, l: 1.0, m: 87.8161, s: 0.03379)
    ]

    private static let girlLengthLMS: [WHOLMSPoint] = [
        WHOLMSPoint(month: 0, l: 1.0, m: 49.1477, s: 0.03790),
        WHOLMSPoint(month: 1, l: 1.0, m: 53.6872, s: 0.03640),
        WHOLMSPoint(month: 2, l: 1.0, m: 57.0673, s: 0.03568),
        WHOLMSPoint(month: 3, l: 1.0, m: 59.8029, s: 0.03520),
        WHOLMSPoint(month: 4, l: 1.0, m: 62.0899, s: 0.03486),
        WHOLMSPoint(month: 5, l: 1.0, m: 64.0301, s: 0.03463),
        WHOLMSPoint(month: 6, l: 1.0, m: 65.7311, s: 0.03448),
        WHOLMSPoint(month: 9, l: 1.0, m: 70.1435, s: 0.03435),
        WHOLMSPoint(month: 12, l: 1.0, m: 74.0150, s: 0.03445),
        WHOLMSPoint(month: 15, l: 1.0, m: 77.5234, s: 0.03469),
        WHOLMSPoint(month: 18, l: 1.0, m: 80.7079, s: 0.03503),
        WHOLMSPoint(month: 24, l: 1.0, m: 86.4153, s: 0.03582)
    ]

    private static let boyHeadLMS: [WHOLMSPoint] = [
        WHOLMSPoint(month: 0, l: 1.0, m: 34.4618, s: 0.03686),
        WHOLMSPoint(month: 1, l: 1.0, m: 37.2759, s: 0.03133),
        WHOLMSPoint(month: 2, l: 1.0, m: 39.1285, s: 0.02997),
        WHOLMSPoint(month: 3, l: 1.0, m: 40.5135, s: 0.02916),
        WHOLMSPoint(month: 4, l: 1.0, m: 41.6311, s: 0.02863),
        WHOLMSPoint(month: 5, l: 1.0, m: 42.5576, s: 0.02827),
        WHOLMSPoint(month: 6, l: 1.0, m: 43.3306, s: 0.02803),
        WHOLMSPoint(month: 9, l: 1.0, m: 45.0040, s: 0.02776),
        WHOLMSPoint(month: 12, l: 1.0, m: 46.0715, s: 0.02784),
        WHOLMSPoint(month: 15, l: 1.0, m: 46.8141, s: 0.02807),
        WHOLMSPoint(month: 18, l: 1.0, m: 47.3626, s: 0.02837),
        WHOLMSPoint(month: 24, l: 1.0, m: 48.2683, s: 0.02906)
    ]

    private static let girlHeadLMS: [WHOLMSPoint] = [
        WHOLMSPoint(month: 0, l: 1.0, m: 33.8787, s: 0.03496),
        WHOLMSPoint(month: 1, l: 1.0, m: 36.5463, s: 0.03116),
        WHOLMSPoint(month: 2, l: 1.0, m: 38.2521, s: 0.03018),
        WHOLMSPoint(month: 3, l: 1.0, m: 39.5328, s: 0.02967),
        WHOLMSPoint(month: 4, l: 1.0, m: 40.5817, s: 0.02935),
        WHOLMSPoint(month: 5, l: 1.0, m: 41.4547, s: 0.02914),
        WHOLMSPoint(month: 6, l: 1.0, m: 42.1899, s: 0.02900),
        WHOLMSPoint(month: 9, l: 1.0, m: 43.8206, s: 0.02875),
        WHOLMSPoint(month: 12, l: 1.0, m: 44.8986, s: 0.02863),
        WHOLMSPoint(month: 15, l: 1.0, m: 45.6540, s: 0.02858),
        WHOLMSPoint(month: 18, l: 1.0, m: 46.2330, s: 0.02857),
        WHOLMSPoint(month: 24, l: 1.0, m: 47.1772, s: 0.02864)
    ]

    public static func interpolatedLMS(
        for metric: WHOGrowthMetric,
        sex: BabySex,
        ageMonths: Double
    ) -> WHOLMSPoint {
        let clampedMonth = min(24.0, max(0.0, ageMonths))

        switch sex {
        case .boy:
            return interpolateTable(table(for: metric, sex: .boy), atMonth: clampedMonth)
        case .girl:
            return interpolateTable(table(for: metric, sex: .girl), atMonth: clampedMonth)
        case .unspecified:
            let boy = interpolateTable(table(for: metric, sex: .boy), atMonth: clampedMonth)
            let girl = interpolateTable(table(for: metric, sex: .girl), atMonth: clampedMonth)
            return WHOLMSPoint(
                month: clampedMonth,
                l: (boy.l + girl.l) * 0.5,
                m: (boy.m + girl.m) * 0.5,
                s: (boy.s + girl.s) * 0.5
            )
        }
    }

    public static func zScore(
        value: Double,
        metric: WHOGrowthMetric,
        sex: BabySex,
        ageMonths: Double
    ) -> Double {
        let safeValue = max(0.01, value)
        let lms = interpolatedLMS(for: metric, sex: sex, ageMonths: ageMonths)
        if abs(lms.l) < 1e-5 {
            return log(safeValue / lms.m) / lms.s
        }
        return (pow(safeValue / lms.m, lms.l) - 1.0) / (lms.l * lms.s)
    }

    public static func percentile(
        value: Double,
        metric: WHOGrowthMetric,
        sex: BabySex,
        ageMonths: Double
    ) -> Double {
        let z = zScore(value: value, metric: metric, sex: sex, ageMonths: ageMonths)
        let p = normalCDF(z) * 100.0
        return min(99.9, max(0.1, (p * 10.0).rounded() / 10.0))
    }

    public static func valueForZScore(
        z: Double,
        metric: WHOGrowthMetric,
        sex: BabySex,
        ageMonths: Double
    ) -> Double {
        let lms = interpolatedLMS(for: metric, sex: sex, ageMonths: ageMonths)
        if abs(lms.l) < 1e-5 {
            return lms.m * exp(lms.s * z)
        }
        let inner = max(0.01, 1.0 + lms.l * lms.s * z)
        return lms.m * pow(inner, 1.0 / lms.l)
    }

    public static func percentileCurve(
        metric: WHOGrowthMetric,
        sex: BabySex,
        maxMonths: Double = 12.0
    ) -> [WHOPercentileBandPoint] {
        let ceiling = min(24, max(3, Int(ceil(maxMonths))))
        return (0...ceiling).map { monthInt in
            let month = Double(monthInt)
            return WHOPercentileBandPoint(
                month: month,
                p3: valueForZScore(z: -1.88079, metric: metric, sex: sex, ageMonths: month),
                p15: valueForZScore(z: -1.03643, metric: metric, sex: sex, ageMonths: month),
                p50: valueForZScore(z: 0.0, metric: metric, sex: sex, ageMonths: month),
                p85: valueForZScore(z: 1.03643, metric: metric, sex: sex, ageMonths: month),
                p97: valueForZScore(z: 1.88079, metric: metric, sex: sex, ageMonths: month)
            )
        }
    }

    private static func table(for metric: WHOGrowthMetric, sex: BabySex) -> [WHOLMSPoint] {
        switch (metric, sex) {
        case (.weightKg, .boy): return boyWeightLMS
        case (.weightKg, _): return girlWeightLMS
        case (.lengthCm, .boy): return boyLengthLMS
        case (.lengthCm, _): return girlLengthLMS
        case (.headCircumferenceCm, .boy): return boyHeadLMS
        case (.headCircumferenceCm, _): return girlHeadLMS
        }
    }

    private static func interpolateTable(_ table: [WHOLMSPoint], atMonth month: Double) -> WHOLMSPoint {
        guard let first = table.first, let last = table.last else {
            return WHOLMSPoint(month: month, l: 1, m: 1, s: 0.1)
        }
        if month <= first.month { return first }
        if month >= last.month { return last }

        for index in 0..<(table.count - 1) {
            let low = table[index]
            let high = table[index + 1]
            if month >= low.month && month <= high.month {
                let span = max(1e-6, high.month - low.month)
                let t = (month - low.month) / span
                return WHOLMSPoint(
                    month: month,
                    l: low.l + (high.l - low.l) * t,
                    m: low.m + (high.m - low.m) * t,
                    s: low.s + (high.s - low.s) * t
                )
            }
        }
        return last
    }

    /// Standard Normal CDF via Abramowitz & Stegun 7.1.26 rational approximation (max error < 1.5e-7).
    private static func normalCDF(_ x: Double) -> Double {
        let sign = x < 0 ? -1.0 : 1.0
        let absX = abs(x) / sqrt(2.0)
        let t = 1.0 / (1.0 + 0.3275911 * absX)
        let y = 1.0 - (((((1.061405429 * t - 1.453152027) * t + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t) * exp(-absX * absX)
        return 0.5 * (1.0 + sign * y)
    }
}
