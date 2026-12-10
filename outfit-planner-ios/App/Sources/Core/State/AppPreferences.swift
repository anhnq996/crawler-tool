import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let currencyCode = "closetcraft.pref.currencyCode"
        static let hasCompletedOnboarding = "closetcraft.pref.hasCompletedOnboarding"
        static let hasRequestedNotifications = "closetcraft.pref.hasRequestedNotifications"
        static let morningReminderEnabled = "closetcraft.pref.morningReminderEnabled"
        static let reminderHour = "closetcraft.pref.reminderHour"
        static let reminderMinute = "closetcraft.pref.reminderMinute"
        static let defaultIncludeAccessories = "closetcraft.pref.defaultIncludeAccessories"
        static let lastAutoSnapshotTimestamp = "closetcraft.pref.lastAutoSnapshotTimestamp"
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

    public var currencyCode: String {
        didSet {
            let normalized = currencyCode.uppercased()
            if normalized != currencyCode {
                currencyCode = normalized
                return
            }
            defaults.set(normalized, forKey: Keys.currencyCode)
        }
    }

    public var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding) }
    }

    public var hasRequestedNotifications: Bool {
        didSet { defaults.set(hasRequestedNotifications, forKey: Keys.hasRequestedNotifications) }
    }

    public var morningReminderEnabled: Bool {
        didSet { defaults.set(morningReminderEnabled, forKey: Keys.morningReminderEnabled) }
    }

    public var reminderHour: Int {
        didSet {
            let clamped = max(0, min(23, reminderHour))
            if clamped != reminderHour {
                reminderHour = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.reminderHour)
        }
    }

    public var reminderMinute: Int {
        didSet {
            let clamped = max(0, min(59, reminderMinute))
            if clamped != reminderMinute {
                reminderMinute = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.reminderMinute)
        }
    }

    public var defaultIncludeAccessories: Bool {
        didSet { defaults.set(defaultIncludeAccessories, forKey: Keys.defaultIncludeAccessories) }
    }

    public var lastAutoSnapshotDate: Date? {
        didSet {
            if let lastAutoSnapshotDate {
                defaults.set(lastAutoSnapshotDate.timeIntervalSince1970, forKey: Keys.lastAutoSnapshotTimestamp)
            } else {
                defaults.removeObject(forKey: Keys.lastAutoSnapshotTimestamp)
            }
        }
    }

    public init(defaults: UserDefaults? = nil, locale: Locale = .current) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
            ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
            ?? AppLanguages.systemCode
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode

        let fallbackCurrency = Self.defaultCurrency(for: locale)
        self.currencyCode = (store.string(forKey: Keys.currencyCode) ?? fallbackCurrency).uppercased()
        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)
        self.hasRequestedNotifications = store.bool(forKey: Keys.hasRequestedNotifications)
        self.morningReminderEnabled = store.bool(forKey: Keys.morningReminderEnabled)

        if store.object(forKey: Keys.reminderHour) != nil {
            self.reminderHour = max(0, min(23, store.integer(forKey: Keys.reminderHour)))
        } else {
            self.reminderHour = 8
        }

        if store.object(forKey: Keys.reminderMinute) != nil {
            self.reminderMinute = max(0, min(59, store.integer(forKey: Keys.reminderMinute)))
        } else {
            self.reminderMinute = 0
        }

        if store.object(forKey: Keys.defaultIncludeAccessories) != nil {
            self.defaultIncludeAccessories = store.bool(forKey: Keys.defaultIncludeAccessories)
        } else {
            self.defaultIncludeAccessories = true
        }

        if store.object(forKey: Keys.lastAutoSnapshotTimestamp) != nil {
            let ts = store.double(forKey: Keys.lastAutoSnapshotTimestamp)
            self.lastAutoSnapshotDate = ts > 0 ? Date(timeIntervalSince1970: ts) : nil
        } else {
            self.lastAutoSnapshotDate = nil
        }
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        currencyCode = Self.defaultCurrency(for: .current)
        hasCompletedOnboarding = false
        hasRequestedNotifications = false
        morningReminderEnabled = false
        reminderHour = 8
        reminderMinute = 0
        defaultIncludeAccessories = true
        lastAutoSnapshotDate = nil
    }

    private static func defaultCurrency(for locale: Locale) -> String {
        let candidate = locale.currency?.identifier.uppercased() ?? "USD"
        if CurrencyFormatting.supportedCurrencyCodes.contains(candidate) {
            return candidate
        }
        return "USD"
    }
}
