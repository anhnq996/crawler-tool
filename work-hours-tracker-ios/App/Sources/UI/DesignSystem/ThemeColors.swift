import SwiftUI
import UIKit

public enum ThemeColors {
    public static let brandPrimary = Color(red: 0.059, green: 0.463, blue: 0.431) // #0F766E Deep Ledger Teal
    public static let brandAccent = Color(red: 0.051, green: 0.580, blue: 0.533)  // #0D9488

    public static let statusActive = Color(red: 0.020, green: 0.588, blue: 0.412) // #059669
    public static let statusBreak = Color(red: 0.851, green: 0.467, blue: 0.024)  // #D97706
    public static let statusOvertime = Color(red: 0.918, green: 0.345, blue: 0.047) // #EA580C
    public static let statusDanger = Color(red: 0.863, green: 0.149, blue: 0.149) // #DC2626

    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.043, green: 0.067, blue: 0.094, alpha: 1.0) // #0B1118
                : UIColor(red: 0.957, green: 0.969, blue: 0.976, alpha: 1.0) // #F4F7F9
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.075, green: 0.114, blue: 0.153, alpha: 1.0) // #131D27
                : UIColor.white
        })
    }

    public static var elevatedSurface: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.110, green: 0.161, blue: 0.216, alpha: 1.0) // #1C2937
                : UIColor(red: 0.922, green: 0.945, blue: 0.961, alpha: 1.0)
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

    public static func color(for state: ShiftClockState) -> Color {
        switch state {
        case .idle: return brandPrimary
        case .clockedIn: return statusActive
        case .onBreak: return statusBreak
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
