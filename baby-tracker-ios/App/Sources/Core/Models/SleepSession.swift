import Foundation
import SwiftData

@Model
public final class SleepSession {
    public var id: UUID = UUID()
    public var babyID: UUID = UUID()
    public var startedAt: Date = Date()
    public var endedAt: Date = Date()
    public var sleepTypeRaw: String = SleepType.nap.rawValue
    public var durationSeconds: Int = 0
    public var notes: String = ""
    public var updatedAt: Date = Date()

    public var baby: BabyProfile? = nil

    public init(
        id: UUID = UUID(),
        babyID: UUID = UUID(),
        startedAt: Date = Date(),
        endedAt: Date = Date(),
        sleepType: SleepType = .nap,
        durationSeconds: Int? = nil,
        notes: String = "",
        updatedAt: Date = Date(),
        baby: BabyProfile? = nil
    ) {
        let safeEnd = endedAt >= startedAt ? endedAt : startedAt
        let computed = max(0, Int(safeEnd.timeIntervalSince(startedAt)))
        self.id = id
        self.babyID = baby?.id ?? babyID
        self.startedAt = startedAt
        self.endedAt = safeEnd
        self.sleepTypeRaw = sleepType.rawValue
        self.durationSeconds = max(0, durationSeconds ?? computed)
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        self.updatedAt = updatedAt
        self.baby = baby
    }

    public var sleepType: SleepType {
        get { SleepType(rawValue: sleepTypeRaw) ?? .nap }
        set {
            sleepTypeRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var effectiveDurationSeconds: Int {
        if durationSeconds > 0 {
            return durationSeconds
        }
        return max(0, Int(endedAt.timeIntervalSince(startedAt)))
    }

    public func formattedDuration(locale: Locale = L10n.activeLocale) -> String {
        BabyDurationFormatting.compactMinutes(effectiveDurationSeconds, locale: locale)
    }
}
