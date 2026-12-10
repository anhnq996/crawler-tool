import SwiftUI
import UIKit

/// Warm editorial minimalist Light & Dark color palette for ClosetCraft
/// (Section 1.2 of docs/02-ux-and-architecture.md).
enum ThemeColors {
    // MARK: - Surfaces
    static let bgPrimary = Color(
        light: UIColor(hex: "#FAF8F5"),
        dark: UIColor(hex: "#11100F"),
        highContrastLight: UIColor.systemBackground,
        highContrastDark: UIColor.black
    )
    static let bgElevated = Color(lightHex: "#FFFFFF", darkHex: "#1C1A18")
    static let bgSubtle = Color(
        light: UIColor(hex: "#F1ECE6"),
        dark: UIColor(hex: "#272421"),
        highContrastLight: UIColor(hex: "#E4DDD5"),
        highContrastDark: UIColor(hex: "#312D29")
    )
    static let hairlineBorder = Color(
        light: UIColor(hex: "#1C1917").withAlphaComponent(0.08),
        dark: UIColor(hex: "#FFFFFF").withAlphaComponent(0.10),
        highContrastLight: UIColor(hex: "#1C1917").withAlphaComponent(0.24),
        highContrastDark: UIColor(hex: "#FFFFFF").withAlphaComponent(0.26)
    )

    // MARK: - Typography
    static let textPrimary = Color(lightHex: "#1C1917", darkHex: "#F7F4EF")
    static let textSecondary = Color(
        light: UIColor(hex: "#57534E"),
        dark: UIColor(hex: "#A8A29E"),
        highContrastLight: UIColor(hex: "#292524"),
        highContrastDark: UIColor(hex: "#E7E5E4")
    )
    static let textTertiary = Color(
        light: UIColor(hex: "#78716C"),
        dark: UIColor(hex: "#78716C"),
        highContrastLight: UIColor(hex: "#44403C"),
        highContrastDark: UIColor(hex: "#D6D3D1")
    )

    // MARK: - Editorial Terracotta Accent
    static let accentPrimary = Color(lightHex: "#9A4D32", darkHex: "#E09172")
    static let accentTint = Color(
        light: UIColor(hex: "#F8EBE6"),
        dark: UIColor(hex: "#4A2518").withAlphaComponent(0.45)
    )

    // MARK: - Semantic Wardrobe Status
    static let statusClean = Color(lightHex: "#2F6F4E", darkHex: "#63B58A")
    static let statusCleanBg = Color(
        light: UIColor(hex: "#ECF6F0"),
        dark: UIColor(hex: "#143726").withAlphaComponent(0.45)
    )

    static let statusLaundry = Color(lightHex: "#B45309", darkHex: "#F59E0B")
    static let statusLaundryBg = Color(
        light: UIColor(hex: "#FEF3C7"),
        dark: UIColor(hex: "#78350F").withAlphaComponent(0.35)
    )

    static let statusUnworn = Color(lightHex: "#9F1239", darkHex: "#FB7185")
    static let statusUnwornBg = Color(
        light: UIColor(hex: "#FFE4E6"),
        dark: UIColor(hex: "#881337").withAlphaComponent(0.35)
    )

    // MARK: - Pro Highlight
    static let proGold = Color(lightHex: "#A16207", darkHex: "#FBBF24")
    static let proGoldBg = Color(
        light: UIColor(hex: "#FEF3C7"),
        dark: UIColor(hex: "#713F12").withAlphaComponent(0.38)
    )

    // MARK: - Category Chart Palette
    static func color(for category: ClothingCategory) -> Color {
        switch category {
        case .tops: return Color(lightHex: "#9A4D32", darkHex: "#E09172")
        case .bottoms: return Color(lightHex: "#1F3251", darkHex: "#6E90C4")
        case .dresses: return Color(lightHex: "#5E6B47", darkHex: "#9CAF88")
        case .outerwear: return Color(lightHex: "#B88A58", darkHex: "#D9B282")
        case .shoes: return Color(lightHex: "#6E4B3A", darkHex: "#B88E78")
        case .accessories: return Color(lightHex: "#722F37", darkHex: "#D17B86")
        }
    }
}

// MARK: - Color Hex & Adaptive Extensions

extension UIColor {
    convenience init(hex: String, alpha: CGFloat = 1.0) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b, a: UInt64
        switch cleaned.count {
        case 3:
            (r, g, b, a) = (
                ((int >> 8) & 0xF) * 17,
                ((int >> 4) & 0xF) * 17,
                (int & 0xF) * 17,
                255
            )
        case 6:
            (r, g, b, a) = (
                (int >> 16) & 0xFF,
                (int >> 8) & 0xFF,
                int & 0xFF,
                255
            )
        case 8:
            (r, g, b, a) = (
                (int >> 24) & 0xFF,
                (int >> 16) & 0xFF,
                (int >> 8) & 0xFF,
                int & 0xFF
            )
        default:
            (r, g, b, a) = (154, 77, 50, 255)
        }
        self.init(
            red: CGFloat(r) / 255.0,
            green: CGFloat(g) / 255.0,
            blue: CGFloat(b) / 255.0,
            alpha: (CGFloat(a) / 255.0) * alpha
        )
    }
}

extension Color {
    init(hex: String, alpha: Double = 1.0) {
        self.init(uiColor: UIColor(hex: hex, alpha: CGFloat(alpha)))
    }

    init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    init(
        light: UIColor,
        dark: UIColor,
        highContrastLight: UIColor,
        highContrastDark: UIColor
    ) {
        self.init(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast ? highContrastDark : dark
            }
            return highContrast ? highContrastLight : light
        })
    }

    init(lightHex: String, darkHex: String) {
        self.init(light: UIColor(hex: lightHex), dark: UIColor(hex: darkHex))
    }
}
