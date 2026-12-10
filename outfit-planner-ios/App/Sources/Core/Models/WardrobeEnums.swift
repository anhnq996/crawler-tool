import Foundation

public enum ClothingCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case tops
    case bottoms
    case dresses
    case outerwear
    case shoes
    case accessories

    public var id: String { rawValue }

    public var sortOrder: Int {
        switch self {
        case .tops: return 0
        case .bottoms: return 1
        case .dresses: return 2
        case .outerwear: return 3
        case .shoes: return 4
        case .accessories: return 5
        }
    }

    public var symbolName: String {
        switch self {
        case .tops: return "tshirt.fill"
        case .bottoms: return "figure.stand"
        case .dresses: return "figure.dress.line.vertical.figure"
        case .outerwear: return "hanger"
        case .shoes: return "shoe.fill"
        case .accessories: return "handbag.fill"
        }
    }

    public var localizedTitleKey: String {
        switch self {
        case .tops: return "Tops"
        case .bottoms: return "Bottoms"
        case .dresses: return "Dresses"
        case .outerwear: return "Outerwear"
        case .shoes: return "Shoes"
        case .accessories: return "Accessories"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public func localizedTitle(locale: Locale) -> String {
        L10n.tr(localizedTitleKey, locale: locale)
    }
}

public enum AccessoryType: String, Codable, CaseIterable, Identifiable, Sendable {
    case bags
    case jewelry
    case hats
    case belts
    case socks
    case eyewear
    case scarves
    case other

    public var id: String { rawValue }

    public var symbolName: String {
        switch self {
        case .bags: return "handbag.fill"
        case .jewelry: return "sparkles"
        case .hats: return "crown.fill"
        case .belts: return "link"
        case .socks: return "shoeprints.fill"
        case .eyewear: return "eyeglasses"
        case .scarves: return "wind"
        case .other: return "tag.fill"
        }
    }

    public var localizedTitleKey: String {
        switch self {
        case .bags: return "Bags & Purses"
        case .jewelry: return "Jewelry"
        case .hats: return "Hats & Headwear"
        case .belts: return "Belts"
        case .socks: return "Socks & Hosiery"
        case .eyewear: return "Eyewear"
        case .scarves: return "Scarves"
        case .other: return "Other Accessory"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public func localizedTitle(locale: Locale) -> String {
        L10n.tr(localizedTitleKey, locale: locale)
    }
}

public enum Season: String, Codable, CaseIterable, Identifiable, Sendable {
    case spring
    case summer
    case autumn
    case winter
    case allSeason

    public var id: String { rawValue }

    public var symbolName: String {
        switch self {
        case .spring: return "leaf.fill"
        case .summer: return "sun.max.fill"
        case .autumn: return "wind"
        case .winter: return "snowflake"
        case .allSeason: return "calendar"
        }
    }

    public var localizedTitleKey: String {
        switch self {
        case .spring: return "Spring"
        case .summer: return "Summer"
        case .autumn: return "Autumn"
        case .winter: return "Winter"
        case .allSeason: return "All Season"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public func localizedTitle(locale: Locale) -> String {
        L10n.tr(localizedTitleKey, locale: locale)
    }

    public static func current(for date: Date = Date(), calendar: Calendar = .current) -> Season {
        let month = calendar.component(.month, from: date)
        switch month {
        case 3...5: return .spring
        case 6...8: return .summer
        case 9...11: return .autumn
        default: return .winter
        }
    }

    public func isCompatible(with target: Season) -> Bool {
        if self == .allSeason || target == .allSeason {
            return true
        }
        return self == target
    }
}

public enum Occasion: String, Codable, CaseIterable, Identifiable, Sendable {
    case casual
    case work
    case formal
    case dateNight
    case sport
    case travel
    case lounge

    public var id: String { rawValue }

    public var symbolName: String {
        switch self {
        case .casual: return "cup.and.saucer.fill"
        case .work: return "briefcase.fill"
        case .formal: return "star.fill"
        case .dateNight: return "moon.stars.fill"
        case .sport: return "figure.run"
        case .travel: return "airplane"
        case .lounge: return "house.fill"
        }
    }

    public var localizedTitleKey: String {
        switch self {
        case .casual: return "Casual"
        case .work: return "Work"
        case .formal: return "Formal"
        case .dateNight: return "Date Night"
        case .sport: return "Sport"
        case .travel: return "Travel"
        case .lounge: return "Lounge"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public func localizedTitle(locale: Locale) -> String {
        L10n.tr(localizedTitleKey, locale: locale)
    }
}

public enum OutfitTimeSlot: String, Codable, CaseIterable, Identifiable, Sendable {
    case morning
    case day
    case evening
    case workout
    case special

    public var id: String { rawValue }

    public var sortOrder: Int {
        switch self {
        case .morning: return 0
        case .day: return 1
        case .workout: return 2
        case .evening: return 3
        case .special: return 4
        }
    }

    public var symbolName: String {
        switch self {
        case .morning: return "sunrise.fill"
        case .day: return "sun.max.fill"
        case .evening: return "moon.stars.fill"
        case .workout: return "figure.run"
        case .special: return "sparkles"
        }
    }

    public var localizedTitleKey: String {
        switch self {
        case .morning: return "Morning"
        case .day: return "Daytime"
        case .evening: return "Evening"
        case .workout: return "Workout"
        case .special: return "Special Event"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public func localizedTitle(locale: Locale) -> String {
        L10n.tr(localizedTitleKey, locale: locale)
    }
}

public enum WardrobeColorFamily: String, Codable, Sendable {
    case neutral
    case earth
    case cool
    case warm
    case accent
}

public enum WardrobeColor: String, Codable, CaseIterable, Identifiable, Sendable {
    case black
    case white
    case ivory
    case gray
    case charcoal
    case navy
    case beige
    case camel
    case brown
    case olive
    case sage
    case blue
    case burgundy
    case terracotta
    case blush
    case mustard

    public var id: String { rawValue }

    public var hex: String {
        switch self {
        case .black: return "#1C1C1E"
        case .white: return "#F7F7F5"
        case .ivory: return "#F3EFE6"
        case .gray: return "#8E8E93"
        case .charcoal: return "#3A3A3C"
        case .navy: return "#1F3251"
        case .beige: return "#D8C8B4"
        case .camel: return "#B88A58"
        case .brown: return "#6E4B3A"
        case .olive: return "#5E6B47"
        case .sage: return "#9CAF88"
        case .blue: return "#4A7AB5"
        case .burgundy: return "#722F37"
        case .terracotta: return "#C1654A"
        case .blush: return "#E4B7B2"
        case .mustard: return "#D4A23A"
        }
    }

    public var rgb: (r: Double, g: Double, b: Double) {
        switch self {
        case .black: return (28 / 255.0, 28 / 255.0, 30 / 255.0)
        case .white: return (247 / 255.0, 247 / 255.0, 245 / 255.0)
        case .ivory: return (243 / 255.0, 239 / 255.0, 230 / 255.0)
        case .gray: return (142 / 255.0, 142 / 255.0, 147 / 255.0)
        case .charcoal: return (58 / 255.0, 58 / 255.0, 60 / 255.0)
        case .navy: return (31 / 255.0, 50 / 255.0, 81 / 255.0)
        case .beige: return (216 / 255.0, 200 / 255.0, 180 / 255.0)
        case .camel: return (184 / 255.0, 138 / 255.0, 88 / 255.0)
        case .brown: return (110 / 255.0, 75 / 255.0, 58 / 255.0)
        case .olive: return (94 / 255.0, 107 / 255.0, 71 / 255.0)
        case .sage: return (156 / 255.0, 175 / 255.0, 136 / 255.0)
        case .blue: return (74 / 255.0, 122 / 255.0, 181 / 255.0)
        case .burgundy: return (114 / 255.0, 47 / 255.0, 55 / 255.0)
        case .terracotta: return (193 / 255.0, 101 / 255.0, 74 / 255.0)
        case .blush: return (228 / 255.0, 183 / 255.0, 178 / 255.0)
        case .mustard: return (212 / 255.0, 162 / 255.0, 58 / 255.0)
        }
    }

    public var family: WardrobeColorFamily {
        switch self {
        case .black, .white, .ivory, .gray, .charcoal, .beige:
            return .neutral
        case .camel, .brown, .olive, .sage:
            return .earth
        case .navy, .blue:
            return .cool
        case .terracotta, .mustard, .blush:
            return .warm
        case .burgundy:
            return .accent
        }
    }

    public var localizedTitleKey: String {
        switch self {
        case .black: return "Black"
        case .white: return "White"
        case .ivory: return "Ivory"
        case .gray: return "Gray"
        case .charcoal: return "Charcoal"
        case .navy: return "Navy"
        case .beige: return "Beige"
        case .camel: return "Camel"
        case .brown: return "Brown"
        case .olive: return "Olive"
        case .sage: return "Sage"
        case .blue: return "Denim Blue"
        case .burgundy: return "Burgundy"
        case .terracotta: return "Terracotta"
        case .blush: return "Blush"
        case .mustard: return "Mustard"
        }
    }

    public var localizedTitle: String {
        L10n.tr(localizedTitleKey)
    }

    public func localizedTitle(locale: Locale) -> String {
        L10n.tr(localizedTitleKey, locale: locale)
    }

    public static func closest(toRed r: Double, green g: Double, blue b: Double) -> WardrobeColor {
        var bestColor: WardrobeColor = .black
        var bestDistance = Double.greatestFiniteMagnitude

        for candidate in Self.allCases {
            let c = candidate.rgb
            // Perceptually weighted Euclidean distance in sRGB space
            let dr = r - c.r
            let dg = g - c.g
            let db = b - c.b
            let dist = (2.0 * dr * dr) + (4.0 * dg * dg) + (3.0 * db * db)
            if dist < bestDistance {
                bestDistance = dist
                bestColor = candidate
            }
        }
        return bestColor
    }

    public static func from(hex: String) -> WardrobeColor {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            return .black
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return closest(toRed: r, green: g, blue: b)
    }

    /// Returns a 0.0 ... 1.0 harmony compatibility score between two wardrobe colors.
    public static func harmonyScore(between lhs: WardrobeColor, and rhs: WardrobeColor) -> Double {
        if lhs == rhs {
            return 0.85 // Monochrome styling works well
        }
        if lhs.family == .neutral || rhs.family == .neutral {
            return 1.0 // Neutrals pair effortlessly with everything
        }
        if lhs.family == rhs.family {
            return 0.88 // Same tonal family (e.g., camel + olive, navy + denim blue)
        }

        let pair: Set<WardrobeColor> = [lhs, rhs]
        // Classic timeless editorial pairings
        let timelessPairs: [Set<WardrobeColor>] = [
            [.navy, .camel], [.navy, .brown], [.navy, .burgundy], [.navy, .blush], [.navy, .mustard],
            [.blue, .camel], [.blue, .brown], [.blue, .terracotta], [.blue, .blush],
            [.olive, .camel], [.olive, .brown], [.olive, .terracotta], [.olive, .navy], [.olive, .burgundy],
            [.sage, .camel], [.sage, .brown], [.sage, .blush], [.sage, .navy],
            [.burgundy, .camel], [.burgundy, .blush], [.burgundy, .brown],
            [.terracotta, .camel], [.terracotta, .brown], [.terracotta, .sage]
        ]
        if timelessPairs.contains(pair) {
            return 0.92
        }

        // Clashing high-saturation pairs
        let clashingPairs: [Set<WardrobeColor>] = [
            [.terracotta, .burgundy],
            [.terracotta, .blush],
            [.mustard, .blush],
            [.burgundy, .mustard]
        ]
        if clashingPairs.contains(pair) {
            return 0.35
        }

        return 0.65
    }
}
