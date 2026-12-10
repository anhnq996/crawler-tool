import SwiftUI
import UIKit

public enum ThemeColors {
    // Radar Sonar palette: Electric Cyan + Sonar Blue + Thermal Proximity Ramp
    public static let brandPrimary = Color(red: 0.024, green: 0.714, blue: 0.831) // #06B6D4
    public static let brandSecondary = Color(red: 0.231, green: 0.510, blue: 0.965) // #3B82F6

    public static let zoneCold = Color(red: 0.220, green: 0.741, blue: 0.973) // #38BDF8
    public static let zoneWarm = Color(red: 0.961, green: 0.620, blue: 0.043) // #F59E0B
    public static let zoneHot = Color(red: 0.976, green: 0.451, blue: 0.086) // #F97316
    public static let zoneFound = Color(red: 0.063, green: 0.725, blue: 0.506) // #10B981
    public static let alertRed = Color(red: 0.937, green: 0.267, blue: 0.267) // #EF4444

    // Midnight Navy dark canvas / Arctic Slate light canvas with Increase Contrast support
    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor.black
                    : UIColor(red: 0.027, green: 0.051, blue: 0.094, alpha: 1.0) // #070D18
            }
            return highContrast
                ? UIColor.systemGroupedBackground
                : UIColor(red: 0.953, green: 0.969, blue: 0.984, alpha: 1.0) // #F3F7FB
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.078, green: 0.122, blue: 0.212, alpha: 1.0)
                    : UIColor(red: 0.055, green: 0.090, blue: 0.161, alpha: 1.0) // #0E1729
            }
            return UIColor.white
        })
    }

    public static var elevatedSurface: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.118, green: 0.176, blue: 0.286, alpha: 1.0)
                    : UIColor(red: 0.086, green: 0.133, blue: 0.220, alpha: 1.0) // #162238
            }
            return highContrast
                ? UIColor(red: 0.855, green: 0.894, blue: 0.941, alpha: 1.0)
                : UIColor(red: 0.910, green: 0.941, blue: 0.973, alpha: 1.0)
        })
    }

    public static var subtleBorder: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return UIColor(red: 0.220, green: 0.741, blue: 0.973, alpha: highContrast ? 0.34 : 0.16)
            }
            return UIColor(red: 0.055, green: 0.090, blue: 0.161, alpha: highContrast ? 0.22 : 0.08)
        })
    }

    public static var textPrimary: Color { Color.primary }
    public static var textSecondary: Color { Color.secondary }

    public static func color(for zone: ProximityZone) -> Color {
        switch zone {
        case .cold: return zoneCold
        case .warm: return zoneWarm
        case .hot: return zoneHot
        case .found: return zoneFound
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
