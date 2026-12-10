import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let hasCompletedOnboarding = "hushdrift.pref.hasCompletedOnboarding"
        static let defaultSleepTimerMinutes = "hushdrift.pref.defaultSleepTimerMinutes"
        static let defaultFadeInSeconds = "hushdrift.pref.defaultFadeInSeconds"
        static let defaultFadeOutSeconds = "hushdrift.pref.defaultFadeOutSeconds"
        static let fadeCurve = "hushdrift.pref.fadeCurve"
        static let mixWithOtherAudio = "hushdrift.pref.mixWithOtherAudio"
        static let dimBedsideVisualizer = "hushdrift.pref.dimBedsideVisualizer"
        static let keepScreenAwake = "hushdrift.pref.keepScreenAwake"
        static let hapticsEnabled = "hushdrift.pref.hapticsEnabled"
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

    public var defaultSleepTimerMinutes: Int {
        didSet {
            let clamped = defaultSleepTimerMinutes == 0
                ? 0
                : min(AppConstants.maxCustomTimerMinutes, max(AppConstants.minCustomTimerMinutes, defaultSleepTimerMinutes))
            if clamped != defaultSleepTimerMinutes {
                defaultSleepTimerMinutes = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.defaultSleepTimerMinutes)
        }
    }

    public var defaultFadeInSeconds: Double {
        didSet {
            let clamped = min(
                AppConstants.maxFadeInSeconds,
                max(AppConstants.minFadeInSeconds, defaultFadeInSeconds.rounded())
            )
            if clamped != defaultFadeInSeconds {
                defaultFadeInSeconds = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.defaultFadeInSeconds)
        }
    }

    public var defaultFadeOutSeconds: Double {
        didSet {
            let clamped = min(
                AppConstants.maxFadeOutSeconds,
                max(AppConstants.minFadeOutSeconds, defaultFadeOutSeconds.rounded())
            )
            if clamped != defaultFadeOutSeconds {
                defaultFadeOutSeconds = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.defaultFadeOutSeconds)
        }
    }

    public var fadeCurve: SleepFadeCurve {
        didSet { defaults.set(fadeCurve.rawValue, forKey: Keys.fadeCurve) }
    }

    public var mixWithOtherAudio: Bool {
        didSet { defaults.set(mixWithOtherAudio, forKey: Keys.mixWithOtherAudio) }
    }

    public var dimBedsideVisualizer: Bool {
        didSet { defaults.set(dimBedsideVisualizer, forKey: Keys.dimBedsideVisualizer) }
    }

    public var keepScreenAwake: Bool {
        didSet { defaults.set(keepScreenAwake, forKey: Keys.keepScreenAwake) }
    }

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
            ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
            ?? AppLanguages.systemCode
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode

        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)

        if store.object(forKey: Keys.defaultSleepTimerMinutes) != nil {
            let raw = store.integer(forKey: Keys.defaultSleepTimerMinutes)
            self.defaultSleepTimerMinutes = raw == 0
                ? 0
                : min(AppConstants.maxCustomTimerMinutes, max(AppConstants.minCustomTimerMinutes, raw))
        } else {
            self.defaultSleepTimerMinutes = AppConstants.defaultTimerMinutes
        }

        if store.object(forKey: Keys.defaultFadeInSeconds) != nil {
            let raw = store.double(forKey: Keys.defaultFadeInSeconds)
            self.defaultFadeInSeconds = min(AppConstants.maxFadeInSeconds, max(AppConstants.minFadeInSeconds, raw))
        } else {
            self.defaultFadeInSeconds = AppConstants.defaultFadeInSeconds
        }

        if store.object(forKey: Keys.defaultFadeOutSeconds) != nil {
            let raw = store.double(forKey: Keys.defaultFadeOutSeconds)
            self.defaultFadeOutSeconds = min(AppConstants.maxFadeOutSeconds, max(AppConstants.minFadeOutSeconds, raw))
        } else {
            self.defaultFadeOutSeconds = AppConstants.defaultFadeOutSeconds
        }

        self.fadeCurve = store.string(forKey: Keys.fadeCurve)
            .flatMap(SleepFadeCurve.init(rawValue:)) ?? .smoothCosine

        self.mixWithOtherAudio = store.object(forKey: Keys.mixWithOtherAudio) != nil
            ? store.bool(forKey: Keys.mixWithOtherAudio) : false
        self.dimBedsideVisualizer = store.object(forKey: Keys.dimBedsideVisualizer) != nil
            ? store.bool(forKey: Keys.dimBedsideVisualizer) : false
        self.keepScreenAwake = store.object(forKey: Keys.keepScreenAwake) != nil
            ? store.bool(forKey: Keys.keepScreenAwake) : false
        self.hapticsEnabled = store.object(forKey: Keys.hapticsEnabled) != nil
            ? store.bool(forKey: Keys.hapticsEnabled) : true
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        hasCompletedOnboarding = false
        defaultSleepTimerMinutes = AppConstants.defaultTimerMinutes
        defaultFadeInSeconds = AppConstants.defaultFadeInSeconds
        defaultFadeOutSeconds = AppConstants.defaultFadeOutSeconds
        fadeCurve = .smoothCosine
        mixWithOtherAudio = false
        dimBedsideVisualizer = false
        keepScreenAwake = false
        hapticsEnabled = true
    }
}
