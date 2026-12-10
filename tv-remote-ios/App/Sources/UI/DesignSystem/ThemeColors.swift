import SwiftUI
import UIKit

public enum ThemeColors {
    public static let brandPrimary = Color(red: 0.31, green: 0.39, blue: 0.96)
    public static let brandAccent = Color(red: 0.12, green: 0.72, blue: 0.89)

    public static let statusConnected = Color(red: 0.13, green: 0.77, blue: 0.37)
    public static let statusConnecting = Color(red: 0.96, green: 0.62, blue: 0.04)
    public static let statusDisconnected = Color(red: 0.94, green: 0.27, blue: 0.27)
    public static let powerRed = Color(red: 0.92, green: 0.24, blue: 0.24)

    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.055, green: 0.067, blue: 0.090, alpha: 1.0)
                : UIColor(red: 0.953, green: 0.961, blue: 0.980, alpha: 1.0)
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.094, green: 0.114, blue: 0.153, alpha: 1.0)
                : UIColor.white
        })
    }

    public static var remoteKeySurface: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.137, green: 0.165, blue: 0.220, alpha: 1.0)
                : UIColor(red: 0.914, green: 0.929, blue: 0.957, alpha: 1.0)
        })
    }

    public static var remoteKeyPressed: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.20, green: 0.24, blue: 0.32, alpha: 1.0)
                : UIColor(red: 0.84, green: 0.87, blue: 0.92, alpha: 1.0)
        })
    }

    public static var subtleBorder: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(white: 1.0, alpha: 0.09)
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
