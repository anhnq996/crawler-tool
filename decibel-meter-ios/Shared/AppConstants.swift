import Foundation

public enum AppConstants {
    public static let appName = "DecibelLab"
    public static let bundleIdentifier = "com.helpfulbench.decibelmeter"
    public static let widgetBundleIdentifier = "com.helpfulbench.decibelmeter.widgets"
    public static let testBundleIdentifier = "com.helpfulbench.decibelmeter.tests"
    public static let appGroupID = "group.com.helpfulbench.decibelmeter"
    public static let urlScheme = "decibellab"

    // StoreKit 2 Product IDs (must match App/Configuration.storekit)
    public static let lifetimeProductID = "pro_lifetime_v1"
    public static let annualProductID = "pro_annual_v1"
    public static let allProductIDs: [String] = [lifetimeProductID, annualProductID]

    // Honest Free Tier Limits (Live metering, A/C/Z weighting, Fast/Slow & Calibration are 100% free & ad-free)
    public static let freeSessionLimit = 5

    // Acoustic Meter & Calibration Bounds
    public static let minDisplayDB: Double = 20.0
    public static let maxDisplayDB: Double = 130.0
    public static let defaultReferenceOffsetDB: Double = 100.0
    public static let minCalibrationOffsetDB: Double = -15.0
    public static let maxCalibrationOffsetDB: Double = 15.0
    public static let defaultCalibrationOffsetDB: Double = 0.0
    public static let minMonitorThresholdDB: Double = 30.0
    public static let maxMonitorThresholdDB: Double = 120.0
    public static let defaultMonitorThresholdDB: Double = 60.0

    // WHO / NIOSH / OSHA Reference Standards
    public static let whoSafeLimitDB: Double = 70.0
    public static let nioshCriterionDB: Double = 85.0
    public static let nioshExchangeRateDB: Double = 3.0
    public static let oshaCriterionDB: Double = 90.0
    public static let oshaExchangeRateDB: Double = 5.0

    // External URLs
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/decibellab/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/decibellab/support")!
    public static let supportEmail = "support@helpfulbench.com"

    // Deep Links
    public static let deepLinkMeterURL = URL(string: "\(urlScheme)://meter")!
    public static let deepLinkMonitorURL = URL(string: "\(urlScheme)://monitor")!
    public static let deepLinkHistoryURL = URL(string: "\(urlScheme)://history")!
    public static let deepLinkSettingsURL = URL(string: "\(urlScheme)://settings")!
    public static let deepLinkPaywallURL = URL(string: "\(urlScheme)://paywall")!

    public static func deepLinkSessionURL(for sessionID: UUID) -> URL {
        URL(string: "\(urlScheme)://session/\(sessionID.uuidString)") ?? deepLinkHistoryURL
    }
}
