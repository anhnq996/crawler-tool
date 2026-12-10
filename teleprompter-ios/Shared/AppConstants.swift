import Foundation

public enum AppConstants {
    public static let appName = "CueLens"
    public static let bundleIdentifier = "com.helpfulbench.teleprompter"
    public static let widgetBundleIdentifier = "com.helpfulbench.teleprompter.widgets"
    public static let testBundleIdentifier = "com.helpfulbench.teleprompter.tests"
    public static let appGroupID = "group.com.helpfulbench.teleprompter"
    public static let urlScheme = "cuelens"

    // StoreKit 2 Product IDs (must match App/Configuration.storekit)
    public static let lifetimeProductID = "pro_lifetime_v1"
    public static let annualProductID = "pro_annual_v1"
    public static let allProductIDs: [String] = [lifetimeProductID, annualProductID]

    // Honest Free Tier Limits (HD 1080p recording, saving takes, constant 1 WPM scroll, & local import are 100% free & ad-free)
    public static let freeScriptLimit = 5

    // Teleprompter Speed & Layout Bounds
    public static let minWPM: Double = 60.0
    public static let maxWPM: Double = 260.0
    public static let defaultWPM: Double = 135.0
    public static let wpmStep: Double = 1.0

    public static let minFontSize: Double = 20.0
    public static let maxFontSize: Double = 72.0
    public static let defaultFontSize: Double = 36.0

    public static let minTextOpacity: Double = 0.40
    public static let maxTextOpacity: Double = 1.00
    public static let defaultTextOpacity: Double = 0.96

    public static let minBackgroundOpacity: Double = 0.15
    public static let maxBackgroundOpacity: Double = 0.92
    public static let defaultBackgroundOpacity: Double = 0.58

    public static let minHorizontalMargin: Double = 8.0
    public static let maxHorizontalMargin: Double = 72.0
    public static let defaultHorizontalMargin: Double = 24.0

    public static let minFocalGuideRatio: Double = 0.12
    public static let maxFocalGuideRatio: Double = 0.65
    public static let defaultFocalGuideRatio: Double = 0.24

    public static let voiceLookaheadWindow: Int = 12
    public static let voiceSilencePauseSeconds: TimeInterval = 1.4

    public static let takesDirectoryName = "CueLensTakes"

    // External URLs
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/cuelens/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/cuelens/support")!
    public static let supportEmail = "support@helpfulbench.com"

    // Deep Links
    public static let deepLinkScriptsURL = URL(string: "\(urlScheme)://scripts")!
    public static let deepLinkStudioURL = URL(string: "\(urlScheme)://studio")!
    public static let deepLinkTakesURL = URL(string: "\(urlScheme)://takes")!
    public static let deepLinkSettingsURL = URL(string: "\(urlScheme)://settings")!
    public static let deepLinkPaywallURL = URL(string: "\(urlScheme)://paywall")!

    public static func deepLinkScriptURL(for scriptID: UUID) -> URL {
        URL(string: "\(urlScheme)://script/\(scriptID.uuidString)") ?? deepLinkStudioURL
    }
}
