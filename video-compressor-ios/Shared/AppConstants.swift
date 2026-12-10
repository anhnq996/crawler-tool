import Foundation

public enum AppConstants {
    public static let appName = "ClipSlim"
    public static let bundleIdentifier = "com.helpfulbench.videocompressor"
    public static let widgetBundleIdentifier = "com.helpfulbench.videocompressor.widgets"
    public static let appGroupID = "group.com.helpfulbench.videocompressor"
    public static let urlScheme = "clipslim"

    // StoreKit 2 Product IDs (must match App/Configuration.storekit)
    public static let lifetimeProductID = "pro_lifetime_v1"
    public static let annualProductID = "pro_annual_v1"
    public static let allProductIDs: [String] = [lifetimeProductID, annualProductID]

    // Honest Free Tier & Transcoding Bounds (Single-video presets are 100% free & ad-free)
    public static let customTargetMinMB: Double = 2.0
    public static let customTargetMaxMB: Double = 500.0
    public static let defaultCustomTargetMB: Double = 15.0
    public static let minVideoBitrateBps: Int = 150_000
    public static let maxVideoBitrateBps: Int = 50_000_000
    public static let defaultAudioBitrateBps: Int = 128_000
    public static let cleanAudioBitrateBps: Int = 96_000

    // External URLs
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/clipslim/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/clipslim/support")!
    public static let supportEmail = "support@helpfulbench.com"

    // Deep Links
    public static let deepLinkCompressURL = URL(string: "\(urlScheme)://compress")!
    public static let deepLinkBatchURL = URL(string: "\(urlScheme)://batch")!
    public static let deepLinkHistoryURL = URL(string: "\(urlScheme)://history")!
    public static let deepLinkSettingsURL = URL(string: "\(urlScheme)://settings")!
    public static let deepLinkPaywallURL = URL(string: "\(urlScheme)://paywall")!

    public static func deepLinkPresetURL(for preset: CompressionPreset) -> URL {
        URL(string: "\(urlScheme)://preset/\(preset.rawValue)") ?? deepLinkCompressURL
    }
}
