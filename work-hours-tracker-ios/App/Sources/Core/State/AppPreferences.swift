import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let hasCompletedOnboarding = "shiftledger.pref.hasCompletedOnboarding"
        static let selectedJobIDString = "shiftledger.pref.selectedJobIDString"
        static let defaultCurrencyCode = "shiftledger.pref.defaultCurrencyCode"
        static let splitOvernightAtMidnight = "shiftledger.pref.splitOvernightAtMidnight"
        static let showNetPayEstimate = "shiftledger.pref.showNetPayEstimate"
        static let clockRemindersEnabled = "shiftledger.pref.clockRemindersEnabled"
        static let longShiftReminderHours = "shiftledger.pref.longShiftReminderHours"
        static let hapticsEnabled = "shiftledger.pref.hapticsEnabled"
        static let hasRequestedLocationPermission = "shiftledger.pref.hasRequestedLocationPermission"
        static let hasRequestedNotificationPermission = "shiftledger.pref.hasRequestedNotificationPermission"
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

    public var selectedJobIDString: String {
        didSet { defaults.set(selectedJobIDString, forKey: Keys.selectedJobIDString) }
    }

    public var selectedJobID: UUID? {
        get { UUID(uuidString: selectedJobIDString) }
        set { selectedJobIDString = newValue?.uuidString ?? "" }
    }

    public var defaultCurrencyCode: String {
        didSet { defaults.set(defaultCurrencyCode, forKey: Keys.defaultCurrencyCode) }
    }

    public var splitOvernightAtMidnight: Bool {
        didSet { defaults.set(splitOvernightAtMidnight, forKey: Keys.splitOvernightAtMidnight) }
    }

    public var showNetPayEstimate: Bool {
        didSet { defaults.set(showNetPayEstimate, forKey: Keys.showNetPayEstimate) }
    }

    public var clockRemindersEnabled: Bool {
        didSet { defaults.set(clockRemindersEnabled, forKey: Keys.clockRemindersEnabled) }
    }

    public var longShiftReminderHours: Double {
        didSet {
            let clamped = min(24.0, max(4.0, longShiftReminderHours.rounded()))
            if clamped != longShiftReminderHours {
                longShiftReminderHours = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.longShiftReminderHours)
        }
    }

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    public var hasRequestedLocationPermission: Bool {
        didSet { defaults.set(hasRequestedLocationPermission, forKey: Keys.hasRequestedLocationPermission) }
    }

    public var hasRequestedNotificationPermission: Bool {
        didSet { defaults.set(hasRequestedNotificationPermission, forKey: Keys.hasRequestedNotificationPermission) }
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let storedLanguage: String
        if defaults != nil {
            storedLanguage = store.string(forKey: Keys.selectedLanguageCode) ?? AppLanguages.systemCode
        } else {
            storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
                ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
                ?? AppLanguages.systemCode
        }
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode

        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)
        self.selectedJobIDString = store.string(forKey: Keys.selectedJobIDString) ?? ""

        let storedCurrency = store.string(forKey: Keys.defaultCurrencyCode) ?? "USD"
        self.defaultCurrencyCode = AppConstants.supportedCurrencies.contains(storedCurrency) ? storedCurrency : "USD"

        self.splitOvernightAtMidnight = store.object(forKey: Keys.splitOvernightAtMidnight) != nil
            ? store.bool(forKey: Keys.splitOvernightAtMidnight) : true
        self.showNetPayEstimate = store.object(forKey: Keys.showNetPayEstimate) != nil
            ? store.bool(forKey: Keys.showNetPayEstimate) : true
        self.clockRemindersEnabled = store.object(forKey: Keys.clockRemindersEnabled) != nil
            ? store.bool(forKey: Keys.clockRemindersEnabled) : true

        if store.object(forKey: Keys.longShiftReminderHours) != nil {
            let raw = store.double(forKey: Keys.longShiftReminderHours)
            self.longShiftReminderHours = min(24.0, max(4.0, raw))
        } else {
            self.longShiftReminderHours = AppConstants.defaultLongShiftReminderHours
        }

        self.hapticsEnabled = store.object(forKey: Keys.hapticsEnabled) != nil
            ? store.bool(forKey: Keys.hapticsEnabled) : true
        self.hasRequestedLocationPermission = store.bool(forKey: Keys.hasRequestedLocationPermission)
        self.hasRequestedNotificationPermission = store.bool(forKey: Keys.hasRequestedNotificationPermission)
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        hasCompletedOnboarding = false
        selectedJobIDString = ""
        defaultCurrencyCode = "USD"
        splitOvernightAtMidnight = true
        showNetPayEstimate = true
        clockRemindersEnabled = true
        longShiftReminderHours = AppConstants.defaultLongShiftReminderHours
        hapticsEnabled = true
        hasRequestedLocationPermission = false
        hasRequestedNotificationPermission = false
    }
}
