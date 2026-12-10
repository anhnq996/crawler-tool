import SwiftUI
import UIKit

/// Adaptive Light & Dark clinical-calm palette for PulseLog (Section 1.2 of 02-ux-and-architecture.md).
enum ThemeColors {
    // MARK: - Surfaces
    static let bgPrimary = Color(lightHex: "#F5F7FA", darkHex: "#0B0F17")
    static let bgElevated = Color(lightHex: "#FFFFFF", darkHex: "#151B26")
    static let bgSubtle = Color(lightHex: "#EAEFF5", darkHex: "#1F2735")
    static let hairlineBorder = Color(
        light: UIColor(hex: "#0F172A").withAlphaComponent(0.08),
        dark: UIColor(hex: "#FFFFFF").withAlphaComponent(0.11)
    )

    // MARK: - Typography
    static let textPrimary = Color(lightHex: "#0F172A", darkHex: "#F8FAFC")
    static let textSecondary = Color(lightHex: "#475569", darkHex: "#94A3B8")
    static let textTertiary = Color(
        light: UIColor(hex: "#64748B"),
        dark: UIColor(hex: "#94A3B8").withAlphaComponent(0.80)
    )

    // MARK: - Brand & Accents
    static let brandPrimary = Color(lightHex: "#1D4ED8", darkHex: "#60A5FA")
    static let brandTint = Color(
        light: UIColor(hex: "#EFF6FF"),
        dark: UIColor(hex: "#1E3A8A").withAlphaComponent(0.30)
    )
    static let diastolicTeal = Color(lightHex: "#0F766E", darkHex: "#2DD4BF")
    static let diastolicTealBg = Color(
        light: UIColor(hex: "#F0FDFA"),
        dark: UIColor(hex: "#134E4A").withAlphaComponent(0.30)
    )
    static let pulseRose = Color(lightHex: "#BE123C", darkHex: "#FB7185")

    // MARK: - Pro Accent
    static let proGold = Color(lightHex: "#B45309", darkHex: "#F59E0B")
    static let proGoldBg = Color(
        light: UIColor(hex: "#FEF3C7"),
        dark: UIColor(hex: "#78350F").withAlphaComponent(0.32)
    )

    // MARK: - AHA / ACC Blood Pressure Category Colors (High-Contrast)
    static let bpNormal = Color(lightHex: "#15803D", darkHex: "#4ADE80")
    static let bpNormalBg = Color(
        light: UIColor(hex: "#DCFCE7"),
        dark: UIColor(hex: "#14532D").withAlphaComponent(0.34)
    )

    static let bpElevated = Color(lightHex: "#A16207", darkHex: "#FACC15")
    static let bpElevatedBg = Color(
        light: UIColor(hex: "#FEF9C3"),
        dark: UIColor(hex: "#713F12").withAlphaComponent(0.34)
    )

    static let bpStage1 = Color(lightHex: "#C2410C", darkHex: "#FB923C")
    static let bpStage1Bg = Color(
        light: UIColor(hex: "#FFEDD5"),
        dark: UIColor(hex: "#7C2D12").withAlphaComponent(0.34)
    )

    static let bpStage2 = Color(lightHex: "#DC2626", darkHex: "#F87171")
    static let bpStage2Bg = Color(
        light: UIColor(hex: "#FEE2E2"),
        dark: UIColor(hex: "#7F1D1D").withAlphaComponent(0.34)
    )

    static let bpCrisis = Color(lightHex: "#991B1B", darkHex: "#EF4444")
    static let bpCrisisBg = Color(
        light: UIColor(hex: "#FECACA"),
        dark: UIColor(hex: "#7F1D1D").withAlphaComponent(0.46)
    )

    static let lowBP = Color(lightHex: "#0369A1", darkHex: "#38BDF8")
    static let lowBPBg = Color(
        light: UIColor(hex: "#E0F2FE"),
        dark: UIColor(hex: "#0C4A6E").withAlphaComponent(0.34)
    )

    // MARK: - Category Helpers
    static func foreground(for category: BPCategory) -> Color {
        switch category {
        case .normal: return bpNormal
        case .elevated: return bpElevated
        case .stage1: return bpStage1
        case .stage2: return bpStage2
        case .crisis: return bpCrisis
        }
    }

    static func background(for category: BPCategory) -> Color {
        switch category {
        case .normal: return bpNormalBg
        case .elevated: return bpElevatedBg
        case .stage1: return bpStage1Bg
        case .stage2: return bpStage2Bg
        case .crisis: return bpCrisisBg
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
            let isDark = traits.userInterfaceStyle == .dark
            let isHighContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            let base = isDark ? dark : light
            guard isHighContrast else { return base }
            var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            if base.getHue(&h, saturation: &s, brightness: &b, alpha: &a) {
                let adjustedBrightness = isDark ? min(1.0, b * 1.12) : max(0.0, b * 0.85)
                return UIColor(hue: h, saturation: min(1.0, s * 1.08), brightness: adjustedBrightness, alpha: max(a, isDark ? 0.92 : a))
            }
            return base
        })
    }

    init(lightHex: String, darkHex: String) {
        self.init(light: UIColor(hex: lightHex), dark: UIColor(hex: darkHex))
    }
}
