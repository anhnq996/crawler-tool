import SwiftUI
import UIKit

public enum ThemeColors {
    public static let brandPrimary = Color(red: 0.357, green: 0.373, blue: 0.937)  // #5B5FEF Twilight Indigo
    public static let brandAccent = Color(red: 0.220, green: 0.741, blue: 0.973)   // #38BDF8 Moonlight Cyan
    public static let brandLavender = Color(red: 0.506, green: 0.549, blue: 0.973) // #818CF8 Soft Lavender

    public static let statusActive = Color(red: 0.063, green: 0.725, blue: 0.506)  // #10B981 Sage Emerald
    public static let statusWarning = Color(red: 0.961, green: 0.620, blue: 0.043) // #F59E0B Warm Amber
    public static let statusDanger = Color(red: 0.937, green: 0.267, blue: 0.267)  // #EF4444 Rose Crimson

    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor.black
                    : UIColor(red: 0.027, green: 0.043, blue: 0.078, alpha: 1.0) // #070B14 Midnight
            }
            return highContrast
                ? UIColor.systemGroupedBackground
                : UIColor(red: 0.953, green: 0.965, blue: 0.984, alpha: 1.0) // #F3F6FB Soft Mist
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.078, green: 0.110, blue: 0.180, alpha: 1.0)
                    : UIColor(red: 0.063, green: 0.090, blue: 0.149, alpha: 1.0) // #101726 Deep Nightstand
            }
            return UIColor.white
        })
    }

    public static var elevatedSurface: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.125, green: 0.173, blue: 0.275, alpha: 1.0)
                    : UIColor(red: 0.094, green: 0.133, blue: 0.212, alpha: 1.0) // #182236
            }
            return highContrast
                ? UIColor(red: 0.855, green: 0.882, blue: 0.929, alpha: 1.0)
                : UIColor(red: 0.918, green: 0.937, blue: 0.969, alpha: 1.0)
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

    public static func color(for soundType: ProceduralSoundType) -> Color {
        fromHex(soundType.accentColorHex, fallback: brandPrimary)
    }
}
