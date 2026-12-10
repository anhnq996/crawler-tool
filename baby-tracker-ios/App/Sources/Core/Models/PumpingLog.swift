import Foundation
import SwiftData

@Model
public final class PumpingLog {
    public var id: UUID = UUID()
    public var babyID: UUID = UUID()
    public var timestamp: Date = Date()
    public var durationSeconds: Int = 0
    public var leftAmountML: Double = 0
    public var rightAmountML: Double = 0
    public var notes: String = ""
    public var updatedAt: Date = Date()

    public var baby: BabyProfile? = nil

    public init(
        id: UUID = UUID(),
        babyID: UUID = UUID(),
        timestamp: Date = Date(),
        durationSeconds: Int = 0,
        leftAmountML: Double = 0,
        rightAmountML: Double = 0,
        notes: String = "",
        updatedAt: Date = Date(),
        baby: BabyProfile? = nil
    ) {
        self.id = id
        self.babyID = baby?.id ?? babyID
        self.timestamp = timestamp
        self.durationSeconds = max(0, durationSeconds)
        self.leftAmountML = max(0, leftAmountML)
        self.rightAmountML = max(0, rightAmountML)
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        self.updatedAt = updatedAt
        self.baby = baby
    }

    public var totalAmountML: Double {
        max(0, leftAmountML) + max(0, rightAmountML)
    }

    public func summaryText(volumeUnit: VolumeUnit, locale: Locale = L10n.activeLocale) -> String {
        let total = volumeUnit.format(milliliters: totalAmountML, locale: locale)
        if durationSeconds > 0 {
            let mins = BabyDurationFormatting.compactMinutes(durationSeconds, locale: locale)
            return "\(total) · \(mins)"
        }
        return total
    }
}
