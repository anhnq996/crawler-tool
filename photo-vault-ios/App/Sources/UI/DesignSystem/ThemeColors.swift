import SwiftUI
import UIKit

public enum ThemeColors {
    public static let brandPrimary = Color(red: 0.008, green: 0.518, blue: 0.780) // #0284C7
    public static let brandAccent = Color(red: 0.055, green: 0.647, blue: 0.914)  // #0EA5E9

    public static let shieldEmerald = Color(red: 0.063, green: 0.725, blue: 0.506) // #10B981
    public static let amberWarning = Color(red: 0.961, green: 0.620, blue: 0.043)  // #F59E0B
    public static let crimsonAlert = Color(red: 0.937, green: 0.267, blue: 0.267)  // #EF4444
    public static let curtainSurface = Color(red: 0.039, green: 0.055, blue: 0.078) // #0A0E14

    public static var curtainUIColor: UIColor {
        UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            return highContrast
                ? UIColor(red: 0.016, green: 0.024, blue: 0.039, alpha: 1.0)
                : UIColor(red: 0.039, green: 0.055, blue: 0.078, alpha: 1.0)
        }
    }

    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor.black
                    : UIColor(red: 0.039, green: 0.055, blue: 0.078, alpha: 1.0) // #0A0E14
            } else {
                return highContrast
                    ? UIColor.systemBackground
                    : UIColor(red: 0.957, green: 0.969, blue: 0.980, alpha: 1.0) // #F4F7FA
            }
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.047, green: 0.067, blue: 0.098, alpha: 1.0)
                    : UIColor(red: 0.071, green: 0.094, blue: 0.133, alpha: 1.0) // #121822
            } else {
                return UIColor.white
            }
        })
    }

    public static var elevatedSurface: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.078, green: 0.110, blue: 0.165, alpha: 1.0)
                    : UIColor(red: 0.102, green: 0.137, blue: 0.196, alpha: 1.0) // #1A2332
            } else {
                return highContrast
                    ? UIColor.secondarySystemBackground
                    : UIColor(red: 0.922, green: 0.941, blue: 0.965, alpha: 1.0)
            }
        })
    }

    public static var subtleBorder: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return UIColor(white: 1.0, alpha: highContrast ? 0.24 : 0.09)
            } else {
                return UIColor(white: 0.0, alpha: highContrast ? 0.22 : 0.08)
            }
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
