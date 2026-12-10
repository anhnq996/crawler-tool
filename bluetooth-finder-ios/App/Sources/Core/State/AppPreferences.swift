import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let hasCompletedOnboarding = "signalping.pref.hasCompletedOnboarding"
        static let useMetricUnits = "signalping.pref.useMetricUnits"
        static let hapticsEnabled = "signalping.pref.hapticsEnabled"
        static let geigerAudioEnabled = "signalping.pref.geigerAudioEnabled"
        static let keepScreenAwake = "signalping.pref.keepScreenAwake"
        static let isDemoModeEnabled = "signalping.pref.isDemoModeEnabled"
        static let pinnedDeviceID = "signalping.pref.pinnedDeviceID"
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

    public var useMetricUnits: Bool {
        didSet { defaults.set(useMetricUnits, forKey: Keys.useMetricUnits) }
    }

    public var distanceUnit: DistanceUnit {
        get { useMetricUnits ? .meters : .feet }
        set { useMetricUnits = (newValue == .meters) }
    }

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    public var geigerAudioEnabled: Bool {
        didSet { defaults.set(geigerAudioEnabled, forKey: Keys.geigerAudioEnabled) }
    }

    public var keepScreenAwake: Bool {
        didSet { defaults.set(keepScreenAwake, forKey: Keys.keepScreenAwake) }
    }

    public var isDemoModeEnabled: Bool {
        didSet { defaults.set(isDemoModeEnabled, forKey: Keys.isDemoModeEnabled) }
    }

    public var pinnedDeviceIDString: String? {
        didSet {
            if let pinnedDeviceIDString {
                defaults.set(pinnedDeviceIDString, forKey: Keys.pinnedDeviceID)
            } else {
                defaults.removeObject(forKey: Keys.pinnedDeviceID)
            }
        }
    }

    public var pinnedDeviceID: UUID? {
        get { pinnedDeviceIDString.flatMap(UUID.init(uuidString:)) }
        set { pinnedDeviceIDString = newValue?.uuidString }
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
            ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
            ?? AppLanguages.systemCode
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode

        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)

        let localeMetricDefault = Locale.current.measurementSystem == .metric
        self.useMetricUnits = store.object(forKey: Keys.useMetricUnits) != nil
            ? store.bool(forKey: Keys.useMetricUnits)
            : localeMetricDefault

        self.hapticsEnabled = store.object(forKey: Keys.hapticsEnabled) != nil
            ? store.bool(forKey: Keys.hapticsEnabled)
            : true

        self.geigerAudioEnabled = store.object(forKey: Keys.geigerAudioEnabled) != nil
            ? store.bool(forKey: Keys.geigerAudioEnabled)
            : true

        self.keepScreenAwake = store.object(forKey: Keys.keepScreenAwake) != nil
            ? store.bool(forKey: Keys.keepScreenAwake)
            : false

        self.isDemoModeEnabled = store.bool(forKey: Keys.isDemoModeEnabled)
        self.pinnedDeviceIDString = store.string(forKey: Keys.pinnedDeviceID)
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        hasCompletedOnboarding = false
        useMetricUnits = Locale.current.measurementSystem == .metric
        hapticsEnabled = true
        geigerAudioEnabled = true
        keepScreenAwake = false
        isDemoModeEnabled = false
        pinnedDeviceIDString = nil
    }
}
