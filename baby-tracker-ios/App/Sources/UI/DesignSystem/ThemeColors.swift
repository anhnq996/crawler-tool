import SwiftUI
import UIKit

public enum ThemeColors {
    // Warm Nursery Calm Palette — soothing Sage-Teal primary with low-glare dark nursery support
    public static let brandPrimary = Color(red: 0.051, green: 0.580, blue: 0.533) // #0D9488
    public static let brandAccent = Color(red: 0.078, green: 0.722, blue: 0.651)  // #14B8A6

    public static let feedingAmber = Color(red: 0.851, green: 0.467, blue: 0.024) // #D97706
    public static let sleepIndigo = Color(red: 0.388, green: 0.400, blue: 0.945)  // #6366F1
    public static let diaperSky = Color(red: 0.008, green: 0.518, blue: 0.780)    // #0284C7
    public static let pumpingRose = Color(red: 0.925, green: 0.282, blue: 0.600)  // #EC4899
    public static let growthEmerald = Color(red: 0.063, green: 0.725, blue: 0.506)// #10B981
    public static let alertCoral = Color(red: 0.937, green: 0.267, blue: 0.267)   // #EF4444

    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.020, green: 0.031, blue: 0.043, alpha: 1.0)
                    : UIColor(red: 0.059, green: 0.078, blue: 0.098, alpha: 1.0) // #0F1419 Night Nursery
            }
            return highContrast
                ? UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
                : UIColor(red: 0.984, green: 0.976, blue: 0.965, alpha: 1.0) // #FBF9F6 Warm Cream
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.071, green: 0.098, blue: 0.125, alpha: 1.0)
                    : UIColor(red: 0.094, green: 0.125, blue: 0.157, alpha: 1.0) // #182028
            }
            return UIColor.white
        })
    }

    public static var elevatedSurface: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.106, green: 0.145, blue: 0.184, alpha: 1.0)
                    : UIColor(red: 0.129, green: 0.169, blue: 0.212, alpha: 1.0) // #212B36
            }
            return highContrast
                ? UIColor(red: 0.922, green: 0.906, blue: 0.878, alpha: 1.0)
                : UIColor(red: 0.953, green: 0.941, blue: 0.922, alpha: 1.0) // #F3F0EB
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
