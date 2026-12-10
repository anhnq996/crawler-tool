import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let hasCompletedOnboarding = "decibellab.pref.hasCompletedOnboarding"
        static let hasRequestedMicrophonePermission = "decibellab.pref.hasRequestedMicrophonePermission"
        static let preferredWeighting = "decibellab.pref.preferredWeighting"
        static let preferredResponseSpeed = "decibellab.pref.preferredResponseSpeed"
        static let dosimeterStandard = "decibellab.pref.dosimeterStandard"
        static let calibrationOffsetDB = "decibellab.pref.calibrationOffsetDB"
        static let monitorPreset = "decibellab.pref.monitorPreset"
        static let monitorThresholdDB = "decibellab.pref.monitorThresholdDB"
        static let monitorAlertHapticsEnabled = "decibellab.pref.monitorAlertHapticsEnabled"
        static let keepScreenAwake = "decibellab.pref.keepScreenAwake"
        static let hapticsEnabled = "decibellab.pref.hapticsEnabled"
        static let isDemoSignalEnabled = "decibellab.pref.isDemoSignalEnabled"
        static let demoScenario = "decibellab.pref.demoScenario"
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

    public var hasRequestedMicrophonePermission: Bool {
        didSet { defaults.set(hasRequestedMicrophonePermission, forKey: Keys.hasRequestedMicrophonePermission) }
    }

    public var preferredWeighting: FrequencyWeighting {
        didSet { defaults.set(preferredWeighting.rawValue, forKey: Keys.preferredWeighting) }
    }

    public var preferredResponseSpeed: MeterResponseSpeed {
        didSet { defaults.set(preferredResponseSpeed.rawValue, forKey: Keys.preferredResponseSpeed) }
    }

    public var dosimeterStandard: DosimeterStandard {
        didSet { defaults.set(dosimeterStandard.rawValue, forKey: Keys.dosimeterStandard) }
    }

    public var calibrationOffsetDB: Double {
        didSet {
            let clamped = min(
                AppConstants.maxCalibrationOffsetDB,
                max(AppConstants.minCalibrationOffsetDB, (calibrationOffsetDB * 2.0).rounded() / 2.0)
            )
            if clamped != calibrationOffsetDB {
                calibrationOffsetDB = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.calibrationOffsetDB)
        }
    }

    public var monitorPreset: AcousticEnvironmentPreset {
        didSet { defaults.set(monitorPreset.rawValue, forKey: Keys.monitorPreset) }
    }

    public var monitorThresholdDB: Double {
        didSet {
            let clamped = min(
                AppConstants.maxMonitorThresholdDB,
                max(AppConstants.minMonitorThresholdDB, monitorThresholdDB.rounded())
            )
            if clamped != monitorThresholdDB {
                monitorThresholdDB = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.monitorThresholdDB)
        }
    }

    public var monitorAlertHapticsEnabled: Bool {
        didSet { defaults.set(monitorAlertHapticsEnabled, forKey: Keys.monitorAlertHapticsEnabled) }
    }

    public var keepScreenAwake: Bool {
        didSet { defaults.set(keepScreenAwake, forKey: Keys.keepScreenAwake) }
    }

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    public var isDemoSignalEnabled: Bool {
        didSet { defaults.set(isDemoSignalEnabled, forKey: Keys.isDemoSignalEnabled) }
    }

    public var demoScenario: DemoSignalScenario {
        didSet { defaults.set(demoScenario.rawValue, forKey: Keys.demoScenario) }
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
            ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
            ?? AppLanguages.systemCode
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode

        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)
        self.hasRequestedMicrophonePermission = store.bool(forKey: Keys.hasRequestedMicrophonePermission)
        self.preferredWeighting = store.string(forKey: Keys.preferredWeighting)
            .flatMap(FrequencyWeighting.init(rawValue:)) ?? .aWeighted
        self.preferredResponseSpeed = store.string(forKey: Keys.preferredResponseSpeed)
            .flatMap(MeterResponseSpeed.init(rawValue:)) ?? .fast
        self.dosimeterStandard = store.string(forKey: Keys.dosimeterStandard)
            .flatMap(DosimeterStandard.init(rawValue:)) ?? .niosh

        if store.object(forKey: Keys.calibrationOffsetDB) != nil {
            let rawOffset = store.double(forKey: Keys.calibrationOffsetDB)
            self.calibrationOffsetDB = min(AppConstants.maxCalibrationOffsetDB, max(AppConstants.minCalibrationOffsetDB, rawOffset))
        } else {
            self.calibrationOffsetDB = AppConstants.defaultCalibrationOffsetDB
        }

        self.monitorPreset = store.string(forKey: Keys.monitorPreset)
            .flatMap(AcousticEnvironmentPreset.init(rawValue:)) ?? .babyNursery

        if store.object(forKey: Keys.monitorThresholdDB) != nil {
            let rawThreshold = store.double(forKey: Keys.monitorThresholdDB)
            self.monitorThresholdDB = min(AppConstants.maxMonitorThresholdDB, max(AppConstants.minMonitorThresholdDB, rawThreshold))
        } else {
            self.monitorThresholdDB = AcousticEnvironmentPreset.babyNursery.defaultThresholdDB
        }

        self.monitorAlertHapticsEnabled = store.object(forKey: Keys.monitorAlertHapticsEnabled) != nil
            ? store.bool(forKey: Keys.monitorAlertHapticsEnabled) : true
        self.keepScreenAwake = store.object(forKey: Keys.keepScreenAwake) != nil
            ? store.bool(forKey: Keys.keepScreenAwake) : false
        self.hapticsEnabled = store.object(forKey: Keys.hapticsEnabled) != nil
            ? store.bool(forKey: Keys.hapticsEnabled) : true
        self.isDemoSignalEnabled = store.bool(forKey: Keys.isDemoSignalEnabled)
        self.demoScenario = store.string(forKey: Keys.demoScenario)
            .flatMap(DemoSignalScenario.init(rawValue:)) ?? .officeConversation
    }

    public func applyMonitorPreset(_ preset: AcousticEnvironmentPreset) {
        monitorPreset = preset
        if preset != .custom {
            monitorThresholdDB = preset.defaultThresholdDB
        }
    }

    public func resetCalibration() {
        calibrationOffsetDB = AppConstants.defaultCalibrationOffsetDB
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        hasCompletedOnboarding = false
        hasRequestedMicrophonePermission = false
        preferredWeighting = .aWeighted
        preferredResponseSpeed = .fast
        dosimeterStandard = .niosh
        calibrationOffsetDB = AppConstants.defaultCalibrationOffsetDB
        monitorPreset = .babyNursery
        monitorThresholdDB = AcousticEnvironmentPreset.babyNursery.defaultThresholdDB
        monitorAlertHapticsEnabled = true
        keepScreenAwake = false
        hapticsEnabled = true
        isDemoSignalEnabled = false
        demoScenario = .officeConversation
    }
}
