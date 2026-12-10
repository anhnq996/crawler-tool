import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let hasCompletedOnboarding = "cuelens.pref.hasCompletedOnboarding"
        static let hasRequestedPermissions = "cuelens.pref.hasRequestedPermissions"
        static let defaultWPM = "cuelens.pref.defaultWPM"
        static let defaultFontSize = "cuelens.pref.defaultFontSize"
        static let defaultTextOpacity = "cuelens.pref.defaultTextOpacity"
        static let defaultBackgroundOpacity = "cuelens.pref.defaultBackgroundOpacity"
        static let defaultHorizontalMargin = "cuelens.pref.defaultHorizontalMargin"
        static let defaultCountdownSeconds = "cuelens.pref.defaultCountdownSeconds"
        static let preferredResolution = "cuelens.pref.preferredResolution"
        static let preferredCameraLens = "cuelens.pref.preferredCameraLens"
        static let preferredOrientationLock = "cuelens.pref.preferredOrientationLock"
        static let preferredDockMode = "cuelens.pref.preferredDockMode"
        static let bluetoothRemoteEnabled = "cuelens.pref.bluetoothRemoteEnabled"
        static let autoPauseOnSilence = "cuelens.pref.autoPauseOnSilence"
        static let keepScreenAwake = "cuelens.pref.keepScreenAwake"
        static let hapticsEnabled = "cuelens.pref.hapticsEnabled"
        static let isDemoCameraEnabled = "cuelens.pref.isDemoCameraEnabled"
        static let activeScriptIDString = "cuelens.pref.activeScriptIDString"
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

    public var hasRequestedPermissions: Bool {
        didSet { defaults.set(hasRequestedPermissions, forKey: Keys.hasRequestedPermissions) }
    }

    public var defaultWPM: Double {
        didSet {
            let clamped = TeleprompterScript.clampWPM(defaultWPM)
            if clamped != defaultWPM {
                defaultWPM = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.defaultWPM)
        }
    }

    public var defaultFontSize: Double {
        didSet {
            let clamped = TeleprompterScript.clampFontSize(defaultFontSize)
            if clamped != defaultFontSize {
                defaultFontSize = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.defaultFontSize)
        }
    }

    public var defaultTextOpacity: Double {
        didSet {
            let clamped = TeleprompterScript.clampTextOpacity(defaultTextOpacity)
            if clamped != defaultTextOpacity {
                defaultTextOpacity = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.defaultTextOpacity)
        }
    }

    public var defaultBackgroundOpacity: Double {
        didSet {
            let clamped = TeleprompterScript.clampBackgroundOpacity(defaultBackgroundOpacity)
            if clamped != defaultBackgroundOpacity {
                defaultBackgroundOpacity = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.defaultBackgroundOpacity)
        }
    }

    public var defaultHorizontalMargin: Double {
        didSet {
            let clamped = TeleprompterScript.clampHorizontalMargin(defaultHorizontalMargin)
            if clamped != defaultHorizontalMargin {
                defaultHorizontalMargin = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.defaultHorizontalMargin)
        }
    }

    public var defaultCountdown: CountdownDurationOption {
        didSet { defaults.set(defaultCountdown.rawValue, forKey: Keys.defaultCountdownSeconds) }
    }

    public var preferredResolution: VideoResolutionPreset {
        didSet { defaults.set(preferredResolution.rawValue, forKey: Keys.preferredResolution) }
    }

    public var preferredCameraLens: CameraLensPosition {
        didSet { defaults.set(preferredCameraLens.rawValue, forKey: Keys.preferredCameraLens) }
    }

    public var preferredOrientationLock: StudioOrientationLock {
        didSet { defaults.set(preferredOrientationLock.rawValue, forKey: Keys.preferredOrientationLock) }
    }

    public var preferredDockMode: PrompterDockMode {
        didSet { defaults.set(preferredDockMode.rawValue, forKey: Keys.preferredDockMode) }
    }

    public var bluetoothRemoteEnabled: Bool {
        didSet { defaults.set(bluetoothRemoteEnabled, forKey: Keys.bluetoothRemoteEnabled) }
    }

    public var autoPauseOnSilence: Bool {
        didSet { defaults.set(autoPauseOnSilence, forKey: Keys.autoPauseOnSilence) }
    }

    public var keepScreenAwake: Bool {
        didSet { defaults.set(keepScreenAwake, forKey: Keys.keepScreenAwake) }
    }

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    public var isDemoCameraEnabled: Bool {
        didSet { defaults.set(isDemoCameraEnabled, forKey: Keys.isDemoCameraEnabled) }
    }

    public var activeScriptIDString: String? {
        didSet { defaults.set(activeScriptIDString, forKey: Keys.activeScriptIDString) }
    }

    public var activeScriptID: UUID? {
        get { activeScriptIDString.flatMap(UUID.init(uuidString:)) }
        set { activeScriptIDString = newValue?.uuidString }
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
            ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
            ?? AppLanguages.systemCode
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode

        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)
        self.hasRequestedPermissions = store.bool(forKey: Keys.hasRequestedPermissions)

        if store.object(forKey: Keys.defaultWPM) != nil {
            self.defaultWPM = TeleprompterScript.clampWPM(store.double(forKey: Keys.defaultWPM))
        } else {
            self.defaultWPM = AppConstants.defaultWPM
        }

        if store.object(forKey: Keys.defaultFontSize) != nil {
            self.defaultFontSize = TeleprompterScript.clampFontSize(store.double(forKey: Keys.defaultFontSize))
        } else {
            self.defaultFontSize = AppConstants.defaultFontSize
        }

        if store.object(forKey: Keys.defaultTextOpacity) != nil {
            self.defaultTextOpacity = TeleprompterScript.clampTextOpacity(store.double(forKey: Keys.defaultTextOpacity))
        } else {
            self.defaultTextOpacity = AppConstants.defaultTextOpacity
        }

        if store.object(forKey: Keys.defaultBackgroundOpacity) != nil {
            self.defaultBackgroundOpacity = TeleprompterScript.clampBackgroundOpacity(store.double(forKey: Keys.defaultBackgroundOpacity))
        } else {
            self.defaultBackgroundOpacity = AppConstants.defaultBackgroundOpacity
        }

        if store.object(forKey: Keys.defaultHorizontalMargin) != nil {
            self.defaultHorizontalMargin = TeleprompterScript.clampHorizontalMargin(store.double(forKey: Keys.defaultHorizontalMargin))
        } else {
            self.defaultHorizontalMargin = AppConstants.defaultHorizontalMargin
        }

        if store.object(forKey: Keys.defaultCountdownSeconds) != nil {
            let raw = store.integer(forKey: Keys.defaultCountdownSeconds)
            self.defaultCountdown = CountdownDurationOption(rawValue: raw) ?? .three
        } else {
            self.defaultCountdown = .three
        }

        self.preferredResolution = store.string(forKey: Keys.preferredResolution)
            .flatMap(VideoResolutionPreset.init(rawValue:)) ?? .hd1080p
        self.preferredCameraLens = store.string(forKey: Keys.preferredCameraLens)
            .flatMap(CameraLensPosition.init(rawValue:)) ?? .front
        self.preferredOrientationLock = store.string(forKey: Keys.preferredOrientationLock)
            .flatMap(StudioOrientationLock.init(rawValue:)) ?? .unlocked
        self.preferredDockMode = store.string(forKey: Keys.preferredDockMode)
            .flatMap(PrompterDockMode.init(rawValue:)) ?? .lensDock

        self.bluetoothRemoteEnabled = store.object(forKey: Keys.bluetoothRemoteEnabled) != nil
            ? store.bool(forKey: Keys.bluetoothRemoteEnabled) : true
        self.autoPauseOnSilence = store.object(forKey: Keys.autoPauseOnSilence) != nil
            ? store.bool(forKey: Keys.autoPauseOnSilence) : true
        self.keepScreenAwake = store.object(forKey: Keys.keepScreenAwake) != nil
            ? store.bool(forKey: Keys.keepScreenAwake) : true
        self.hapticsEnabled = store.object(forKey: Keys.hapticsEnabled) != nil
            ? store.bool(forKey: Keys.hapticsEnabled) : true
        self.isDemoCameraEnabled = store.bool(forKey: Keys.isDemoCameraEnabled)
        self.activeScriptIDString = store.string(forKey: Keys.activeScriptIDString)
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        hasCompletedOnboarding = false
        hasRequestedPermissions = false
        defaultWPM = AppConstants.defaultWPM
        defaultFontSize = AppConstants.defaultFontSize
        defaultTextOpacity = AppConstants.defaultTextOpacity
        defaultBackgroundOpacity = AppConstants.defaultBackgroundOpacity
        defaultHorizontalMargin = AppConstants.defaultHorizontalMargin
        defaultCountdown = .three
        preferredResolution = .hd1080p
        preferredCameraLens = .front
        preferredOrientationLock = .unlocked
        preferredDockMode = .lensDock
        bluetoothRemoteEnabled = true
        autoPauseOnSilence = true
        keepScreenAwake = true
        hapticsEnabled = true
        isDemoCameraEnabled = false
        activeScriptIDString = nil
    }
}
