import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let hasCompletedOnboarding = "beamremote.pref.hasCompletedOnboarding"
        static let hasRequestedLocalNetwork = "beamremote.pref.hasRequestedLocalNetwork"
        static let hapticsEnabled = "beamremote.pref.hapticsEnabled"
        static let touchpadSensitivity = "beamremote.pref.touchpadSensitivity"
        static let keepScreenAwake = "beamremote.pref.keepScreenAwake"
        static let preferDarkRemoteSurface = "beamremote.pref.preferDarkRemoteSurface"
        static let activeDeviceID = "beamremote.pref.activeDeviceID"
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

    public var hasRequestedLocalNetwork: Bool {
        didSet { defaults.set(hasRequestedLocalNetwork, forKey: Keys.hasRequestedLocalNetwork) }
    }

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    public var touchpadSensitivity: TouchpadSensitivity {
        didSet { defaults.set(touchpadSensitivity.rawValue, forKey: Keys.touchpadSensitivity) }
    }

    public var keepScreenAwake: Bool {
        didSet { defaults.set(keepScreenAwake, forKey: Keys.keepScreenAwake) }
    }

    public var preferDarkRemoteSurface: Bool {
        didSet { defaults.set(preferDarkRemoteSurface, forKey: Keys.preferDarkRemoteSurface) }
    }

    public var activeDeviceIDString: String? {
        didSet {
            if let activeDeviceIDString {
                defaults.set(activeDeviceIDString, forKey: Keys.activeDeviceID)
            } else {
                defaults.removeObject(forKey: Keys.activeDeviceID)
            }
        }
    }

    public var activeDeviceID: UUID? {
        get { activeDeviceIDString.flatMap(UUID.init(uuidString:)) }
        set { activeDeviceIDString = newValue?.uuidString }
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
            ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
            ?? AppLanguages.systemCode
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode

        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)
        self.hasRequestedLocalNetwork = store.bool(forKey: Keys.hasRequestedLocalNetwork)
        self.hapticsEnabled = store.object(forKey: Keys.hapticsEnabled) != nil
            ? store.bool(forKey: Keys.hapticsEnabled) : true
        self.touchpadSensitivity = store.string(forKey: Keys.touchpadSensitivity)
            .flatMap(TouchpadSensitivity.init(rawValue:)) ?? .medium
        self.keepScreenAwake = store.object(forKey: Keys.keepScreenAwake) != nil
            ? store.bool(forKey: Keys.keepScreenAwake) : false
        self.preferDarkRemoteSurface = store.object(forKey: Keys.preferDarkRemoteSurface) != nil
            ? store.bool(forKey: Keys.preferDarkRemoteSurface) : true
        self.activeDeviceIDString = store.string(forKey: Keys.activeDeviceID)
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        hasCompletedOnboarding = false
        hasRequestedLocalNetwork = false
        hapticsEnabled = true
        touchpadSensitivity = .medium
        keepScreenAwake = false
        preferDarkRemoteSurface = true
        activeDeviceIDString = nil
    }
}
