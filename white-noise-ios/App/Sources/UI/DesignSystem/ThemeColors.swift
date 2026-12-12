import SwiftUI
import UIKit

public enum ThemeColors {
    public static let brandPrimary = Color(red: 0.357, green: 0.373, blue: 0.937)  // #5B5FEF Twilight Indigo
    public static let brandAccent = Color(red: 0.220, green: 0.741, blue: 0.973)   // #38BDF8 Moonlight Cyan
    public static let brandLavender = Color(red: 0.506, green: 0.549, blue: 0.973) // #818CF8 Soft Lavender

    /// High-contrast indigo for text, icons, and tint accents on `appBackground` / `cardBackground`.
    public static var brandTint: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.647, green: 0.706, blue: 0.988, alpha: 1.0) // #A5B4FC
                    : UIColor(red: 0.506, green: 0.549, blue: 0.973, alpha: 1.0) // #818CF8
            }
            return highContrast
                ? UIColor(red: 0.263, green: 0.220, blue: 0.792, alpha: 1.0) // #4338CA
                : UIColor(red: 0.357, green: 0.373, blue: 0.937, alpha: 1.0) // #5B5FEF
        })
    }

    /// Adaptive emerald for text, icons, and badges with >= 4.5:1 contrast in both Light and Dark modes.
    public static var statusActive: Color {
        Color(uiColor: UIColor { traits in
            if traits.userInterfaceStyle == .dark {
                return UIColor(red: 0.204, green: 0.827, blue: 0.600, alpha: 1.0) // #34D399
            }
            return UIColor(red: 0.016, green: 0.471, blue: 0.341, alpha: 1.0) // #047857
        })
    }

    /// Rich emerald fill for solid buttons carrying white foreground labels.
    public static let statusActiveButton = Color(red: 0.020, green: 0.588, blue: 0.412) // #059669

    public static var statusWarning: Color {
        Color(uiColor: UIColor { traits in
            if traits.userInterfaceStyle == .dark {
                return UIColor(red: 0.984, green: 0.749, blue: 0.141, alpha: 1.0) // #FBBF24
            }
            return UIColor(red: 0.706, green: 0.325, blue: 0.035, alpha: 1.0) // #B45309
        })
    }

    public static var statusDanger: Color {
        Color(uiColor: UIColor { traits in
            if traits.userInterfaceStyle == .dark {
                return UIColor(red: 0.973, green: 0.443, blue: 0.443, alpha: 1.0) // #F87171
            }
            return UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1.0) // #DC2626
        })
    }

    public static var appBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor.black
                    : UIColor(red: 0.027, green: 0.043, blue: 0.078, alpha: 1.0) // #070B14 Midnight
            }
            return highContrast
                ? UIColor.systemGroupedBackground
                : UIColor(red: 0.953, green: 0.965, blue: 0.984, alpha: 1.0) // #F3F6FB Soft Mist
        })
    }

    public static var cardBackground: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.078, green: 0.110, blue: 0.180, alpha: 1.0)
                    : UIColor(red: 0.063, green: 0.090, blue: 0.149, alpha: 1.0) // #101726 Deep Nightstand
            }
            return UIColor.white
        })
    }

    public static var elevatedSurface: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return highContrast
                    ? UIColor(red: 0.125, green: 0.173, blue: 0.275, alpha: 1.0)
                    : UIColor(red: 0.094, green: 0.133, blue: 0.212, alpha: 1.0) // #182236
            }
            return highContrast
                ? UIColor(red: 0.855, green: 0.882, blue: 0.929, alpha: 1.0)
                : UIColor(red: 0.918, green: 0.937, blue: 0.969, alpha: 1.0)
        })
    }

    public static var subtleBorder: Color {
        Color(uiColor: UIColor { traits in
            let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            if traits.userInterfaceStyle == .dark {
                return UIColor(white: 1.0, alpha: highContrast ? 0.24 : 0.09)
            }
            return UIColor(white: 0.0, alpha: highContrast ? 0.22 : 0.08)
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

    public static func color(for soundType: ProceduralSoundType) -> Color {
        fromHex(soundType.accentColorHex, fallback: brandPrimary)
    }

    /// Adaptive tint for text labels on `cardBackground` so light pastel sound accents stay legible in Light Mode.
    public static func readableColor(for soundType: ProceduralSoundType) -> Color {
        Color(uiColor: UIColor { traits in
            if traits.userInterfaceStyle == .dark {
                return UIColor(color(for: soundType))
            }
            switch soundType {
            case .whiteNoise: return UIColor(red: 0.278, green: 0.333, blue: 0.412, alpha: 1.0) // #475569
            case .pinkNoise: return UIColor(red: 0.745, green: 0.094, blue: 0.365, alpha: 1.0)  // #BE185D
            case .brownNoise, .vinylCrackle:
                return UIColor(red: 0.706, green: 0.325, blue: 0.035, alpha: 1.0)               // #B45309
            case .greenNoise, .meadowWind, .nightFrogs, .forestWalk:
                return UIColor(red: 0.016, green: 0.471, blue: 0.341, alpha: 1.0)               // #047857
            case .blueNoise, .tableFan, .washingMachine:
                return UIColor(red: 0.012, green: 0.412, blue: 0.631, alpha: 1.0)               // #0369A1
            case .violetNoise, .deltaSleepTone, .thetaCalmTone, .chillLofi:
                return UIColor(red: 0.427, green: 0.157, blue: 0.851, alpha: 1.0)               // #6D28D9
            case .grayNoise, .dishwasherHum:
                return UIColor(red: 0.278, green: 0.333, blue: 0.412, alpha: 1.0)               // #475569
            case .rain, .rainOnWindow, .heavyRain, .rainOnPorchRoof:
                return UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1.0)               // #1D4ED8
            case .distantThunder, .summerThunderstorm, .cabinDrone, .nightTrain, .deepSleepDrone, .distantHighway:
                return UIColor(red: 0.263, green: 0.220, blue: 0.792, alpha: 1.0)               // #4338CA
            case .oceanSurf, .forestStream, .recedingTide, .riverRapids, .steadyShower, .nightSailboat:
                return UIColor(red: 0.055, green: 0.455, blue: 0.565, alpha: 1.0)               // #0E7490
            case .pineForestBreeze, .morningBirds:
                return UIColor(red: 0.016, green: 0.471, blue: 0.341, alpha: 1.0)               // #047857
            case .nightCrickets:
                return UIColor(red: 0.427, green: 0.157, blue: 0.851, alpha: 1.0)               // #6D28D9
            case .cozyFireplace, .coffeeShop, .purringCat, .windChimes, .cabinWoodstove, .clockTicking, .summerCicadas:
                return UIColor(red: 0.761, green: 0.255, blue: 0.047, alpha: 1.0)               // #C2410C
            case .boxFan, .airConditioner, .clothesDryer:
                return UIColor(red: 0.012, green: 0.412, blue: 0.631, alpha: 1.0)               // #0369A1
            case .wombHeartbeat, .warmPiano, .babyShush, .acousticGuitar:
                return UIColor(red: 0.745, green: 0.071, blue: 0.235, alpha: 1.0)               // #BE123C
            }
        })
    }
}
