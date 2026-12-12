import Foundation

public enum AppConstants {
    public static let appName = "StillHum"
    public static let bundleIdentifier = "com.helpfulbench.whitenoise"
    public static let widgetBundleIdentifier = "com.helpfulbench.whitenoise.widgets"
    public static let appGroupID = "group.com.helpfulbench.whitenoise"
    public static let urlScheme = "stillhum"

    // RevenueCat & Entitlements (read from Info.plist -> Config/Base.xcconfig + gitignored Secrets.xcconfig)
    public static let proEntitlementID = "pro"
    public static let defaultOfferingID = "default"
    public static let lifetimeProductID = "stillhum_pro_lifetime_v1"
    public static let annualProductID = "stillhum_pro_annual_v1"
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

    // Honest Free Tier Limits (5 core procedural generators, 1 active channel, 1 saved favorite, full timer, 0 ads)
    public static let freeMaxActiveLayers = 1
    public static let proMaxActiveLayers = 6
    public static let freeSavedMixLimit = 1

    // Audio & DSP Bounds
    public static let defaultSampleRate: Double = 44_100.0
    public static let renderBufferFrames: UInt32 = 512
    public static let minEQGainDB: Double = -12.0
    public static let maxEQGainDB: Double = 12.0
    public static let minMasterVolume: Double = 0.0
    public static let maxMasterVolume: Double = 1.0
    public static let lowEQFrequencyHz: Double = 180.0
    public static let midEQFrequencyHz: Double = 1_000.0
    public static let highEQFrequencyHz: Double = 4_500.0

    // Sleep Timer & Fade Bounds
    public static let defaultTimerMinutes: Int = 45
    public static let minCustomTimerMinutes: Int = 5
    public static let maxCustomTimerMinutes: Int = 480
    public static let defaultFadeInSeconds: TimeInterval = 3.0
    public static let minFadeInSeconds: TimeInterval = 0.0
    public static let maxFadeInSeconds: TimeInterval = 30.0
    public static let defaultFadeOutSeconds: TimeInterval = 15.0
    public static let minFadeOutSeconds: TimeInterval = 3.0
    public static let maxFadeOutSeconds: TimeInterval = 120.0

    // External URLs
    public static let appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    public static let appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    public static let privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/stillhum/privacy")!
    public static let supportURL = URL(string: "https://helpfulbench.com/apps/stillhum/support")!
    public static let supportEmail = "support@helpfulbench.com"

    // Deep Links
    public static let deepLinkMixerURL = URL(string: "\(urlScheme)://mixer")!
    public static let deepLinkPresetsURL = URL(string: "\(urlScheme)://presets")!
    public static let deepLinkTimerURL = URL(string: "\(urlScheme)://timer")!
    public static let deepLinkSettingsURL = URL(string: "\(urlScheme)://settings")!
    public static let deepLinkPaywallURL = URL(string: "\(urlScheme)://paywall")!

    public static func deepLinkSoundURL(for soundType: ProceduralSoundType) -> URL {
        URL(string: "\(urlScheme)://play/\(soundType.rawValue)") ?? deepLinkMixerURL
    }

    public static func deepLinkPresetURL(for presetID: UUID) -> URL {
        URL(string: "\(urlScheme)://preset/\(presetID.uuidString)") ?? deepLinkPresetsURL
    }
}
