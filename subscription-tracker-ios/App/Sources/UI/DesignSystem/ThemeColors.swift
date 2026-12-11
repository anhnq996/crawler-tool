import SwiftUI
import UIKit

/// Adaptive Light & Dark semantic palette for SubWard (Section 2.1 of 03-final-plan.md).
enum ThemeColors {
    // MARK: - Surfaces
    static let bgPrimary = Color(lightHex: "#F6F8FB", darkHex: "#0B0E14")
    static let bgElevated = Color(lightHex: "#FFFFFF", darkHex: "#151922")
    static let bgSubtle = Color(lightHex: "#ECEFF5", darkHex: "#1E2430")
    static let hairlineBorder = Color(light: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        return UIColor(hex: "#0F172A").withAlphaComponent(highContrast ? 0.22 : 0.07)
    }, dark: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        return UIColor(hex: "#FFFFFF").withAlphaComponent(highContrast ? 0.26 : 0.10)
    })

    // MARK: - Typography
    static let textPrimary = Color(lightHex: "#0F172A", darkHex: "#F8FAFC")
    static let textSecondary = Color(light: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        return UIColor(hex: highContrast ? "#1E293B" : "#475569")
    }, dark: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        return UIColor(hex: highContrast ? "#CBD5E1" : "#94A3B8")
    })
    static let textTertiary = Color(light: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        return UIColor(hex: highContrast ? "#334155" : "#64748B")
    }, dark: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        return UIColor(hex: highContrast ? "#94A3B8" : "#64748B")
    })

    // MARK: - Brand
    static let brandPrimary = Color(lightHex: "#1D4ED8", darkHex: "#60A5FA")
    static let brandTint = Color(
        light: UIColor(hex: "#EFF6FF"),
        dark: UIColor(hex: "#1E3A8A").withAlphaComponent(0.30)
    )

    // MARK: - Semantic Urgency
    static let urgencyCritical = Color(lightHex: "#DC2626", darkHex: "#F87171")
    static let urgencyCriticalBg = Color(
        light: UIColor(hex: "#FEF2F2"),
        dark: UIColor(hex: "#7F1D1D").withAlphaComponent(0.30)
    )

    static let urgencyWarning = Color(lightHex: "#D97706", darkHex: "#FBBF24")
    static let urgencyWarningBg = Color(
        light: UIColor(hex: "#FFFBEB"),
        dark: UIColor(hex: "#78350F").withAlphaComponent(0.28)
    )

    static let urgencyUpcoming = Color(lightHex: "#0284C7", darkHex: "#38BDF8")
    static let urgencyUpcomingBg = Color(
        light: UIColor(hex: "#F0F9FF"),
        dark: UIColor(hex: "#0C4A6E").withAlphaComponent(0.28)
    )

    static let urgencySafe = Color(lightHex: "#059669", darkHex: "#34D399")
    static let urgencySafeBg = Color(
        light: UIColor(hex: "#ECFDF5"),
        dark: UIColor(hex: "#064E3B").withAlphaComponent(0.30)
    )

    // MARK: - Pro Accent
    static let proGold = Color(lightHex: "#B45309", darkHex: "#F59E0B")
    static let proGoldBg = Color(
        light: UIColor(hex: "#FEF3C7"),
        dark: UIColor(hex: "#78350F").withAlphaComponent(0.32)
    )

    // MARK: - Helpers for UrgencyLevel
    static func foreground(for urgency: UrgencyLevel) -> Color {
        switch urgency {
        case .critical: return urgencyCritical
        case .warning: return urgencyWarning
        case .upcoming: return urgencyUpcoming
        case .safe: return urgencySafe
        }
    }

    static func background(for urgency: UrgencyLevel) -> Color {
        switch urgency {
        case .critical: return urgencyCriticalBg
        case .warning: return urgencyWarningBg
        case .upcoming: return urgencyUpcomingBg
        case .safe: return urgencySafeBg
        }
    }

    /// High-contrast foreground color for text/icons placed on top of filled urgency buttons.
    /// Uses white on deep Light Mode fills and dark ink on bright Dark Mode amber/coral fills (>= 4.5:1 WCAG AA).
    static func onUrgencyForeground(for urgency: UrgencyLevel) -> Color {
        switch urgency {
        case .critical, .warning, .upcoming, .safe:
            return Color(lightHex: "#FFFFFF", darkHex: "#141008")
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
            (r, g, b, a) = (29, 78, 216, 255)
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

    init(lightHex: String, darkHex: String) {
        self.init(light: UIColor(hex: lightHex), dark: UIColor(hex: darkHex))
    }
}
