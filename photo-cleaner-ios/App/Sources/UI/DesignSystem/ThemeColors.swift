import SwiftUI
import UIKit

public enum ThemeColors {
    public static let brandPrimary = Color(red: 0.310, green: 0.275, blue: 0.898)    // Royal Indigo #4F46E5
    public static let keepEmerald = Color(red: 0.063, green: 0.725, blue: 0.506)     // Mint Emerald #10B981
    public static let stageCoral = Color(red: 0.957, green: 0.247, blue: 0.369)      // Vibrant Coral #F43F5E
    public static let warningAmber = Color(red: 0.961, green: 0.620, blue: 0.043)    // Amber Gold #F59E0B
    public static let skyBlue = Color(red: 0.055, green: 0.647, blue: 0.914)         // Sky Cyan #0EA5E9

    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.051, green: 0.059, blue: 0.078, alpha: 1.0)     // Deep Graphite #0D0F14
                : UIColor(red: 0.973, green: 0.976, blue: 0.980, alpha: 1.0)     // Warm Ivory #F8F9FA
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.086, green: 0.102, blue: 0.137, alpha: 1.0)     // #161A23
                : UIColor.white
        })
    }

    public static var subtleSurface: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.118, green: 0.141, blue: 0.188, alpha: 1.0)
                : UIColor(red: 0.937, green: 0.949, blue: 0.965, alpha: 1.0)
        })
    }

    public static var subtleBorder: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(white: 1.0, alpha: 0.09)
                : UIColor(white: 0.0, alpha: 0.07)
        })
    }

    public static var textPrimary: Color { Color.primary }
    public static var textSecondary: Color { Color.secondary }

    public static func color(for category: CleanerCategory) -> Color {
        switch category {
        case .exactDuplicates:
            return brandPrimary
        case .similarBursts:
            return Color(red: 0.388, green: 0.400, blue: 0.945)
        case .blurryPhotos:
            return warningAmber
        case .screenshots:
            return skyBlue
        case .largeVideos:
            return stageCoral
        }
    }
}
