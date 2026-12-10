import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let hasCompletedOnboarding = "vaultscan.pref.hasCompletedOnboarding"
        static let defaultFilter = "vaultscan.pref.defaultFilter"
        static let defaultPageSize = "vaultscan.pref.defaultPageSize"
        static let defaultExportDPI = "vaultscan.pref.defaultExportDPI"
        static let autoOCREnabled = "vaultscan.pref.autoOCREnabled"
        static let biometricLockEnabled = "vaultscan.pref.biometricLockEnabled"
        static let hapticsEnabled = "vaultscan.pref.hapticsEnabled"
        static let libraryGridView = "vaultscan.pref.libraryGridView"
        static let sortOrder = "vaultscan.pref.sortOrder"
        static let savedSignatureFileName = "vaultscan.pref.savedSignatureFileName"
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

    public var defaultFilter: ScanFilterPreset {
        didSet { defaults.set(defaultFilter.rawValue, forKey: Keys.defaultFilter) }
    }

    public var defaultPageSize: PDFPageSize {
        didSet { defaults.set(defaultPageSize.rawValue, forKey: Keys.defaultPageSize) }
    }

    public var defaultExportDPI: PDFExportDPI {
        didSet { defaults.set(defaultExportDPI.rawValue, forKey: Keys.defaultExportDPI) }
    }

    public var autoOCREnabled: Bool {
        didSet { defaults.set(autoOCREnabled, forKey: Keys.autoOCREnabled) }
    }

    public var biometricLockEnabled: Bool {
        didSet { defaults.set(biometricLockEnabled, forKey: Keys.biometricLockEnabled) }
    }

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    public var libraryGridView: Bool {
        didSet { defaults.set(libraryGridView, forKey: Keys.libraryGridView) }
    }

    public var sortOrder: DocumentSortOrder {
        didSet { defaults.set(sortOrder.rawValue, forKey: Keys.sortOrder) }
    }

    public var savedSignatureFileName: String? {
        didSet {
            if let savedSignatureFileName {
                defaults.set(savedSignatureFileName, forKey: Keys.savedSignatureFileName)
            } else {
                defaults.removeObject(forKey: Keys.savedSignatureFileName)
            }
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
        self.defaultFilter = store.string(forKey: Keys.defaultFilter)
            .flatMap(ScanFilterPreset.init(rawValue:)) ?? .magicColor
        self.defaultPageSize = store.string(forKey: Keys.defaultPageSize)
            .flatMap(PDFPageSize.init(rawValue:)) ?? .a4
        let rawDPI = store.object(forKey: Keys.defaultExportDPI) != nil
            ? store.integer(forKey: Keys.defaultExportDPI)
            : PDFExportDPI.balanced150.rawValue
        self.defaultExportDPI = PDFExportDPI(rawValue: rawDPI) ?? .balanced150
        self.autoOCREnabled = store.object(forKey: Keys.autoOCREnabled) != nil
            ? store.bool(forKey: Keys.autoOCREnabled) : true
        self.biometricLockEnabled = store.bool(forKey: Keys.biometricLockEnabled)
        self.hapticsEnabled = store.object(forKey: Keys.hapticsEnabled) != nil
            ? store.bool(forKey: Keys.hapticsEnabled) : true
        self.libraryGridView = store.object(forKey: Keys.libraryGridView) != nil
            ? store.bool(forKey: Keys.libraryGridView) : true
        self.sortOrder = store.string(forKey: Keys.sortOrder)
            .flatMap(DocumentSortOrder.init(rawValue:)) ?? .newestFirst
        self.savedSignatureFileName = store.string(forKey: Keys.savedSignatureFileName)
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        hasCompletedOnboarding = false
        defaultFilter = .magicColor
        defaultPageSize = .a4
        defaultExportDPI = .balanced150
        autoOCREnabled = true
        biometricLockEnabled = false
        hapticsEnabled = true
        libraryGridView = true
        sortOrder = .newestFirst
        savedSignatureFileName = nil
    }
}
