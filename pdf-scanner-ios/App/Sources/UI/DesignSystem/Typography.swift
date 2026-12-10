import SwiftUI

public enum AppTypography {
    public static let screenTitle = Font.system(.title2, design: .default).weight(.bold)
    public static let sectionHeader = Font.system(.headline, design: .default).weight(.semibold)
    public static let cardTitle = Font.system(.subheadline, design: .default).weight(.semibold)
    public static let body = Font.system(.body, design: .default)
    public static let caption = Font.system(.caption, design: .default)
    public static let badge = Font.system(.caption2, design: .rounded).weight(.semibold)
    public static let monoMetadata = Font.system(.caption, design: .monospaced)
}
