import SwiftUI
import UIKit

public enum ThemeColors {
    // Swiss Archival Precision Palette
    public static let brandPrimary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.231, green: 0.510, blue: 0.965, alpha: 1.0) // #3B82F6
            : UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1.0) // #1D4ED8 Archival Cobalt
    })

    public static let amberSeal = Color(red: 0.851, green: 0.467, blue: 0.024)      // #D97706 OCR Highlights
    public static let emeraldOffline = Color(red: 0.020, green: 0.588, blue: 0.412) // #059669 Offline / Encrypted
    public static let crimsonAlert = Color(red: 0.863, green: 0.149, blue: 0.149)   // #DC2626

    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.059, green: 0.067, blue: 0.082, alpha: 1.0) // #0F1115 Studio Ink
                : UIColor(red: 0.965, green: 0.961, blue: 0.945, alpha: 1.0) // #F6F5F1 Archival Paper
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.090, green: 0.102, blue: 0.129, alpha: 1.0) // #171A21
                : UIColor.white
        })
    }

    public static var secondarySurface: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.129, green: 0.145, blue: 0.184, alpha: 1.0)
                : UIColor(red: 0.925, green: 0.918, blue: 0.898, alpha: 1.0)
        })
    }

    public static var subtleBorder: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(white: 1.0, alpha: 0.10)
                : UIColor(white: 0.0, alpha: 0.08)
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
