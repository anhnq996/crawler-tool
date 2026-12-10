import SwiftUI
import UIKit

public enum ThemeColors {
    // Swiss Archival Precision Palette (with Dark Mode & High-Contrast support)
    public static let brandPrimary = Color(uiColor: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return highContrast
                ? UIColor(red: 0.376, green: 0.647, blue: 0.980, alpha: 1.0) // #60A5FA High-Contrast Blue
                : UIColor(red: 0.231, green: 0.510, blue: 0.965, alpha: 1.0) // #3B82F6
        }
        return highContrast
            ? UIColor(red: 0.086, green: 0.239, blue: 0.690, alpha: 1.0) // #163DB0 High-Contrast Cobalt
            : UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1.0) // #1D4ED8 Archival Cobalt
    })

    public static let amberSeal = Color(uiColor: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1.0) // #F59E0B
        }
        return highContrast
            ? UIColor(red: 0.706, green: 0.325, blue: 0.035, alpha: 1.0) // #B45309
            : UIColor(red: 0.851, green: 0.467, blue: 0.024, alpha: 1.0) // #D97706 OCR Highlights
    })

    public static let emeraldOffline = Color(uiColor: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.063, green: 0.725, blue: 0.506, alpha: 1.0) // #10B981
        }
        return highContrast
            ? UIColor(red: 0.016, green: 0.471, blue: 0.341, alpha: 1.0) // #047857
            : UIColor(red: 0.020, green: 0.588, blue: 0.412, alpha: 1.0) // #059669 Offline / Encrypted
    })

    public static let crimsonAlert = Color(uiColor: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.973, green: 0.443, blue: 0.443, alpha: 1.0) // #F87171
        }
        return highContrast
            ? UIColor(red: 0.725, green: 0.110, blue: 0.110, alpha: 1.0) // #B91C1C
            : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1.0) // #DC2626
    })

    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor.black
                    : UIColor(red: 0.059, green: 0.067, blue: 0.082, alpha: 1.0) // #0F1115 Studio Ink
            }
            return highContrast
                ? UIColor.systemGroupedBackground
                : UIColor(red: 0.965, green: 0.961, blue: 0.945, alpha: 1.0) // #F6F5F1 Archival Paper
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.110, green: 0.125, blue: 0.165, alpha: 1.0)
                    : UIColor(red: 0.090, green: 0.102, blue: 0.129, alpha: 1.0) // #171A21
            }
            return UIColor.white
        })
    }

    public static var secondarySurface: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.165, green: 0.184, blue: 0.235, alpha: 1.0)
                    : UIColor(red: 0.129, green: 0.145, blue: 0.184, alpha: 1.0)
            }
            return highContrast
                ? UIColor(red: 0.867, green: 0.859, blue: 0.835, alpha: 1.0)
                : UIColor(red: 0.925, green: 0.918, blue: 0.898, alpha: 1.0)
        })
    }

    public static var subtleBorder: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return UIColor(white: 1.0, alpha: highContrast ? 0.26 : 0.10)
            }
            return UIColor(white: 0.0, alpha: highContrast ? 0.24 : 0.08)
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
