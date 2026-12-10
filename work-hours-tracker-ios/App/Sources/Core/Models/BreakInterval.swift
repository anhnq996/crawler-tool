import Foundation
import SwiftData

@Model
public final class BreakInterval {
    public var id: UUID = UUID()
    public var shiftID: UUID = UUID()
    public var startedAt: Date = Date()
    public var endedAt: Date? = nil
    public var isPaid: Bool = false
    public var label: String = ""

    public var shift: WorkShift? = nil

    public init(
        id: UUID = UUID(),
        shiftID: UUID = UUID(),
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        isPaid: Bool = false,
        label: String = "",
        shift: WorkShift? = nil
    ) {
        self.id = id
        self.shiftID = shift?.id ?? shiftID
        self.startedAt = startedAt
        if let endedAt {
            self.endedAt = endedAt >= startedAt ? endedAt : startedAt
        } else {
            self.endedAt = nil
        }
        self.isPaid = isPaid
        self.label = label.trimmingCharacters(in: .whitespacesAndNewlines)
        self.shift = shift
    }

    public func durationSeconds(at referenceDate: Date = Date()) -> TimeInterval {
        let end = endedAt ?? referenceDate
        return max(0, end.timeIntervalSince(startedAt))
    }
}
