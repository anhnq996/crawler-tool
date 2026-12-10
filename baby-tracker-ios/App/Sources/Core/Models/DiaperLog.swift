import Foundation
import SwiftData

@Model
public final class DiaperLog {
    public var id: UUID = UUID()
    public var babyID: UUID = UUID()
    public var timestamp: Date = Date()
    public var kindRaw: String = DiaperKind.wet.rawValue
    public var notes: String = ""
    public var updatedAt: Date = Date()

    public var baby: BabyProfile? = nil

    public init(
        id: UUID = UUID(),
        babyID: UUID = UUID(),
        timestamp: Date = Date(),
        kind: DiaperKind = .wet,
        notes: String = "",
        updatedAt: Date = Date(),
        baby: BabyProfile? = nil
    ) {
        self.id = id
        self.babyID = baby?.id ?? babyID
        self.timestamp = timestamp
        self.kindRaw = kind.rawValue
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        self.updatedAt = updatedAt
        self.baby = baby
    }

    public var kind: DiaperKind {
        get { DiaperKind(rawValue: kindRaw) ?? .wet }
        set {
            kindRaw = newValue.rawValue
            updatedAt = Date()
        }
    }
}
