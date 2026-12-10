import Foundation
import SwiftData

@Model
public final class GrowthMeasurement {
    public var id: UUID = UUID()
    public var babyID: UUID = UUID()
    public var measuredAt: Date = Date()
    public var weightKg: Double? = nil
    public var lengthCm: Double? = nil
    public var headCircumferenceCm: Double? = nil
    public var notes: String = ""
    public var updatedAt: Date = Date()

    public var baby: BabyProfile? = nil

    public init(
        id: UUID = UUID(),
        babyID: UUID = UUID(),
        measuredAt: Date = Date(),
        weightKg: Double? = nil,
        lengthCm: Double? = nil,
        headCircumferenceCm: Double? = nil,
        notes: String = "",
        updatedAt: Date = Date(),
        baby: BabyProfile? = nil
    ) {
        self.id = id
        self.babyID = baby?.id ?? babyID
        self.measuredAt = measuredAt
        self.weightKg = weightKg.map { min(40.0, max(0.3, $0)) }
        self.lengthCm = lengthCm.map { min(130.0, max(20.0, $0)) }
        self.headCircumferenceCm = headCircumferenceCm.map { min(65.0, max(18.0, $0)) }
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        self.updatedAt = updatedAt
        self.baby = baby
    }
}
