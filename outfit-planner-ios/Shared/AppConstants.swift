import Foundation

public enum AppConstants {
    public static let appDisplayName = "ClosetCraft"
    public static let bundleID = "com.helpfulbench.outfitplanner"
    public static let widgetBundleID = "com.helpfulbench.outfitplanner.widgets"
    public static let testBundleID = "com.helpfulbench.outfitplanner.tests"
    public static let appGroupID = "group.com.helpfulbench.outfitplanner"
    public static let iCloudContainerID = "iCloud.com.helpfulbench.outfitplanner"
    public static let urlScheme = "closetcraft"

    // StoreKit 2 Product Identifiers (Honest Pay-Once Lifetime + optional Annual)
    public static let lifetimeProductID = "pro_lifetime_v1"
    public static let annualProductID = "pro_annual_v1"
    public static let allProProductIDs: [String] = [lifetimeProductID, annualProductID]

    // Generous Free Tier Caps (zero ads, free on-device background removal forever)
    public static let freeClothingItemLimit = 60
    public static let freeOutfitLimit = 25

    // Shared Storage Subdirectory inside App Group / Application Support
    public static let imagesDirectoryName = "ClosetImages"
    public static let snapshotsDirectoryName = "ClosetCraftSnapshots"

    // External & Support URLs
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/closetcraft/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/closetcraft/support")!
    public static let supportEmail = "support@helpfulbench.com"

    // Deep Link URLs (closetcraft://...)
    public static var deepLinkTodayURL: URL {
        URL(string: "\(urlScheme)://today")!
    }

    public static var deepLinkClosetURL: URL {
        URL(string: "\(urlScheme)://closet")!
    }

    public static var deepLinkAddGarmentURL: URL {
        URL(string: "\(urlScheme)://add-garment")!
    }

    public static var deepLinkStudioURL: URL {
        URL(string: "\(urlScheme)://studio")!
    }

    public static var deepLinkPackingURL: URL {
        URL(string: "\(urlScheme)://packing")!
    }

    public static var deepLinkPaywallURL: URL {
        URL(string: "\(urlScheme)://paywall")!
    }

    public static func deepLinkOutfitURL(forOutfitID id: UUID) -> URL {
        URL(string: "\(urlScheme)://outfit/\(id.uuidString)")!
    }

    public static func deepLinkGarmentURL(forItemID id: UUID) -> URL {
        URL(string: "\(urlScheme)://garment/\(id.uuidString)")!
    }
}
