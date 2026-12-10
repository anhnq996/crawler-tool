import Foundation
import SwiftData

@Model
public final class FeedingLog {
    public var id: UUID = UUID()
    public var babyID: UUID = UUID()
    public var timestamp: Date = Date()
    public var endedAt: Date? = nil
    public var feedingTypeRaw: String = FeedingType.nursing.rawValue
    public var bottleContentRaw: String = BottleContentType.breastMilk.rawValue
    public var leftDurationSeconds: Int = 0
    public var rightDurationSeconds: Int = 0
    public var lastSideRaw: String = BreastSide.left.rawValue
    public var amountML: Double = 0
    public var solidFoodName: String = ""
    public var notes: String = ""
    public var updatedAt: Date = Date()

    public var baby: BabyProfile? = nil

    public init(
        id: UUID = UUID(),
        babyID: UUID = UUID(),
        timestamp: Date = Date(),
        endedAt: Date? = nil,
        feedingType: FeedingType = .nursing,
        bottleContent: BottleContentType = .breastMilk,
        leftDurationSeconds: Int = 0,
        rightDurationSeconds: Int = 0,
        lastSide: BreastSide = .left,
        amountML: Double = 0,
        solidFoodName: String = "",
        notes: String = "",
        updatedAt: Date = Date(),
        baby: BabyProfile? = nil
    ) {
        self.id = id
        self.babyID = baby?.id ?? babyID
        self.timestamp = timestamp
        if let endedAt {
            self.endedAt = endedAt >= timestamp ? endedAt : timestamp
        } else {
            self.endedAt = nil
        }
        self.feedingTypeRaw = feedingType.rawValue
        self.bottleContentRaw = bottleContent.rawValue
        self.leftDurationSeconds = max(0, leftDurationSeconds)
        self.rightDurationSeconds = max(0, rightDurationSeconds)
        self.lastSideRaw = lastSide.rawValue
        self.amountML = max(0, amountML)
        self.solidFoodName = solidFoodName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        self.updatedAt = updatedAt
        self.baby = baby
    }

    public var feedingType: FeedingType {
        get { FeedingType(rawValue: feedingTypeRaw) ?? .nursing }
        set {
            feedingTypeRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var bottleContent: BottleContentType {
        get { BottleContentType(rawValue: bottleContentRaw) ?? .breastMilk }
        set {
            bottleContentRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var lastSide: BreastSide {
        get { BreastSide(rawValue: lastSideRaw) ?? .left }
        set {
            lastSideRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var totalNursingSeconds: Int {
        max(0, leftDurationSeconds) + max(0, rightDurationSeconds)
    }

    public var recommendedNextSide: BreastSide {
        lastSide.opposite
    }

    public func summaryText(volumeUnit: VolumeUnit, locale: Locale = L10n.activeLocale) -> String {
        switch feedingType {
        case .nursing:
            let totalStr = BabyDurationFormatting.compactMinutes(max(60, totalNursingSeconds), locale: locale)
            let leftMin = Int((Double(leftDurationSeconds) / 60.0).rounded())
            let rightMin = Int((Double(rightDurationSeconds) / 60.0).rounded())
            if leftDurationSeconds > 0 && rightDurationSeconds > 0 {
                return L10n.tr(
                    "%@ (%@ %lldm · %@ %lldm)",
                    locale: locale,
                    arguments: [
                        totalStr,
                        BreastSide.left.shortBadge(locale: locale),
                        leftMin,
                        BreastSide.right.shortBadge(locale: locale),
                        rightMin
                    ]
                )
            }
            return "\(lastSide.localizedTitle(locale: locale)) · \(totalStr)"
        case .bottle:
            let amt = volumeUnit.format(milliliters: amountML, locale: locale)
            return "\(amt) · \(bottleContent.localizedTitle(locale: locale))"
        case .solid:
            let food = solidFoodName.isEmpty ? L10n.tr("Solids", locale: locale) : solidFoodName
            return food
        }
    }
}
