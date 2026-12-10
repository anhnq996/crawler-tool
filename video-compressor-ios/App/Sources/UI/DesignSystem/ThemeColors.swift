import SwiftUI
import UIKit

public enum ThemeColors {
    public static let brandPrimary = Color(red: 0.310, green: 0.275, blue: 0.898) // #4F46E5
    public static let brandAccent = Color(red: 0.220, green: 0.741, blue: 0.973)  // #38BDF8
    public static let savingsEmerald = Color(red: 0.063, green: 0.725, blue: 0.506) // #10B981
    public static let customAmber = Color(red: 0.961, green: 0.620, blue: 0.043)    // #F59E0B
    public static let statusError = Color(red: 0.937, green: 0.267, blue: 0.267)    // #EF4444

    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor.black
                    : UIColor(red: 0.047, green: 0.059, blue: 0.086, alpha: 1.0)
            }
            return highContrast
                ? UIColor.systemGroupedBackground
                : UIColor(red: 0.953, green: 0.961, blue: 0.980, alpha: 1.0)
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.075, green: 0.094, blue: 0.137, alpha: 1.0)
                    : UIColor(red: 0.086, green: 0.106, blue: 0.149, alpha: 1.0)
            }
            return UIColor.white
        })
    }

    public static var elevatedSurface: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.145, green: 0.176, blue: 0.243, alpha: 1.0)
                    : UIColor(red: 0.129, green: 0.157, blue: 0.216, alpha: 1.0)
            }
            return highContrast
                ? UIColor(red: 0.855, green: 0.878, blue: 0.925, alpha: 1.0)
                : UIColor(red: 0.918, green: 0.933, blue: 0.965, alpha: 1.0)
        })
    }

    public static var subtleBorder: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return UIColor(white: 1.0, alpha: highContrast ? 0.24 : 0.10)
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
