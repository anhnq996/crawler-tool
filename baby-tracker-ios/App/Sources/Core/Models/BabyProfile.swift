import Foundation
import SwiftData

@Model
public final class BabyProfile {
    public var id: UUID = UUID()
    public var name: String = "Baby"
    public var birthDate: Date = Date()
    public var sexRaw: String = BabySex.unspecified.rawValue
    public var avatarThemeRaw: String = BabyAvatarTheme.sage.rawValue
    public var isPrimary: Bool = false
    public var notes: String = ""
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \FeedingLog.baby)
    public var feedingLogs: [FeedingLog] = []

    @Relationship(deleteRule: .cascade, inverse: \SleepSession.baby)
    public var sleepSessions: [SleepSession] = []

    @Relationship(deleteRule: .cascade, inverse: \DiaperLog.baby)
    public var diaperLogs: [DiaperLog] = []

    @Relationship(deleteRule: .cascade, inverse: \PumpingLog.baby)
    public var pumpingLogs: [PumpingLog] = []

    @Relationship(deleteRule: .cascade, inverse: \GrowthMeasurement.baby)
    public var growthMeasurements: [GrowthMeasurement] = []

    public init(
        id: UUID = UUID(),
        name: String = "Baby",
        birthDate: Date = Date(),
        sex: BabySex = .unspecified,
        avatarTheme: BabyAvatarTheme = .sage,
        isPrimary: Bool = false,
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = Self.sanitizeName(name)
        self.birthDate = min(birthDate, Date())
        self.sexRaw = sex.rawValue
        self.avatarThemeRaw = avatarTheme.rawValue
        self.isPrimary = isPrimary
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var sex: BabySex {
        get { BabySex(rawValue: sexRaw) ?? .unspecified }
        set {
            sexRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var avatarTheme: BabyAvatarTheme {
        get { BabyAvatarTheme(rawValue: avatarThemeRaw) ?? .sage }
        set {
            avatarThemeRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var displayName: String {
        Self.sanitizeName(name)
    }

    public var initials: String {
        let parts = displayName
            .split(whereSeparator: { $0.isWhitespace })
            .prefix(2)
            .compactMap { $0.first }
        let letters = String(parts).uppercased()
        return letters.isEmpty ? "CN" : letters
    }

    public func ageInDays(at date: Date = Date()) -> Int {
        max(0, Int(date.timeIntervalSince(birthDate) / 86_400.0))
    }

    public func ageInMonthsWHO(at date: Date = Date()) -> Double {
        max(0.0, date.timeIntervalSince(birthDate) / (86_400.0 * AppConstants.daysPerMonthWHO))
    }

    public func formattedAge(at date: Date = Date(), calendar: Calendar = .current, locale: Locale = L10n.activeLocale) -> String {
        let safeBirth = min(birthDate, date)
        let components = calendar.dateComponents([.year, .month, .day], from: safeBirth, to: date)
        let years = max(0, components.year ?? 0)
        let months = max(0, components.month ?? 0)
        let days = max(0, components.day ?? 0)

        if years > 0 {
            return L10n.tr("%lldy %lldm", locale: locale, arguments: [years, months])
        }
        if months > 0 {
            return L10n.tr("%lldm %lldd", locale: locale, arguments: [months, days])
        }
        let totalDays = ageInDays(at: date)
        if totalDays >= 7 {
            let weeks = totalDays / 7
            let remDays = totalDays % 7
            return L10n.tr("%lldw %lldd", locale: locale, arguments: [weeks, remDays])
        }
        return L10n.tr("%lld days", locale: locale, arguments: [totalDays])
    }

    public static func sanitizeName(_ raw: String, locale: Locale = L10n.activeLocale) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? L10n.tr("Baby", locale: locale) : trimmed
    }
}
