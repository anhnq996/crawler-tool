import SwiftUI
import UIKit

public enum ThemeColors {
    public static let brandPrimary = Color(red: 0.310, green: 0.275, blue: 0.898) // #4F46E5 Studio Indigo
    public static let brandAccent = Color(red: 0.024, green: 0.714, blue: 0.831)  // #06B6D4 Lens Cyan

    public static let recordCrimson = Color(red: 0.937, green: 0.267, blue: 0.267) // #EF4444
    public static let voiceEmerald = Color(red: 0.063, green: 0.725, blue: 0.506)  // #10B981
    public static let cueAmber = Color(red: 0.961, green: 0.620, blue: 0.043)      // #F59E0B

    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor.black
                    : UIColor(red: 0.035, green: 0.051, blue: 0.086, alpha: 1.0) // #090D16
            } else {
                return highContrast
                    ? UIColor.systemBackground
                    : UIColor(red: 0.961, green: 0.969, blue: 0.984, alpha: 1.0) // #F5F7FB
            }
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.043, green: 0.063, blue: 0.106, alpha: 1.0)
                    : UIColor(red: 0.067, green: 0.094, blue: 0.153, alpha: 1.0) // #111827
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
                    ? UIColor(red: 0.130, green: 0.173, blue: 0.251, alpha: 1.0)
                    : UIColor(red: 0.102, green: 0.137, blue: 0.200, alpha: 1.0) // #1A2333
            } else {
                return highContrast
                    ? UIColor(red: 0.880, green: 0.900, blue: 0.945, alpha: 1.0)
                    : UIColor(red: 0.929, green: 0.941, blue: 0.969, alpha: 1.0)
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
}
