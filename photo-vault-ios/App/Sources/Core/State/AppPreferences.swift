import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let hasCompletedOnboarding = "aegisvault.pref.hasCompletedOnboarding"
        static let biometricUnlockEnabled = "aegisvault.pref.biometricUnlockEnabled"
        static let privacyCurtainEnabled = "aegisvault.pref.privacyCurtainEnabled"
        static let autoLockTimeoutRaw = "aegisvault.pref.autoLockTimeout"
        static let hapticsEnabled = "aegisvault.pref.hapticsEnabled"
        static let preferredSortOrder = "aegisvault.pref.preferredSortOrder"
        static let lastBackupTimestamp = "aegisvault.pref.lastBackupTimestamp"
        static let preferredPinLength = "aegisvault.pref.preferredPinLength"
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

    public var biometricUnlockEnabled: Bool {
        didSet { defaults.set(biometricUnlockEnabled, forKey: Keys.biometricUnlockEnabled) }
    }

    public var privacyCurtainEnabled: Bool {
        didSet { defaults.set(privacyCurtainEnabled, forKey: Keys.privacyCurtainEnabled) }
    }

    public var autoLockTimeout: AutoLockTimeout {
        didSet { defaults.set(autoLockTimeout.rawValue, forKey: Keys.autoLockTimeoutRaw) }
    }

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    public var preferredSortOrder: VaultSortOrder {
        didSet { defaults.set(preferredSortOrder.rawValue, forKey: Keys.preferredSortOrder) }
    }

    public var lastBackupDate: Date? {
        didSet {
            if let lastBackupDate {
                defaults.set(lastBackupDate.timeIntervalSince1970, forKey: Keys.lastBackupTimestamp)
            } else {
                defaults.removeObject(forKey: Keys.lastBackupTimestamp)
            }
        }
    }

    public var preferredPinLength: Int {
        didSet {
            let clamped = preferredPinLength == 6 ? 6 : 4
            if clamped != preferredPinLength {
                preferredPinLength = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.preferredPinLength)
        }
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
            ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
            ?? AppLanguages.systemCode
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode

        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)
        self.biometricUnlockEnabled = store.bool(forKey: Keys.biometricUnlockEnabled)
        self.privacyCurtainEnabled = store.object(forKey: Keys.privacyCurtainEnabled) != nil
            ? store.bool(forKey: Keys.privacyCurtainEnabled) : true

        if store.object(forKey: Keys.autoLockTimeoutRaw) != nil {
            let rawTimeout = store.integer(forKey: Keys.autoLockTimeoutRaw)
            self.autoLockTimeout = AutoLockTimeout(rawValue: rawTimeout) ?? .immediate
        } else {
            self.autoLockTimeout = .immediate
        }

        self.hapticsEnabled = store.object(forKey: Keys.hapticsEnabled) != nil
            ? store.bool(forKey: Keys.hapticsEnabled) : true
        self.preferredSortOrder = store.string(forKey: Keys.preferredSortOrder)
            .flatMap(VaultSortOrder.init(rawValue:)) ?? .newestFirst

        if store.object(forKey: Keys.lastBackupTimestamp) != nil {
            let ts = store.double(forKey: Keys.lastBackupTimestamp)
            self.lastBackupDate = ts > 0 ? Date(timeIntervalSince1970: ts) : nil
        } else {
            self.lastBackupDate = nil
        }

        let storedPinLength = store.integer(forKey: Keys.preferredPinLength)
        self.preferredPinLength = storedPinLength == 6 ? 6 : 4
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        hasCompletedOnboarding = false
        biometricUnlockEnabled = false
        privacyCurtainEnabled = true
        autoLockTimeout = .immediate
        hapticsEnabled = true
        preferredSortOrder = .newestFirst
        lastBackupDate = nil
        preferredPinLength = 4
    }
}
