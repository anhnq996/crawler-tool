import Foundation

public enum AppConstants {
    public static let appDisplayName = "SubWard"
    public static let bundleID = "com.helpfulbench.subtracker"
    public static let widgetBundleID = "com.helpfulbench.subtracker.widgets"
    public static let testBundleID = "com.helpfulbench.subtracker.tests"
    public static let appGroupID = "group.com.helpfulbench.subtracker"
    public static let iCloudContainerID = "iCloud.com.helpfulbench.subtracker"
    public static let urlScheme = "subward"

    public static let revenueCatPlaceholderKey = "appl_REPLACE_WITH_REVENUECAT_PUBLIC_KEY"

    public static var revenueCatAPIKey: String {
        if let key = Bundle.main.object(forInfoDictionaryKey: "REVENUECAT_API_KEY") as? String {
            let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && !trimmed.hasPrefix("$(") {
                return trimmed
            }
        }
        return revenueCatPlaceholderKey
    }

    public static func isPlaceholderRevenueCatKey(_ key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty
            || trimmed.contains("REPLACE")
            || trimmed.contains("PLACEHOLDER")
            || trimmed.hasPrefix("$(")
    }

    public static let proEntitlementID = "pro"
    public static let defaultOfferingID = "default"
    public static let lifetimeProductID = "pro_lifetime_v1"
    public static let annualProductID = "pro_annual_v1"

    public static let freeActiveLimit = 5
    public static let freeSmartScanLimit = 1

    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let googlePlaySubscriptionsManageURL = URL(string: "https://play.google.com/store/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/subward/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/subward/support")!
    public static let supportEmail = "support@helpfulbench.com"

    public static func deepLinkURL(forItemID id: UUID) -> URL {
        URL(string: "\(urlScheme)://item/\(id.uuidString)")!
    }

    public static func deepLinkCancelURL(forItemID id: UUID) -> URL {
        URL(string: "\(urlScheme)://cancel/\(id.uuidString)")!
    }

    public static var deepLinkPaywallURL: URL {
        URL(string: "\(urlScheme)://paywall")!
    }

    public static var deepLinkAddURL: URL {
        URL(string: "\(urlScheme)://add")!
    }
}
