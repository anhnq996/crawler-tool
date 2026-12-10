import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let hasCompletedOnboarding = "cleanroll.pref.hasCompletedOnboarding"
        static let sensitivityPreset = "cleanroll.pref.sensitivityPreset"
        static let protectFavorites = "cleanroll.pref.protectFavorites"
        static let hapticsEnabled = "cleanroll.pref.hapticsEnabled"
        static let useDemoLibrary = "cleanroll.pref.useDemoLibrary"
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

    public var sensitivityPreset: SensitivityPreset {
        didSet { defaults.set(sensitivityPreset.rawValue, forKey: Keys.sensitivityPreset) }
    }

    public var protectFavorites: Bool {
        didSet { defaults.set(protectFavorites, forKey: Keys.protectFavorites) }
    }

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    public var useDemoLibrary: Bool {
        didSet { defaults.set(useDemoLibrary, forKey: Keys.useDemoLibrary) }
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
            ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
            ?? AppLanguages.systemCode
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode

        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)
        self.sensitivityPreset = store.string(forKey: Keys.sensitivityPreset)
            .flatMap(SensitivityPreset.init(rawValue:)) ?? .balanced
        self.protectFavorites = store.object(forKey: Keys.protectFavorites) != nil
            ? store.bool(forKey: Keys.protectFavorites) : true
        self.hapticsEnabled = store.object(forKey: Keys.hapticsEnabled) != nil
            ? store.bool(forKey: Keys.hapticsEnabled) : true
        self.useDemoLibrary = store.object(forKey: Keys.useDemoLibrary) != nil
            ? store.bool(forKey: Keys.useDemoLibrary) : false
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        hasCompletedOnboarding = false
        sensitivityPreset = .balanced
        protectFavorites = true
        hapticsEnabled = true
        useDemoLibrary = false
    }
}
