import SwiftUI

public enum AppTypography {
    public static let screenTitle = Font.system(.title2, design: .rounded).weight(.bold)
    public static let sectionHeader = Font.system(.headline, design: .rounded).weight(.semibold)
    public static let cardTitle = Font.system(.subheadline, design: .rounded).weight(.semibold)
    public static let body = Font.system(.body, design: .default)
    public static let caption = Font.system(.caption, design: .rounded)
    public static let badge = Font.system(.caption2, design: .rounded).weight(.bold)
    public static let monoMetric = Font.system(.caption, design: .monospaced)
    public static let distanceHero = Font.system(.largeTitle, design: .rounded).weight(.bold).monospacedDigit()
}
