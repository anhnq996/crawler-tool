import Foundation

public enum AppConstants {
    public static let appName = "CleanRoll"
    public static let bundleIdentifier = "com.helpfulbench.photocleaner"
    public static let widgetBundleIdentifier = "com.helpfulbench.photocleaner.widgets"
    public static let appGroupID = "group.com.helpfulbench.photocleaner"
    public static let urlScheme = "cleanroll"

    // StoreKit 2 Product IDs (must match App/Configuration.storekit)
    public static let lifetimeProductID = "pro_lifetime_v1"
    public static let annualProductID = "pro_annual_v1"
    public static let allProductIDs: [String] = [lifetimeProductID, annualProductID]

    // Honest Free Tier Limits (Full library scan & Review Bin rescue are ALWAYS 100% free)
    public static let freeDailyDeleteLimit = 50
    public static let largeVideoMinimumBytes: Int64 = 20 * 1024 * 1024
    public static let oldScreenshotDays = 30

    // Memory-bounded scanning parameters
    public static let scanBatchSize = 40
    public static let thumbnailTargetDimension: Double = 128

    // External URLs
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/cleanroll/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/cleanroll/support")!
    public static let supportEmail = "support@helpfulbench.com"

    // Deep Links
    public static let deepLinkDashboardURL = URL(string: "\(urlScheme)://dashboard")!
    public static let deepLinkCleanURL = URL(string: "\(urlScheme)://clean")!
    public static let deepLinkSwipeURL = URL(string: "\(urlScheme)://swipe")!
    public static let deepLinkBinURL = URL(string: "\(urlScheme)://bin")!
    public static let deepLinkPaywallURL = URL(string: "\(urlScheme)://paywall")!
}
