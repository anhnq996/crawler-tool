import Foundation
import SwiftData

/// Records an outfit worn (or planned) on a specific calendar date and time slot.
/// Supports **multiple outfits per calendar day** (Morning, Daytime, Evening, Workout, Special Event).
@Model
public final class OutfitLogEntry {
    public var id: UUID = UUID()
    public var date: Date = Date()
    public var dayKey: String = ""
    public var timeSlotRaw: String = OutfitTimeSlot.day.rawValue
    public var outfitID: UUID? = nil
    public var outfitNameSnapshot: String = ""
    public var itemIDsRaw: String = "[]"
    public var notes: String = ""
    public var createdAt: Date = Date()

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        timeSlot: OutfitTimeSlot = .day,
        outfitID: UUID? = nil,
        outfitNameSnapshot: String = "",
        itemIDs: [UUID] = [],
        notes: String = "",
        createdAt: Date = Date(),
        calendar: Calendar = .current
    ) {
        self.id = id
        self.date = date
        self.dayKey = Self.dayKey(for: date, calendar: calendar)
        self.timeSlotRaw = timeSlot.rawValue
        self.outfitID = outfitID
        self.outfitNameSnapshot = outfitNameSnapshot.trimmingCharacters(in: .whitespacesAndNewlines)
        self.itemIDsRaw = OutfitCombination.encodeUUIDs(Self.deduplicatedUUIDs(itemIDs))
        self.notes = notes
        self.createdAt = createdAt
    }

    public var timeSlot: OutfitTimeSlot {
        get { OutfitTimeSlot(rawValue: timeSlotRaw) ?? .day }
        set { timeSlotRaw = newValue.rawValue }
    }

    public var itemIDs: [UUID] {
        get { OutfitCombination.decodeUUIDs(itemIDsRaw) }
        set { itemIDsRaw = OutfitCombination.encodeUUIDs(Self.deduplicatedUUIDs(newValue)) }
    }

    private static func deduplicatedUUIDs(_ ids: [UUID]) -> [UUID] {
        var seen = Set<UUID>()
        return ids.filter { seen.insert($0).inserted }
    }

    public func updateDate(_ newDate: Date, calendar: Calendar = .current) {
        date = newDate
        dayKey = Self.dayKey(for: newDate, calendar: calendar)
    }

    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        let day = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }
}
