import SwiftUI

public enum AppTypography {
    public static let timerHero = Font.system(size: 46, weight: .bold, design: .rounded).monospacedDigit()
    public static let payHero = Font.system(size: 32, weight: .bold, design: .rounded).monospacedDigit()
    public static let screenTitle = Font.system(.title2, design: .rounded).weight(.bold)
    public static let sectionHeader = Font.system(.headline, design: .rounded).weight(.semibold)
    public static let cardTitle = Font.system(.subheadline, design: .rounded).weight(.semibold)
    public static let metricValue = Font.system(.title3, design: .rounded).weight(.bold).monospacedDigit()
    public static let body = Font.system(.body, design: .default)
    public static let caption = Font.system(.caption, design: .rounded)
    public static let captionBold = Font.system(.caption, design: .rounded).weight(.semibold)
    public static let badge = Font.system(.caption2, design: .rounded).weight(.bold)
    public static let monoDigit = Font.system(.subheadline, design: .monospaced).weight(.semibold)
}
