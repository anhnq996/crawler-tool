import SwiftUI

public enum AppTypography {
    public static let heroMetric = Font.system(size: 32, weight: .bold, design: .rounded)
    public static let screenTitle = Font.system(.title2, design: .rounded).weight(.bold)
    public static let sectionHeader = Font.system(.headline, design: .rounded).weight(.semibold)
    public static let cardTitle = Font.system(.subheadline, design: .rounded).weight(.semibold)
    public static let body = Font.system(.body, design: .default)
    public static let caption = Font.system(.caption, design: .rounded)
    public static let badge = Font.system(size: 11, weight: .bold, design: .rounded)
    public static let monoMetric = Font.system(.caption, design: .monospaced).weight(.semibold)
}
