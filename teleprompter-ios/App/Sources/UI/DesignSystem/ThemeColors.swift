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
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.035, green: 0.051, blue: 0.086, alpha: 1.0) // #090D16
                : UIColor(red: 0.961, green: 0.969, blue: 0.984, alpha: 1.0) // #F5F7FB
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.067, green: 0.094, blue: 0.153, alpha: 1.0) // #111827
                : UIColor.white
        })
    }

    public static var elevatedSurface: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.102, green: 0.137, blue: 0.200, alpha: 1.0) // #1A2333
                : UIColor(red: 0.929, green: 0.941, blue: 0.969, alpha: 1.0)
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
}
