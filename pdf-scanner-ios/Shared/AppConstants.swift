import Foundation

public enum AppConstants {
    public static let appName = "VaultScan"
    public static let bundleIdentifier = "com.helpfulbench.pdfscanner"
    public static let widgetBundleIdentifier = "com.helpfulbench.pdfscanner.widgets"
    public static let appGroupID = "group.com.helpfulbench.pdfscanner"
    public static let urlScheme = "vaultscan"

    // StoreKit 2 Product IDs (must match App/Configuration.storekit)
    public static let lifetimeProductID = "pro_lifetime_v1"
    public static let annualProductID = "pro_annual_v1"
    public static let allProductIDs: [String] = [lifetimeProductID, annualProductID]

    // Honest Free Tier Limits (Zero Ads, Zero Watermarks, 100% Offline PDF Export)
    public static let freeDocumentLimit = 10
    public static let freeOCRPageLimit = 3
    public static let freeFolderLimit = 2

    // External URLs & Support
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/vaultscan/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/vaultscan/support")!
    public static let supportEmail = "support@helpfulbench.com"

    // Deep Links
    public static let deepLinkLibraryURL = URL(string: "\(urlScheme)://library")!
    public static let deepLinkScanURL = URL(string: "\(urlScheme)://scan")!
    public static let deepLinkSearchURL = URL(string: "\(urlScheme)://search")!
    public static let deepLinkFoldersURL = URL(string: "\(urlScheme)://folders")!
    public static let deepLinkPaywallURL = URL(string: "\(urlScheme)://paywall")!

    public static func deepLinkDocumentURL(for documentID: UUID) -> URL {
        URL(string: "\(urlScheme)://doc/\(documentID.uuidString)") ?? deepLinkLibraryURL
    }
}
