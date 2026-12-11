import Foundation

public struct BPAverageMetrics: Hashable, Sendable {
    public let count: Int
    public let avgSystolic: Double
    public let avgDiastolic: Double
    public let avgPulse: Double?
    public let minSystolic: Int
    public let maxSystolic: Int
    public let minDiastolic: Int
    public let maxDiastolic: Int
    public let avgPulsePressure: Double
    public let avgMAP: Double

    public var roundedSystolic: Int {
        Int(avgSystolic.rounded())
    }

    public var roundedDiastolic: Int {
        Int(avgDiastolic.rounded())
    }

    public var roundedPulse: Int? {
        avgPulse.map { Int($0.rounded()) }
    }

    public var category: BPCategory {
        BPCategory.classify(systolic: roundedSystolic, diastolic: roundedDiastolic)
    }

    public var formattedAverage: String {
        BPFormatting.formatReading(systolic: roundedSystolic, diastolic: roundedDiastolic)
    }

    public init(
        count: Int,
        avgSystolic: Double,
        avgDiastolic: Double,
        avgPulse: Double?,
        minSystolic: Int,
        maxSystolic: Int,
        minDiastolic: Int,
        maxDiastolic: Int,
        avgPulsePressure: Double,
        avgMAP: Double
    ) {
        self.count = count
        self.avgSystolic = avgSystolic
        self.avgDiastolic = avgDiastolic
        self.avgPulse = avgPulse
        self.minSystolic = minSystolic
        self.maxSystolic = maxSystolic
        self.minDiastolic = minDiastolic
        self.maxDiastolic = maxDiastolic
        self.avgPulsePressure = avgPulsePressure
        self.avgMAP = avgMAP
    }
}

public struct BPMorningEveningSplit: Hashable, Sendable {
    public let morning: BPAverageMetrics?
    public let evening: BPAverageMetrics?

    public var systolicMorningSurge: Double? {
        guard let morning, let evening else { return nil }
        return morning.avgSystolic - evening.avgSystolic
    }

    public init(morning: BPAverageMetrics?, evening: BPAverageMetrics?) {
        self.morning = morning
        self.evening = evening
    }
}

public struct BPCategoryCount: Identifiable, Hashable, Sendable {
    public var id: String { category.rawValue }
    public let category: BPCategory
    public let count: Int
    public let percentage: Double

    public init(category: BPCategory, count: Int, percentage: Double) {
        self.category = category
        self.count = count
        self.percentage = percentage
    }
}

public struct BPTrendDelta: Hashable, Sendable {
    public let systolicDelta: Double
    public let diastolicDelta: Double
    public let pulseDelta: Double?

    public var isImproving: Bool {
        systolicDelta <= -1.0 || (systolicDelta <= 0.5 && diastolicDelta <= -1.0)
    }

    public var isRising: Bool {
        systolicDelta >= 2.0 || diastolicDelta >= 2.0
    }

    public init(systolicDelta: Double, diastolicDelta: Double, pulseDelta: Double?) {
        self.systolicDelta = systolicDelta
        self.diastolicDelta = diastolicDelta
        self.pulseDelta = pulseDelta
    }
}

public struct BPDailyPoint: Identifiable, Hashable, Sendable {
    public var id: Date { date }
    public let date: Date
    public let avgSystolic: Double
    public let avgDiastolic: Double
    public let avgPulse: Double?
    public let readingCount: Int

    public var category: BPCategory {
        BPCategory.classify(
            systolic: Int(avgSystolic.rounded()),
            diastolic: Int(avgDiastolic.rounded())
        )
    }

    public init(
        date: Date,
        avgSystolic: Double,
        avgDiastolic: Double,
        avgPulse: Double?,
        readingCount: Int
    ) {
        self.date = date
        self.avgSystolic = avgSystolic
        self.avgDiastolic = avgDiastolic
        self.avgPulse = avgPulse
        self.readingCount = readingCount
    }
}

public struct BPPeriodSummary: Hashable, Sendable {
    public let range: BPTimeRange
    public let readingsCount: Int
    public let overall: BPAverageMetrics?
    public let morningEvening: BPMorningEveningSplit
    public let categoryBreakdown: [BPCategoryCount]
    public let trendDelta: BPTrendDelta?
    public let dailyPoints: [BPDailyPoint]

    public init(
        range: BPTimeRange,
        readingsCount: Int,
        overall: BPAverageMetrics?,
        morningEvening: BPMorningEveningSplit,
        categoryBreakdown: [BPCategoryCount],
        trendDelta: BPTrendDelta?,
        dailyPoints: [BPDailyPoint]
    ) {
        self.range = range
        self.readingsCount = readingsCount
        self.overall = overall
        self.morningEvening = morningEvening
        self.categoryBreakdown = categoryBreakdown
        self.trendDelta = trendDelta
        self.dailyPoints = dailyPoints
    }
}

public struct BPCuffSample: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let systolic: Int
    public let diastolic: Int
    public let pulse: Int?

    public init(
        id: UUID = UUID(),
        systolic: Int,
        diastolic: Int,
        pulse: Int? = nil
    ) {
        self.id = id
        self.systolic = systolic
        self.diastolic = diastolic
        self.pulse = pulse
    }
}

public enum BPAnalytics {
    /// Averages multiple sequential cuff readings (e.g. 2–3 AHA consecutive checks),
    /// validating physiological bounds and enforcing `systolic > diastolic`.
    public static func averageSamples(
        _ samples: [(systolic: Int, diastolic: Int, pulse: Int?)]
    ) -> (systolic: Int, diastolic: Int, pulse: Int?)? {
        let valid = samples.filter {
            BPFormatting.isValidBloodPressure(systolic: $0.systolic, diastolic: $0.diastolic)
        }
        guard !valid.isEmpty else { return nil }

        let count = Double(valid.count)
        let avgSys = Int((Double(valid.reduce(0) { $0 + $1.systolic }) / count).rounded())
        let avgDia = Int((Double(valid.reduce(0) { $0 + $1.diastolic }) / count).rounded())

        let validPulses = valid.compactMap(\.pulse).filter { BPFormatting.isValidPulse($0) }
        let avgPulse: Int? = validPulses.isEmpty
            ? nil
            : Int((Double(validPulses.reduce(0, +)) / Double(validPulses.count)).rounded())

        let clampedSys = BPFormatting.clampSystolic(avgSys)
        var clampedDia = BPFormatting.clampDiastolic(avgDia)
        if clampedSys <= clampedDia {
            clampedDia = max(AppConstants.minDiastolic, clampedSys - 10)
        }
        return (clampedSys, clampedDia, avgPulse.map(BPFormatting.clampPulse))
    }

    public static func averageSamples(_ samples: [BPCuffSample]) -> BPCuffSample? {
        guard let result = averageSamples(samples.map { ($0.systolic, $0.diastolic, $0.pulse) }) else {
            return nil
        }
        return BPCuffSample(
            systolic: result.systolic,
            diastolic: result.diastolic,
            pulse: result.pulse
        )
    }
    public static func filter(
        readings: [BPReading],
        profileID: UUID? = nil,
        range: BPTimeRange,
        referenceDate: Date = .now,
        calendar: Calendar = .current
    ) -> [BPReading] {
        var result = readings
        if let profileID {
            result = result.filter { $0.profileID == profileID }
        }
        if let days = range.days {
            let cutoff = calendar.date(byAdding: .day, value: -days, to: referenceDate)
                ?? referenceDate.addingTimeInterval(-TimeInterval(days) * 86_400)
            result = result.filter { $0.measuredAt >= cutoff }
        }
        return result.sorted { $0.measuredAt > $1.measuredAt }
    }

    public static func accessibleReadings(
        from readings: [BPReading],
        isPro: Bool,
        referenceDate: Date = .now,
        calendar: Calendar = .current
    ) -> [BPReading] {
        if isPro {
            return readings.sorted { $0.measuredAt > $1.measuredAt }
        }
        let cutoff = calendar.date(byAdding: .day, value: -AppConstants.freeHistoryDays, to: referenceDate)
            ?? referenceDate.addingTimeInterval(-TimeInterval(AppConstants.freeHistoryDays) * 86_400)
        return readings
            .filter { $0.measuredAt >= cutoff }
            .sorted { $0.measuredAt > $1.measuredAt }
    }

    public static func hiddenHistoryCount(
        from readings: [BPReading],
        isPro: Bool,
        referenceDate: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        guard !isPro else { return 0 }
        let accessible = accessibleReadings(
            from: readings,
            isPro: false,
            referenceDate: referenceDate,
            calendar: calendar
        )
        return max(0, readings.count - accessible.count)
    }

    public static func metrics(for readings: [BPReading]) -> BPAverageMetrics? {
        guard !readings.isEmpty else { return nil }

        let count = readings.count
        let totalSys = readings.reduce(0) { $0 + $1.systolic }
        let totalDia = readings.reduce(0) { $0 + $1.diastolic }
        let minSys = readings.map(\.systolic).min() ?? 0
        let maxSys = readings.map(\.systolic).max() ?? 0
        let minDia = readings.map(\.diastolic).min() ?? 0
        let maxDia = readings.map(\.diastolic).max() ?? 0

        let pulses = readings.compactMap(\.pulse)
        let avgPulse: Double? = pulses.isEmpty
            ? nil
            : Double(pulses.reduce(0, +)) / Double(pulses.count)

        let avgPP = readings.reduce(0.0) { $0 + Double($1.pulsePressure) } / Double(count)
        let avgMAP = readings.reduce(0.0) { $0 + $1.meanArterialPressure } / Double(count)

        return BPAverageMetrics(
            count: count,
            avgSystolic: Double(totalSys) / Double(count),
            avgDiastolic: Double(totalDia) / Double(count),
            avgPulse: avgPulse,
            minSystolic: minSys,
            maxSystolic: maxSys,
            minDiastolic: minDia,
            maxDiastolic: maxDia,
            avgPulsePressure: avgPP,
            avgMAP: avgMAP
        )
    }

    public static func morningEveningSplit(
        for readings: [BPReading],
        calendar: Calendar = .current
    ) -> BPMorningEveningSplit {
        let morningReadings = readings.filter { $0.timeOfDayBucket(calendar: calendar) == .morning }
        let eveningReadings = readings.filter { $0.timeOfDayBucket(calendar: calendar) == .evening }
        return BPMorningEveningSplit(
            morning: metrics(for: morningReadings),
            evening: metrics(for: eveningReadings)
        )
    }

    public static func categoryBreakdown(for readings: [BPReading]) -> [BPCategoryCount] {
        let total = readings.count
        var counts: [BPCategory: Int] = [:]
        for reading in readings {
            counts[reading.category, default: 0] += 1
        }
        return BPCategory.allCases.map { category in
            let c = counts[category] ?? 0
            let pct = total > 0 ? (Double(c) / Double(total)) * 100.0 : 0.0
            return BPCategoryCount(category: category, count: c, percentage: pct)
        }
    }

    public static func trendDelta(
        readings: [BPReading],
        range: BPTimeRange,
        referenceDate: Date = .now,
        calendar: Calendar = .current
    ) -> BPTrendDelta? {
        let windowDays = range.days ?? 30
        guard let currentStart = calendar.date(byAdding: .day, value: -windowDays, to: referenceDate),
              let previousStart = calendar.date(byAdding: .day, value: -(windowDays * 2), to: referenceDate) else {
            return nil
        }

        let currentWindow = readings.filter { $0.measuredAt >= currentStart && $0.measuredAt <= referenceDate }
        let previousWindow = readings.filter { $0.measuredAt >= previousStart && $0.measuredAt < currentStart }

        guard let currentMetrics = metrics(for: currentWindow),
              let previousMetrics = metrics(for: previousWindow) else {
            return nil
        }

        let pulseDelta: Double?
        if let curP = currentMetrics.avgPulse, let prevP = previousMetrics.avgPulse {
            pulseDelta = curP - prevP
        } else {
            pulseDelta = nil
        }

        return BPTrendDelta(
            systolicDelta: currentMetrics.avgSystolic - previousMetrics.avgSystolic,
            diastolicDelta: currentMetrics.avgDiastolic - previousMetrics.avgDiastolic,
            pulseDelta: pulseDelta
        )
    }

    public static func dailyAverages(
        for readings: [BPReading],
        calendar: Calendar = .current
    ) -> [BPDailyPoint] {
        guard !readings.isEmpty else { return [] }
        let grouped = Dictionary(grouping: readings) { reading in
            calendar.startOfDay(for: reading.measuredAt)
        }
        return grouped.keys.sorted().compactMap { day in
            guard let dayReadings = grouped[day], let m = metrics(for: dayReadings) else {
                return nil
            }
            return BPDailyPoint(
                date: day,
                avgSystolic: m.avgSystolic,
                avgDiastolic: m.avgDiastolic,
                avgPulse: m.avgPulse,
                readingCount: m.count
            )
        }
    }

    public static func summarize(
        readings: [BPReading],
        profileID: UUID? = nil,
        range: BPTimeRange,
        referenceDate: Date = .now,
        calendar: Calendar = .current
    ) -> BPPeriodSummary {
        let profileScoped: [BPReading]
        if let profileID {
            profileScoped = readings.filter { $0.profileID == profileID }
        } else {
            profileScoped = readings
        }

        let inRange = filter(
            readings: profileScoped,
            profileID: nil,
            range: range,
            referenceDate: referenceDate,
            calendar: calendar
        )

        return BPPeriodSummary(
            range: range,
            readingsCount: inRange.count,
            overall: metrics(for: inRange),
            morningEvening: morningEveningSplit(for: inRange, calendar: calendar),
            categoryBreakdown: categoryBreakdown(for: inRange),
            trendDelta: trendDelta(
                readings: profileScoped,
                range: range,
                referenceDate: referenceDate,
                calendar: calendar
            ),
            dailyPoints: dailyAverages(for: inRange, calendar: calendar)
        )
    }

    public static func makeWidgetSnapshot(
        readings: [BPReading],
        profileName: String,
        isPro: Bool,
        referenceDate: Date = .now,
        calendar: Calendar = .current
    ) -> WidgetSnapshot {
        let sorted = readings.sorted { $0.measuredAt > $1.measuredAt }
        let recent = Array(sorted.prefix(4)).map { reading in
            WidgetReadingSummary(
                id: reading.id,
                systolic: reading.systolic,
                diastolic: reading.diastolic,
                pulse: reading.pulse,
                measuredAt: reading.measuredAt,
                categoryRaw: reading.category.rawValue
            )
        }

        let last7 = filter(
            readings: sorted,
            profileID: nil,
            range: .sevenDays,
            referenceDate: referenceDate,
            calendar: calendar
        )
        let avg7 = metrics(for: last7)

        return WidgetSnapshot(
            updatedAt: referenceDate,
            isPro: isPro,
            profileName: profileName,
            latestReading: recent.first,
            sevenDayAvgSystolic: avg7?.roundedSystolic,
            sevenDayAvgDiastolic: avg7?.roundedDiastolic,
            sevenDayAvgPulse: avg7?.roundedPulse,
            totalReadings7d: last7.count,
            totalReadingsAll: sorted.count,
            recentReadings: recent
        )
    }
}
