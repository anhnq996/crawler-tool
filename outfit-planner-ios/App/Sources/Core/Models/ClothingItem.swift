import Foundation
import SwiftData

@Model
public final class ClothingItem {
    public var id: UUID = UUID()
    public var name: String = ""
    public var categoryRaw: String = ClothingCategory.tops.rawValue
    public var accessoryTypeRaw: String? = nil
    public var colorName: String = WardrobeColor.black.rawValue
    public var colorHex: String = WardrobeColor.black.hex
    public var seasonsRaw: String = "[]"
    public var occasionsRaw: String = "[]"
    public var customTagsRaw: String = "[]"
    public var brand: String = ""
    public var purchasePriceDecimalString: String = "0"
    public var currencyCode: String = "USD"
    public var wearCount: Int = 0
    public var lastWornDate: Date? = nil
    public var isInLaundry: Bool = false
    public var isFavorite: Bool = false
    public var imageFilename: String? = nil
    public var originalImageFilename: String? = nil
    public var thumbnailFilename: String? = nil
    public var notes: String = ""
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    public init(
        id: UUID = UUID(),
        name: String,
        category: ClothingCategory = .tops,
        accessoryType: AccessoryType? = nil,
        colorName: String = WardrobeColor.black.rawValue,
        colorHex: String = WardrobeColor.black.hex,
        seasons: [Season] = [.allSeason],
        occasions: [Occasion] = [.casual],
        customTags: [String] = [],
        brand: String = "",
        purchasePrice: Decimal = 0,
        currencyCode: String = "USD",
        wearCount: Int = 0,
        lastWornDate: Date? = nil,
        isInLaundry: Bool = false,
        isFavorite: Bool = false,
        imageFilename: String? = nil,
        originalImageFilename: String? = nil,
        thumbnailFilename: String? = nil,
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.categoryRaw = category.rawValue
        self.accessoryTypeRaw = (category == .accessories) ? (accessoryType ?? .other).rawValue : nil
        self.colorName = colorName
        self.colorHex = colorHex
        self.seasonsRaw = Self.encodeStringArray(Self.deduplicatedRawValues(seasons.map(\.rawValue)))
        self.occasionsRaw = Self.encodeStringArray(Self.deduplicatedRawValues(occasions.map(\.rawValue)))
        self.customTagsRaw = Self.encodeStringArray(Self.sanitizedTags(customTags))
        self.brand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let clampedPrice = purchasePrice < 0 ? Decimal(0) : purchasePrice
        self.purchasePriceDecimalString = NSDecimalNumber(decimal: clampedPrice).stringValue
        self.currencyCode = currencyCode.uppercased()
        self.wearCount = max(0, wearCount)
        self.lastWornDate = lastWornDate
        self.isInLaundry = isInLaundry
        self.isFavorite = isFavorite
        self.imageFilename = imageFilename
        self.originalImageFilename = originalImageFilename
        self.thumbnailFilename = thumbnailFilename
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    // MARK: - Typed Accessors

    public var category: ClothingCategory {
        get { ClothingCategory(rawValue: categoryRaw) ?? .tops }
        set {
            categoryRaw = newValue.rawValue
            if newValue != .accessories {
                accessoryTypeRaw = nil
            } else if accessoryTypeRaw == nil {
                accessoryTypeRaw = AccessoryType.other.rawValue
            }
            updatedAt = Date()
        }
    }

    public var accessoryType: AccessoryType? {
        get {
            guard category == .accessories else { return nil }
            return accessoryTypeRaw.flatMap(AccessoryType.init(rawValue:)) ?? .other
        }
        set {
            if category == .accessories {
                accessoryTypeRaw = (newValue ?? .other).rawValue
            } else {
                accessoryTypeRaw = nil
            }
            updatedAt = Date()
        }
    }

    public var wardrobeColor: WardrobeColor {
        get {
            if let exact = WardrobeColor(rawValue: colorName.lowercased()) {
                return exact
            }
            return WardrobeColor.from(hex: colorHex)
        }
        set {
            colorName = newValue.rawValue
            colorHex = newValue.hex
            updatedAt = Date()
        }
    }

    public var seasons: [Season] {
        get {
            let decoded = Self.decodeStringArray(seasonsRaw).compactMap(Season.init(rawValue:))
            return decoded.isEmpty ? [.allSeason] : decoded
        }
        set {
            let values = newValue.isEmpty ? [Season.allSeason.rawValue] : Self.deduplicatedRawValues(newValue.map(\.rawValue))
            seasonsRaw = Self.encodeStringArray(values)
            updatedAt = Date()
        }
    }

    public var occasions: [Occasion] {
        get {
            Self.decodeStringArray(occasionsRaw).compactMap(Occasion.init(rawValue:))
        }
        set {
            occasionsRaw = Self.encodeStringArray(Self.deduplicatedRawValues(newValue.map(\.rawValue)))
            updatedAt = Date()
        }
    }

    /// Custom user tags reliably persisted via JSON-encoded string storage so edits never vanish.
    public var customTags: [String] {
        get {
            Self.decodeStringArray(customTagsRaw)
        }
        set {
            customTagsRaw = Self.encodeStringArray(Self.sanitizedTags(newValue))
            updatedAt = Date()
        }
    }

    public var purchasePrice: Decimal {
        get {
            guard let dec = Decimal(string: purchasePriceDecimalString, locale: Locale(identifier: "en_US_POSIX")),
                  !dec.isNaN,
                  dec >= 0 else {
                return 0
            }
            return dec
        }
        set {
            let clamped = newValue < 0 ? Decimal(0) : newValue
            purchasePriceDecimalString = NSDecimalNumber(decimal: clamped).stringValue
            updatedAt = Date()
        }
    }

    /// Returns `purchasePrice / wearCount` once worn at least once (and price > 0).
    public var costPerWear: Decimal? {
        guard purchasePrice > 0, wearCount > 0 else { return nil }
        return purchasePrice / Decimal(wearCount)
    }

    /// Effective cost-per-wear treating unworn items (`wearCount == 0`) as full purchase price.
    public var effectiveCostPerWear: Decimal {
        guard purchasePrice > 0 else { return 0 }
        let divisor = Decimal(max(1, wearCount))
        return purchasePrice / divisor
    }

    public var symbolName: String {
        if category == .accessories, let accessoryType {
            return accessoryType.symbolName
        }
        return category.symbolName
    }

    public var categoryDisplayTitle: String {
        if category == .accessories, let accessoryType {
            return "\(category.localizedTitle) · \(accessoryType.localizedTitle)"
        }
        return category.localizedTitle
    }

    public var localizedColorTitle: String {
        if let known = WardrobeColor(rawValue: colorName.lowercased()) {
            return known.localizedTitle
        }
        return colorName.isEmpty ? WardrobeColor.black.localizedTitle : colorName
    }

    // MARK: - Tag & Wear Mutations

    public func addTag(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var current = customTags
        if !current.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            current.append(trimmed)
            customTags = current
        }
    }

    public func removeTag(_ tag: String) {
        var current = customTags
        current.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame }
        customTags = current
    }

    public func recordWear(on date: Date = Date()) {
        wearCount += 1
        if let existing = lastWornDate {
            if date > existing {
                lastWornDate = date
            }
        } else {
            lastWornDate = date
        }
        updatedAt = Date()
    }

    public func decrementWear(newLastWornDate: Date?) {
        wearCount = max(0, wearCount - 1)
        lastWornDate = (wearCount == 0) ? nil : newLastWornDate
        updatedAt = Date()
    }

    public func matchesSearch(_ query: String, locale: Locale = L10n.activeLocale) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }

        let haystacks: [String] = [
            name,
            brand,
            notes,
            category.localizedTitle(locale: locale),
            category.localizedTitleKey,
            accessoryType?.localizedTitle(locale: locale) ?? "",
            wardrobeColor.localizedTitle(locale: locale),
            colorName
        ] + customTags + seasons.map { $0.localizedTitle(locale: locale) } + occasions.map { $0.localizedTitle(locale: locale) }

        return haystacks.contains { $0.localizedCaseInsensitiveContains(trimmed) }
    }

    // MARK: - JSON Array Serialization Helpers

    public static func encodeStringArray(_ values: [String]) -> String {
        guard let data = try? JSONEncoder().encode(values),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }

    public static func decodeStringArray(_ raw: String) -> [String] {
        guard let data = raw.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return decoded
    }

    private static func deduplicatedRawValues(_ values: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for val in values where !seen.contains(val) {
            seen.insert(val)
            result.append(val)
        }
        return result
    }

    public static func sanitizedTags(_ tags: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in tags {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            if !seen.contains(key) {
                seen.insert(key)
                result.append(trimmed)
            }
        }
        return result
    }
}
