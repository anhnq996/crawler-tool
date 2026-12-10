import Foundation

public enum AppConstants {
    public static let appName = "SignalPing"
    public static let bundleIdentifier = "com.helpfulbench.bluetoothfinder"
    public static let widgetBundleIdentifier = "com.helpfulbench.bluetoothfinder.widgets"
    public static let appGroupID = "group.com.helpfulbench.bluetoothfinder"
    public static let urlScheme = "signalping"

    // StoreKit 2 Product IDs (must match App/Configuration.storekit)
    public static let lifetimeProductID = "pro_lifetime_v1"
    public static let annualProductID = "pro_annual_v1"
    public static let allProductIDs: [String] = [lifetimeProductID, annualProductID]

    // Honest Free Tier Limits (Unlimited live BLE scanning + distance meter + up to 2 saved devices free forever)
    public static let freeDeviceLimit = 2

    // BLE Signal Processing Defaults
    public static let defaultTxPowerDBM = -59
    public static let rssiMinValidDBM = -120
    public static let rssiMaxValidDBM = 0
    public static let pathLossExponent = 2.4
    public static let staleDeviceTimeoutSeconds: TimeInterval = 18.0
    public static let rssiHistoryMaxCount = 30

    // Unknown Tracker Watch Heuristics
    public static let trackerMinSightings = 8
    public static let trackerPersistenceSeconds: TimeInterval = 45.0

    // External URLs
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/signalping/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/signalping/support")!
    public static let supportEmail = "support@helpfulbench.com"

    // Deep Links
    public static let deepLinkRadarURL = URL(string: "\(urlScheme)://radar")!
    public static let deepLinkSavedURL = URL(string: "\(urlScheme)://saved")!
    public static let deepLinkInspectorURL = URL(string: "\(urlScheme)://inspector")!
    public static let deepLinkPaywallURL = URL(string: "\(urlScheme)://paywall")!

    public static func deepLinkDeviceURL(for deviceID: UUID) -> URL {
        URL(string: "\(urlScheme)://device/\(deviceID.uuidString)") ?? deepLinkRadarURL
    }
}
