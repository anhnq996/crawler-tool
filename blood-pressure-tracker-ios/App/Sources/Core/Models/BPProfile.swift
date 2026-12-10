import Foundation
import SwiftData

/// Multi-profile entity supporting personal and family caregiver tracking (e.g., Me, Mom, Dad).
/// CloudKit-ready schema: no `@Attribute(.unique)`, all stored properties have defaults.
@Model
public final class BPProfile {
    public var id: UUID = UUID()
    public var name: String = "Me"
    public var relationshipLabel: String = ""
    public var avatarSymbol: String = "person.crop.circle.fill"
    public var accentColorHex: String = ProfileAvatarColor.blue.hex
    public var targetSystolic: Int = 120
    public var targetDiastolic: Int = 80
    public var isPrimary: Bool = false
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    public init(
        id: UUID = UUID(),
        name: String = "Me",
        relationshipLabel: String = "",
        avatarSymbol: String = "person.crop.circle.fill",
        accentColorHex: String = ProfileAvatarColor.blue.hex,
        targetSystolic: Int = 120,
        targetDiastolic: Int = 80,
        isPrimary: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.id = id
        self.name = trimmed.isEmpty ? L10n.tr("Me") : trimmed
        self.relationshipLabel = relationshipLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        self.avatarSymbol = avatarSymbol
        self.accentColorHex = accentColorHex
        let clampedSys = min(160, max(90, targetSystolic))
        let clampedDia = min(110, max(60, targetDiastolic))
        self.targetSystolic = clampedSys
        self.targetDiastolic = clampedDia < clampedSys ? clampedDia : max(60, clampedSys - 10)
        self.isPrimary = isPrimary
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var displayTitle: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? L10n.tr("Me") : trimmed
    }

    public var initials: String {
        let parts = displayTitle
            .split(whereSeparator: { $0.isWhitespace })
            .prefix(2)
            .compactMap { $0.first }
        let letters = String(parts).uppercased()
        return letters.isEmpty ? "ME" : letters
    }

    public var targetReadingText: String {
        BPFormatting.formatReading(systolic: targetSystolic, diastolic: targetDiastolic)
    }
}
