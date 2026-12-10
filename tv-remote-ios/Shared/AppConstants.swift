import Foundation

public enum AppConstants {
    public static let appName = "BeamRemote"
    public static let bundleIdentifier = "com.helpfulbench.tvremote"
    public static let widgetBundleIdentifier = "com.helpfulbench.tvremote.widgets"
    public static let appGroupID = "group.com.helpfulbench.tvremote"
    public static let urlScheme = "beamremote"

    // StoreKit 2 Product IDs (must match App/Configuration.storekit)
    public static let lifetimeProductID = "pro_lifetime_v1"
    public static let annualProductID = "pro_annual_v1"
    public static let allProductIDs: [String] = [lifetimeProductID, annualProductID]

    // Honest Free Tier Limits (Core Remote Controls are 100% free & unlimited on 1 TV)
    public static let freeDeviceLimit = 1
    public static let freeMacroLimit = 1

    // LAN Networking Defaults
    public static let ssdpMulticastHost = "239.255.255.250"
    public static let ssdpPort: UInt16 = 1900
    public static let wolDefaultPort: UInt16 = 9
    public static let wolBroadcastHost = "255.255.255.255"

    // External URLs
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/beamremote/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/beamremote/support")!
    public static let supportEmail = "support@helpfulbench.com"

    // Deep Links
    public static let deepLinkRemoteURL = URL(string: "\(urlScheme)://remote")!
    public static let deepLinkKeyboardURL = URL(string: "\(urlScheme)://keyboard")!
    public static let deepLinkDevicesURL = URL(string: "\(urlScheme)://devices")!
    public static let deepLinkAppsURL = URL(string: "\(urlScheme)://apps")!
    public static let deepLinkPaywallURL = URL(string: "\(urlScheme)://paywall")!

    public static func deepLinkTVURL(for deviceID: UUID) -> URL {
        URL(string: "\(urlScheme)://tv/\(deviceID.uuidString)") ?? deepLinkRemoteURL
    }
}
