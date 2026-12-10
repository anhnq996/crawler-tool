import SwiftUI
import UIKit

public enum ThemeColors {
    public static let brandPrimary = Color(red: 0.008, green: 0.518, blue: 0.780) // #0284C7
    public static let brandAccent = Color(red: 0.055, green: 0.647, blue: 0.914)  // #0EA5E9

    public static let zoneQuiet = Color(red: 0.063, green: 0.725, blue: 0.506)    // #10B981
    public static let zoneModerate = Color(red: 0.055, green: 0.647, blue: 0.914) // #0EA5E9
    public static let zoneLoud = Color(red: 0.961, green: 0.620, blue: 0.043)     // #F59E0B
    public static let zoneHazardous = Color(red: 0.976, green: 0.451, blue: 0.086)// #F97316
    public static let zoneExtreme = Color(red: 0.937, green: 0.267, blue: 0.267)  // #EF4444

    public static let statusConnected = zoneQuiet
    public static let statusWarning = zoneLoud
    public static let statusDanger = zoneExtreme

    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor.black
                    : UIColor(red: 0.043, green: 0.063, blue: 0.094, alpha: 1.0) // #0B1018
            }
            return highContrast
                ? UIColor.systemGroupedBackground
                : UIColor(red: 0.957, green: 0.969, blue: 0.980, alpha: 1.0) // #F4F7FA
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.094, green: 0.133, blue: 0.188, alpha: 1.0)
                    : UIColor(red: 0.075, green: 0.106, blue: 0.149, alpha: 1.0) // #131B26
            }
            return UIColor.white
        })
    }

    public static var elevatedSurface: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.137, green: 0.192, blue: 0.271, alpha: 1.0)
                    : UIColor(red: 0.106, green: 0.149, blue: 0.212, alpha: 1.0) // #1B2636
            }
            return highContrast
                ? UIColor(red: 0.859, green: 0.886, blue: 0.925, alpha: 1.0)
                : UIColor(red: 0.922, green: 0.941, blue: 0.965, alpha: 1.0)
        })
    }

    public static var subtleBorder: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return UIColor(white: 1.0, alpha: highContrast ? 0.24 : 0.09)
            }
            return UIColor(white: 0.0, alpha: highContrast ? 0.22 : 0.08)
        })
    }

    public static var textPrimary: Color { Color.primary }
    public static var textSecondary: Color { Color.secondary }

    public static func color(for zone: NoiseExposureZone) -> Color {
        switch zone {
        case .quiet: return zoneQuiet
        case .moderate: return zoneModerate
        case .loud: return zoneLoud
        case .hazardous: return zoneHazardous
        case .extreme: return zoneExtreme
        }
    }

    public static func fromHex(_ hex: String, fallback: Color = brandPrimary) -> Color {
        let cleaned = hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            return fallback
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }
}
