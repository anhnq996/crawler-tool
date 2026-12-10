import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let hasCompletedOnboarding = "cribnote.pref.hasCompletedOnboarding"
        static let activeBabyIDString = "cribnote.pref.activeBabyIDString"
        static let preferredVolumeUnit = "cribnote.pref.preferredVolumeUnit"
        static let preferredGrowthUnitSystem = "cribnote.pref.preferredGrowthUnitSystem"
        static let feedReminderEnabled = "cribnote.pref.feedReminderEnabled"
        static let feedReminderIntervalHours = "cribnote.pref.feedReminderIntervalHours"
        static let napReminderEnabled = "cribnote.pref.napReminderEnabled"
        static let napReminderLeadMinutes = "cribnote.pref.napReminderLeadMinutes"
        static let hapticsEnabled = "cribnote.pref.hapticsEnabled"
        static let keepScreenAwakeDuringTimer = "cribnote.pref.keepScreenAwakeDuringTimer"
    }

    public var selectedLanguageCode: String {
        didSet {
            let valid = AppLanguages.isValidCode(selectedLanguageCode) ? selectedLanguageCode : AppLanguages.systemCode
            if valid != selectedLanguageCode {
                selectedLanguageCode = valid
                return
            }
            L10n.persistLanguageCode(valid, defaults: defaults)
        }
    }

    public var effectiveLocale: Locale {
        if selectedLanguageCode == AppLanguages.systemCode {
            return .autoupdatingCurrent
        }
        return Locale(identifier: selectedLanguageCode)
    }

    public var currentLanguageOption: AppLanguageOption {
        AppLanguages.option(for: selectedLanguageCode)
    }

    public var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding) }
    }

    public var activeBabyIDString: String {
        didSet { defaults.set(activeBabyIDString, forKey: Keys.activeBabyIDString) }
    }

    public var activeBabyID: UUID? {
        get { UUID(uuidString: activeBabyIDString) }
        set { activeBabyIDString = newValue?.uuidString ?? "" }
    }

    public var preferredVolumeUnit: VolumeUnit {
        didSet { defaults.set(preferredVolumeUnit.rawValue, forKey: Keys.preferredVolumeUnit) }
    }

    public var preferredGrowthUnitSystem: GrowthUnitSystem {
        didSet { defaults.set(preferredGrowthUnitSystem.rawValue, forKey: Keys.preferredGrowthUnitSystem) }
    }

    public var feedReminderEnabled: Bool {
        didSet { defaults.set(feedReminderEnabled, forKey: Keys.feedReminderEnabled) }
    }

    public var feedReminderIntervalHours: Double {
        didSet {
            let stepped = (feedReminderIntervalHours * 2.0).rounded() / 2.0
            let clamped = min(AppConstants.maxFeedReminderHours, max(AppConstants.minFeedReminderHours, stepped))
            if clamped != feedReminderIntervalHours {
                feedReminderIntervalHours = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.feedReminderIntervalHours)
        }
    }

    public var napReminderEnabled: Bool {
        didSet { defaults.set(napReminderEnabled, forKey: Keys.napReminderEnabled) }
    }

    public var napReminderLeadMinutes: Int {
        didSet {
            let clamped = min(AppConstants.maxNapLeadMinutes, max(AppConstants.minNapLeadMinutes, napReminderLeadMinutes))
            if clamped != napReminderLeadMinutes {
                napReminderLeadMinutes = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.napReminderLeadMinutes)
        }
    }

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    public var keepScreenAwakeDuringTimer: Bool {
        didSet { defaults.set(keepScreenAwakeDuringTimer, forKey: Keys.keepScreenAwakeDuringTimer) }
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
            ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
            ?? AppLanguages.systemCode
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode

        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)
        self.activeBabyIDString = store.string(forKey: Keys.activeBabyIDString) ?? ""

        self.preferredVolumeUnit = store.string(forKey: Keys.preferredVolumeUnit)
            .flatMap(VolumeUnit.init(rawValue:)) ?? .oz
        self.preferredGrowthUnitSystem = store.string(forKey: Keys.preferredGrowthUnitSystem)
            .flatMap(GrowthUnitSystem.init(rawValue:)) ?? .imperial

        self.feedReminderEnabled = store.bool(forKey: Keys.feedReminderEnabled)
        if store.object(forKey: Keys.feedReminderIntervalHours) != nil {
            let rawHours = store.double(forKey: Keys.feedReminderIntervalHours)
            self.feedReminderIntervalHours = min(AppConstants.maxFeedReminderHours, max(AppConstants.minFeedReminderHours, rawHours))
        } else {
            self.feedReminderIntervalHours = AppConstants.defaultFeedReminderHours
        }

        self.napReminderEnabled = store.bool(forKey: Keys.napReminderEnabled)
        if store.object(forKey: Keys.napReminderLeadMinutes) != nil {
            let rawLead = store.integer(forKey: Keys.napReminderLeadMinutes)
            self.napReminderLeadMinutes = min(AppConstants.maxNapLeadMinutes, max(AppConstants.minNapLeadMinutes, rawLead))
        } else {
            self.napReminderLeadMinutes = AppConstants.defaultNapLeadMinutes
        }

        self.hapticsEnabled = store.object(forKey: Keys.hapticsEnabled) != nil
            ? store.bool(forKey: Keys.hapticsEnabled) : true
        self.keepScreenAwakeDuringTimer = store.object(forKey: Keys.keepScreenAwakeDuringTimer) != nil
            ? store.bool(forKey: Keys.keepScreenAwakeDuringTimer) : true
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        hasCompletedOnboarding = false
        activeBabyIDString = ""
        preferredVolumeUnit = .oz
        preferredGrowthUnitSystem = .imperial
        feedReminderEnabled = false
        feedReminderIntervalHours = AppConstants.defaultFeedReminderHours
        napReminderEnabled = false
        napReminderLeadMinutes = AppConstants.defaultNapLeadMinutes
        hapticsEnabled = true
        keepScreenAwakeDuringTimer = true
    }
}
