import Foundation
import SwiftData

@Model
public final class WorkShift {
    public var id: UUID = UUID()
    public var jobID: UUID = UUID()
    public var clockInAt: Date = Date()
    public var clockOutAt: Date? = nil
    public var isCompleted: Bool = false
    public var tipsAmount: Double = 0.0
    public var bonusAmount: Double = 0.0
    public var hourlyRateOverride: Double? = nil
    public var manualUnpaidBreakMinutes: Int = 0
    public var notes: String = ""
    public var tagsCSV: String = ""
    public var isDemo: Bool = false
    public var createdAt: Date = Date()

    public var job: JobProfile? = nil

    @Relationship(deleteRule: .cascade, inverse: \BreakInterval.shift)
    public var breaks: [BreakInterval] = []

    public init(
        id: UUID = UUID(),
        jobID: UUID = UUID(),
        clockInAt: Date = Date(),
        clockOutAt: Date? = nil,
        isCompleted: Bool = false,
        tipsAmount: Double = 0.0,
        bonusAmount: Double = 0.0,
        hourlyRateOverride: Double? = nil,
        manualUnpaidBreakMinutes: Int = 0,
        notes: String = "",
        tagsCSV: String = "",
        isDemo: Bool = false,
        createdAt: Date = Date(),
        job: JobProfile? = nil,
        breaks: [BreakInterval] = []
    ) {
        self.id = id
        self.jobID = job?.id ?? jobID
        self.clockInAt = clockInAt
        if let clockOutAt {
            self.clockOutAt = clockOutAt >= clockInAt ? clockOutAt : clockInAt
        } else {
            self.clockOutAt = nil
        }
        self.isCompleted = isCompleted
        self.tipsAmount = max(0.0, tipsAmount.isFinite ? tipsAmount : 0.0)
        self.bonusAmount = max(0.0, bonusAmount.isFinite ? bonusAmount : 0.0)
        self.hourlyRateOverride = hourlyRateOverride.flatMap { $0.isFinite ? max(0.0, $0) : nil }
        self.manualUnpaidBreakMinutes = max(0, manualUnpaidBreakMinutes)
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        self.tagsCSV = tagsCSV.trimmingCharacters(in: .whitespacesAndNewlines)
        self.isDemo = isDemo
        self.createdAt = createdAt
        self.job = job
        self.breaks = breaks
    }

    public var activeBreak: BreakInterval? {
        breaks.first(where: { $0.endedAt == nil })
    }

    public var isOnBreak: Bool {
        !isCompleted && activeBreak != nil
    }

    public var sortedBreaks: [BreakInterval] {
        breaks.sorted { $0.startedAt < $1.startedAt }
    }

    public var parsedTags: [String] {
        tagsCSV
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    public func effectiveEnd(at referenceDate: Date = Date()) -> Date {
        let candidate = clockOutAt ?? referenceDate
        return candidate >= clockInAt ? candidate : clockInAt
    }

    public func crossesMidnight(calendar: Calendar = .current) -> Bool {
        let end = effectiveEnd()
        return !calendar.isDate(clockInAt, inSameDayAs: end)
    }
}
