import Foundation

public enum AppConstants {
    public static let appName = "AegisVault"
    public static let bundleIdentifier = "com.helpfulbench.photovault"
    public static let widgetBundleIdentifier = "com.helpfulbench.photovault.widgets"
    public static let appGroupID = "group.com.helpfulbench.photovault"
    public static let urlScheme = "aegisvault"

    // StoreKit 2 Product IDs (must match App/Configuration.storekit)
    public static let lifetimeProductID = "pro_lifetime_v1"
    public static let annualProductID = "pro_annual_v1"
    public static let allProductIDs: [String] = [lifetimeProductID, annualProductID]

    // Honest Free Tier Limits (50 encrypted items, Face ID/PIN & Privacy Curtain stay free & ad-free forever)
    public static let freeItemLimit = 50
    public static let freeAlbumLimit = 2

    // Cryptographic Parameters (Iterated HMAC-SHA256 PBKDF2 + AES-GCM 256-bit)
    public static let pinDerivationIterations = 100_000
    public static let backupDerivationIterations = 150_000
    public static let saltByteCount = 32
    public static let masterKeyByteCount = 32
    public static let minPinLength = 4
    public static let maxPinLength = 6
    public static let minBackupPasswordLength = 8
    public static let maxFailedAttemptsBeforeCooldown = 5
    public static let cooldownDurationSeconds: TimeInterval = 30

    // Backup File Extension & Type
    public static let backupFileExtension = "aegisvault"
    public static let backupUTTypeIdentifier = "com.helpfulbench.photovault.archive"

    // Keychain Subsystem & Identifiers
    public static let keychainService = "com.helpfulbench.photovault.keychain"
    public static let logSubsystem = "com.helpfulbench.photovault.crypto"

    // External URLs
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/aegisvault/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/aegisvault/support")!
    public static let supportEmail = "support@helpfulbench.com"

    // Deep Links
    public static let deepLinkVaultURL = URL(string: "\(urlScheme)://vault")!
    public static let deepLinkAlbumsURL = URL(string: "\(urlScheme)://albums")!
    public static let deepLinkSecurityURL = URL(string: "\(urlScheme)://security")!
    public static let deepLinkBackupURL = URL(string: "\(urlScheme)://backup")!
    public static let deepLinkSettingsURL = URL(string: "\(urlScheme)://settings")!
    public static let deepLinkPaywallURL = URL(string: "\(urlScheme)://paywall")!
}
