import Foundation

public enum AppConstants {
    public static let appName = "ShiftLedger"
    public static let bundleIdentifier = "com.helpfulbench.workhours"
    public static let widgetBundleIdentifier = "com.helpfulbench.workhours.widgets"
    public static let testBundleIdentifier = "com.helpfulbench.workhours.tests"
    public static let appGroupID = "group.com.helpfulbench.workhours"
    public static let urlScheme = "shiftledger"

    // StoreKit 2 Product IDs (must match App/Configuration.storekit)
    public static let lifetimeProductID = "pro_lifetime_v1"
    public static let annualProductID = "pro_annual_v1"
    public static let allProductIDs: [String] = [lifetimeProductID, annualProductID]

    // Honest Free Tier Limits (1 job profile, unlimited clock-in/out, breaks, OT, 0 ads forever)
    public static let freeJobLimit = 1

    // Payroll & Shift Defaults / Bounds
    public static let defaultHourlyRate: Double = 24.0
    public static let minHourlyRate: Double = 0.0
    public static let maxHourlyRate: Double = 10_000.0

    public static let defaultDailyOTThresholdHours: Double = 8.0
    public static let defaultDoubleTimeThresholdHours: Double = 12.0
    public static let defaultWeeklyOTThresholdHours: Double = 40.0
    public static let defaultOTMultiplier: Double = 1.5
    public static let defaultDoubleTimeMultiplier: Double = 2.0

    public static let defaultAutoBreakMinutes: Int = 30
    public static let defaultAutoBreakTriggerHours: Double = 6.0

    public static let defaultGeofenceRadiusMeters: Double = 150.0
    public static let minGeofenceRadiusMeters: Double = 50.0
    public static let maxGeofenceRadiusMeters: Double = 1_000.0
    public static let maxMonitoredGeofenceRegions: Int = 18

    public static let defaultFederalTaxPercent: Double = 10.0
    public static let defaultStateTaxPercent: Double = 4.0
    public static let defaultPayrollTaxPercent: Double = 7.65
    public static let maxTotalTaxPercent: Double = 80.0

    public static let defaultLongShiftReminderHours: Double = 10.0
    public static let supportedCurrencies: [String] = ["USD", "EUR", "GBP", "CAD", "AUD", "VND"]

    // External URLs
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/shiftledger/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/shiftledger/support")!
    public static let supportEmail = "support@helpfulbench.com"

    // Deep Links
    public static let deepLinkClockURL = URL(string: "\(urlScheme)://clock")!
    public static let deepLinkTimesheetsURL = URL(string: "\(urlScheme)://timesheets")!
    public static let deepLinkPayrollURL = URL(string: "\(urlScheme)://payroll")!
    public static let deepLinkJobsURL = URL(string: "\(urlScheme)://jobs")!
    public static let deepLinkSettingsURL = URL(string: "\(urlScheme)://settings")!
    public static let deepLinkPaywallURL = URL(string: "\(urlScheme)://paywall")!

    public static func deepLinkShiftURL(for shiftID: UUID) -> URL {
        URL(string: "\(urlScheme)://shift/\(shiftID.uuidString)") ?? deepLinkTimesheetsURL
    }
}
