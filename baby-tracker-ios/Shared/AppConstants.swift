import Foundation

public enum AppConstants {
    public static let appName = "CribNote"
    public static let bundleIdentifier = "com.helpfulbench.babytracker"
    public static let widgetBundleIdentifier = "com.helpfulbench.babytracker.widgets"
    public static let testBundleIdentifier = "com.helpfulbench.babytracker.tests"
    public static let appGroupID = "group.com.helpfulbench.babytracker"
    public static let urlScheme = "cribnote"
    public static let syncFileExtension = "cribnote"
    public static let syncUTTypeIdentifier = "com.helpfulbench.babytracker.syncpack"

    // StoreKit 2 Product IDs (must match App/Configuration.storekit)
    public static let lifetimeProductID = "pro_lifetime_v1"
    public static let annualProductID = "pro_annual_v1"
    public static let allProductIDs: [String] = [lifetimeProductID, annualProductID]

    // Honest Free Tier (1 baby profile with unlimited feeding/sleep/diaper/pumping/growth & 0 ads forever)
    public static let freeBabyProfileLimit = 1

    // Physiological & Conversion Constants
    public static let mlPerFluidOunce: Double = 29.5735
    public static let kgPerPound: Double = 0.45359237
    public static let cmPerInch: Double = 2.54
    public static let daysPerMonthWHO: Double = 30.4375
    public static let minBottleML: Double = 5.0
    public static let maxBottleML: Double = 450.0
    public static let defaultBottleML: Double = 120.0

    // Notification Defaults
    public static let defaultFeedReminderHours: Double = 3.0
    public static let minFeedReminderHours: Double = 1.5
    public static let maxFeedReminderHours: Double = 6.0
    public static let defaultNapLeadMinutes: Int = 15
    public static let minNapLeadMinutes: Int = 5
    public static let maxNapLeadMinutes: Int = 45

    // External URLs
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/cribnote/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/cribnote/support")!
    public static let supportEmail = "support@helpfulbench.com"

    // Deep Links
    public static let deepLinkDashboardURL = URL(string: "\(urlScheme)://dashboard")!
    public static let deepLinkFeedingURL = URL(string: "\(urlScheme)://feeding")!
    public static let deepLinkSleepURL = URL(string: "\(urlScheme)://sleep")!
    public static let deepLinkTimelineURL = URL(string: "\(urlScheme)://timeline")!
    public static let deepLinkTrendsURL = URL(string: "\(urlScheme)://trends")!
    public static let deepLinkSettingsURL = URL(string: "\(urlScheme)://settings")!
    public static let deepLinkPaywallURL = URL(string: "\(urlScheme)://paywall")!

    public static func deepLinkBabyURL(for babyID: UUID) -> URL {
        URL(string: "\(urlScheme)://baby/\(babyID.uuidString)") ?? deepLinkDashboardURL
    }
}
