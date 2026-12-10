import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let hasCompletedOnboarding = "pulselog.pref.hasCompletedOnboarding"
        static let hasAcknowledgedMedicalDisclaimer = "pulselog.pref.hasAcknowledgedMedicalDisclaimer"
        static let hasRequestedNotifications = "pulselog.pref.hasRequestedNotifications"
        static let selectedProfileID = "pulselog.pref.selectedProfileID"
        static let defaultArm = "pulselog.pref.defaultArm"
        static let defaultPosture = "pulselog.pref.defaultPosture"
        static let morningReminderEnabled = "pulselog.pref.morningReminderEnabled"
        static let morningReminderHour = "pulselog.pref.morningReminderHour"
        static let morningReminderMinute = "pulselog.pref.morningReminderMinute"
        static let eveningReminderEnabled = "pulselog.pref.eveningReminderEnabled"
        static let eveningReminderHour = "pulselog.pref.eveningReminderHour"
        static let eveningReminderMinute = "pulselog.pref.eveningReminderMinute"
        static let medicationReminderEnabled = "pulselog.pref.medicationReminderEnabled"
        static let medicationReminderHour = "pulselog.pref.medicationReminderHour"
        static let medicationReminderMinute = "pulselog.pref.medicationReminderMinute"
        static let medicationReminderLabel = "pulselog.pref.medicationReminderLabel"
        static let healthKitAutoSyncEnabled = "pulselog.pref.healthKitAutoSyncEnabled"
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

    public var hasAcknowledgedMedicalDisclaimer: Bool {
        didSet { defaults.set(hasAcknowledgedMedicalDisclaimer, forKey: Keys.hasAcknowledgedMedicalDisclaimer) }
    }

    public var hasRequestedNotifications: Bool {
        didSet { defaults.set(hasRequestedNotifications, forKey: Keys.hasRequestedNotifications) }
    }

    public var selectedProfileIDString: String? {
        didSet {
            if let selectedProfileIDString {
                defaults.set(selectedProfileIDString, forKey: Keys.selectedProfileID)
            } else {
                defaults.removeObject(forKey: Keys.selectedProfileID)
            }
        }
    }

    public var selectedProfileID: UUID? {
        get { selectedProfileIDString.flatMap(UUID.init(uuidString:)) }
        set { selectedProfileIDString = newValue?.uuidString }
    }

    public var defaultArm: MeasurementArm {
        didSet { defaults.set(defaultArm.rawValue, forKey: Keys.defaultArm) }
    }

    public var defaultPosture: MeasurementPosture {
        didSet { defaults.set(defaultPosture.rawValue, forKey: Keys.defaultPosture) }
    }

    public var morningReminderEnabled: Bool {
        didSet { defaults.set(morningReminderEnabled, forKey: Keys.morningReminderEnabled) }
    }

    public var morningReminderHour: Int {
        didSet { defaults.set(max(0, min(23, morningReminderHour)), forKey: Keys.morningReminderHour) }
    }

    public var morningReminderMinute: Int {
        didSet { defaults.set(max(0, min(59, morningReminderMinute)), forKey: Keys.morningReminderMinute) }
    }

    public var eveningReminderEnabled: Bool {
        didSet { defaults.set(eveningReminderEnabled, forKey: Keys.eveningReminderEnabled) }
    }

    public var eveningReminderHour: Int {
        didSet { defaults.set(max(0, min(23, eveningReminderHour)), forKey: Keys.eveningReminderHour) }
    }

    public var eveningReminderMinute: Int {
        didSet { defaults.set(max(0, min(59, eveningReminderMinute)), forKey: Keys.eveningReminderMinute) }
    }

    public var medicationReminderEnabled: Bool {
        didSet { defaults.set(medicationReminderEnabled, forKey: Keys.medicationReminderEnabled) }
    }

    public var medicationReminderHour: Int {
        didSet { defaults.set(max(0, min(23, medicationReminderHour)), forKey: Keys.medicationReminderHour) }
    }

    public var medicationReminderMinute: Int {
        didSet { defaults.set(max(0, min(59, medicationReminderMinute)), forKey: Keys.medicationReminderMinute) }
    }

    public var medicationReminderLabel: String {
        didSet { defaults.set(medicationReminderLabel, forKey: Keys.medicationReminderLabel) }
    }

    public var healthKitAutoSyncEnabled: Bool {
        didSet { defaults.set(healthKitAutoSyncEnabled, forKey: Keys.healthKitAutoSyncEnabled) }
    }

    public var reminderSchedule: BPReminderSchedule {
        BPReminderSchedule(
            morningEnabled: morningReminderEnabled,
            morningHour: morningReminderHour,
            morningMinute: morningReminderMinute,
            eveningEnabled: eveningReminderEnabled,
            eveningHour: eveningReminderHour,
            eveningMinute: eveningReminderMinute,
            medicationEnabled: medicationReminderEnabled,
            medicationHour: medicationReminderHour,
            medicationMinute: medicationReminderMinute,
            medicationLabel: medicationReminderLabel
        )
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
            ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
            ?? AppLanguages.systemCode
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode

        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)
        self.hasAcknowledgedMedicalDisclaimer = store.bool(forKey: Keys.hasAcknowledgedMedicalDisclaimer)
        self.hasRequestedNotifications = store.bool(forKey: Keys.hasRequestedNotifications)
        self.selectedProfileIDString = store.string(forKey: Keys.selectedProfileID)

        self.defaultArm = store.string(forKey: Keys.defaultArm)
            .flatMap(MeasurementArm.init(rawValue:)) ?? .left
        self.defaultPosture = store.string(forKey: Keys.defaultPosture)
            .flatMap(MeasurementPosture.init(rawValue:)) ?? .seated

        self.morningReminderEnabled = store.bool(forKey: Keys.morningReminderEnabled)
        self.morningReminderHour = store.object(forKey: Keys.morningReminderHour) != nil
            ? store.integer(forKey: Keys.morningReminderHour) : 8
        self.morningReminderMinute = store.object(forKey: Keys.morningReminderMinute) != nil
            ? store.integer(forKey: Keys.morningReminderMinute) : 0

        self.eveningReminderEnabled = store.bool(forKey: Keys.eveningReminderEnabled)
        self.eveningReminderHour = store.object(forKey: Keys.eveningReminderHour) != nil
            ? store.integer(forKey: Keys.eveningReminderHour) : 20
        self.eveningReminderMinute = store.object(forKey: Keys.eveningReminderMinute) != nil
            ? store.integer(forKey: Keys.eveningReminderMinute) : 0

        self.medicationReminderEnabled = store.bool(forKey: Keys.medicationReminderEnabled)
        self.medicationReminderHour = store.object(forKey: Keys.medicationReminderHour) != nil
            ? store.integer(forKey: Keys.medicationReminderHour) : 8
        self.medicationReminderMinute = store.object(forKey: Keys.medicationReminderMinute) != nil
            ? store.integer(forKey: Keys.medicationReminderMinute) : 30
        self.medicationReminderLabel = store.string(forKey: Keys.medicationReminderLabel) ?? ""

        self.healthKitAutoSyncEnabled = store.bool(forKey: Keys.healthKitAutoSyncEnabled)
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        hasCompletedOnboarding = false
        hasAcknowledgedMedicalDisclaimer = false
        hasRequestedNotifications = false
        selectedProfileIDString = nil
        defaultArm = .left
        defaultPosture = .seated
        morningReminderEnabled = false
        morningReminderHour = 8
        morningReminderMinute = 0
        eveningReminderEnabled = false
        eveningReminderHour = 20
        eveningReminderMinute = 0
        medicationReminderEnabled = false
        medicationReminderHour = 8
        medicationReminderMinute = 30
        medicationReminderLabel = ""
        healthKitAutoSyncEnabled = false
    }
}
