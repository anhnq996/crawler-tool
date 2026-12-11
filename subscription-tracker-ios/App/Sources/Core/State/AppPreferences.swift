import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let baseCurrencyCode = "subward.pref.baseCurrencyCode"
        static let hasCompletedOnboarding = "subward.pref.hasCompletedOnboarding"
        static let hasRequestedNotifications = "subward.pref.hasRequestedNotifications"
        static let defaultTrialReminderMinutes = "subward.pref.defaultTrialReminderMinutes"
        static let defaultSubReminderMinutes = "subward.pref.defaultSubReminderMinutes"
        static let reminderHour = "subward.pref.reminderHour"
        static let reminderMinute = "subward.pref.reminderMinute"
        static let manualFXOverrides = "subward.pref.manualFXOverrides"
        static let selectedLanguageCode = L10n.languageStorageKey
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

    public var baseCurrencyCode: String {
        didSet {
            let normalized = baseCurrencyCode.uppercased()
            if normalized != baseCurrencyCode {
                baseCurrencyCode = normalized
                return
            }
            defaults.set(normalized, forKey: Keys.baseCurrencyCode)
        }
    }

    public var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding) }
    }

    public var hasRequestedNotifications: Bool {
        didSet { defaults.set(hasRequestedNotifications, forKey: Keys.hasRequestedNotifications) }
    }

    public var defaultTrialReminderMinutes: [Int] {
        didSet { defaults.set(defaultTrialReminderMinutes, forKey: Keys.defaultTrialReminderMinutes) }
    }

    public var defaultSubReminderMinutes: [Int] {
        didSet { defaults.set(defaultSubReminderMinutes, forKey: Keys.defaultSubReminderMinutes) }
    }

    public var reminderHour: Int {
        didSet { defaults.set(reminderHour, forKey: Keys.reminderHour) }
    }

    public var reminderMinute: Int {
        didSet { defaults.set(reminderMinute, forKey: Keys.reminderMinute) }
    }

    public var manualFXOverrides: [String: Decimal] {
        didSet { persistOverrides() }
    }

    public init(defaults: UserDefaults? = nil, locale: Locale = .current) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let localeCurrency = Self.defaultCurrency(for: locale)
        let storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
            ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
            ?? AppLanguages.systemCode
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode
        self.baseCurrencyCode = (store.string(forKey: Keys.baseCurrencyCode) ?? localeCurrency).uppercased()
        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)
        self.hasRequestedNotifications = store.bool(forKey: Keys.hasRequestedNotifications)

        if let storedTrial = store.array(forKey: Keys.defaultTrialReminderMinutes) as? [Int], !storedTrial.isEmpty {
            self.defaultTrialReminderMinutes = storedTrial
        } else {
            self.defaultTrialReminderMinutes = [4320, 1440, 120]
        }

        if let storedSub = store.array(forKey: Keys.defaultSubReminderMinutes) as? [Int], !storedSub.isEmpty {
            self.defaultSubReminderMinutes = storedSub
        } else {
            self.defaultSubReminderMinutes = [4320, 1440]
        }

        if store.object(forKey: Keys.reminderHour) != nil {
            self.reminderHour = store.integer(forKey: Keys.reminderHour)
        } else {
            self.reminderHour = 9
        }

        if store.object(forKey: Keys.reminderMinute) != nil {
            self.reminderMinute = store.integer(forKey: Keys.reminderMinute)
        } else {
            self.reminderMinute = 0
        }

        if let rawDict = store.dictionary(forKey: Keys.manualFXOverrides) as? [String: String] {
            var parsed: [String: Decimal] = [:]
            for (code, valueString) in rawDict {
                if let decimal = Decimal(string: valueString, locale: Locale(identifier: "en_US_POSIX")), decimal > 0 {
                    parsed[code.uppercased()] = decimal
                }
            }
            self.manualFXOverrides = parsed
        } else {
            self.manualFXOverrides = [:]
        }
    }

    public func setManualFXOverride(currencyCode: String, ratePerUSD: Decimal?) {
        let code = currencyCode.uppercased()
        if let ratePerUSD, ratePerUSD > 0 {
            manualFXOverrides[code] = ratePerUSD
        } else {
            manualFXOverrides.removeValue(forKey: code)
        }
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        baseCurrencyCode = Self.defaultCurrency(for: .current)
        hasCompletedOnboarding = false
        hasRequestedNotifications = false
        defaultTrialReminderMinutes = [4320, 1440, 120]
        defaultSubReminderMinutes = [4320, 1440]
        reminderHour = 9
        reminderMinute = 0
        manualFXOverrides = [:]
    }

    private func persistOverrides() {
        var encoded: [String: String] = [:]
        for (code, rate) in manualFXOverrides {
            encoded[code.uppercased()] = NSDecimalNumber(decimal: rate).stringValue
        }
        defaults.set(encoded, forKey: Keys.manualFXOverrides)
    }

    private static func defaultCurrency(for locale: Locale) -> String {
        let candidate = locale.currency?.identifier.uppercased() ?? "USD"
        if CurrencyConverter.currencyInfo(for: candidate) != nil {
            return candidate
        }
        return "USD"
    }
}
