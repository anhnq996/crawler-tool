import Foundation

public enum AppConstants {
    public static let appDisplayName = "PulseLog"
    public static let bundleID = "com.helpfulbench.bptracker"
    public static let widgetBundleID = "com.helpfulbench.bptracker.widgets"
    public static let testBundleID = "com.helpfulbench.bptracker.tests"
    public static let appGroupID = "group.com.helpfulbench.bptracker"
    public static let iCloudContainerID = "iCloud.com.helpfulbench.bptracker"
    public static let urlScheme = "pulselog"

    // MARK: - RevenueCat & StoreKit 2 Product Identifiers
    public static let proEntitlementID = "pro"
    public static let defaultOfferingID = "default"
    public static let lifetimeProductID = "pulselog_pro_lifetime_v1"
    public static let annualProductID = "pulselog_pro_annual_v1"
    public static let allProductIDs: [String] = [lifetimeProductID, annualProductID]

    public static var revenueCatAPIKey: String {
        let raw = Bundle.main.object(forInfoDictionaryKey: "REVENUECAT_API_KEY") as? String ?? ""
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "appl_REPLACE_WITH_REVENUECAT_PUBLIC_KEY" : trimmed
    }

    public static func isPlaceholderRevenueCatKey(_ key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed.contains("REPLACE") || trimmed.contains("PLACEHOLDER")
    }

    // MARK: - Free Tier Limits
    public static let freeHistoryDays = 30
    public static let freeProfileLimit = 1
    public static let freeOCRScanLimit = 1

    // MARK: - Physiological Bounds (mmHg & bpm)
    public static let minSystolic = 50
    public static let maxSystolic = 300
    public static let minDiastolic = 30
    public static let maxDiastolic = 200
    public static let minPulse = 30
    public static let maxPulse = 250

    // MARK: - External & Legal URLs
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/pulselog/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/pulselog/support")!
    public static let ahaGuidelinesURL = URL(string: "https://www.heart.org/en/health-topics/high-blood-pressure/understanding-blood-pressure-readings")!
    public static let supportEmail = "support@helpfulbench.com"

    // MARK: - Deep Links
    public static var deepLinkLogURL: URL {
        URL(string: "\(urlScheme)://log")!
    }

    public static var deepLinkScanURL: URL {
        URL(string: "\(urlScheme)://scan")!
    }

    public static var deepLinkTrendsURL: URL {
        URL(string: "\(urlScheme)://trends")!
    }

    public static var deepLinkHistoryURL: URL {
        URL(string: "\(urlScheme)://history")!
    }

    public static var deepLinkPaywallURL: URL {
        URL(string: "\(urlScheme)://paywall")!
    }

    public static func deepLinkReadingURL(for readingID: UUID) -> URL {
        URL(string: "\(urlScheme)://reading/\(readingID.uuidString)")!
    }
}
