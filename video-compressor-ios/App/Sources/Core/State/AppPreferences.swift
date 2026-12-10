import Foundation
import Observation

@MainActor
@Observable
public final class AppPreferences {
    public static let shared = AppPreferences()

    private let defaults: UserDefaults

    private enum Keys {
        static let selectedLanguageCode = L10n.languageStorageKey
        static let hasCompletedOnboarding = "clipslim.pref.hasCompletedOnboarding"
        static let defaultPreset = "clipslim.pref.defaultPreset"
        static let defaultCodec = "clipslim.pref.defaultCodec"
        static let defaultResolutionScale = "clipslim.pref.defaultResolutionScale"
        static let defaultFrameRateCap = "clipslim.pref.defaultFrameRateCap"
        static let customTargetMB = "clipslim.pref.customTargetMB"
        static let preserveMetadata = "clipslim.pref.preserveMetadata"
        static let useCleanAudioBitrate = "clipslim.pref.useCleanAudioBitrate"
        static let stripAudio = "clipslim.pref.stripAudio"
        static let hapticsEnabled = "clipslim.pref.hapticsEnabled"
        static let autoSaveToPhotos = "clipslim.pref.autoSaveToPhotos"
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

    public var defaultPreset: CompressionPreset {
        didSet { defaults.set(defaultPreset.rawValue, forKey: Keys.defaultPreset) }
    }

    public var defaultCodec: VideoCodecChoice {
        didSet { defaults.set(defaultCodec.rawValue, forKey: Keys.defaultCodec) }
    }

    public var defaultResolutionScale: ResolutionScaleOption {
        didSet { defaults.set(defaultResolutionScale.rawValue, forKey: Keys.defaultResolutionScale) }
    }

    public var defaultFrameRateCap: FrameRateCapOption {
        didSet { defaults.set(defaultFrameRateCap.rawValue, forKey: Keys.defaultFrameRateCap) }
    }

    public var customTargetMB: Double {
        didSet {
            let clamped = max(AppConstants.customTargetMinMB, min(AppConstants.customTargetMaxMB, customTargetMB))
            if clamped != customTargetMB {
                customTargetMB = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.customTargetMB)
        }
    }

    public var preserveMetadata: Bool {
        didSet { defaults.set(preserveMetadata, forKey: Keys.preserveMetadata) }
    }

    public var useCleanAudioBitrate: Bool {
        didSet { defaults.set(useCleanAudioBitrate, forKey: Keys.useCleanAudioBitrate) }
    }

    public var stripAudio: Bool {
        didSet { defaults.set(stripAudio, forKey: Keys.stripAudio) }
    }

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }

    public var autoSaveToPhotos: Bool {
        didSet { defaults.set(autoSaveToPhotos, forKey: Keys.autoSaveToPhotos) }
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let storedLanguage = store.string(forKey: Keys.selectedLanguageCode)
            ?? UserDefaults.standard.string(forKey: Keys.selectedLanguageCode)
            ?? AppLanguages.systemCode
        self.selectedLanguageCode = AppLanguages.isValidCode(storedLanguage) ? storedLanguage : AppLanguages.systemCode

        self.hasCompletedOnboarding = store.bool(forKey: Keys.hasCompletedOnboarding)
        self.defaultPreset = store.string(forKey: Keys.defaultPreset)
            .flatMap(CompressionPreset.init(rawValue:)) ?? .balancedHEVC
        self.defaultCodec = store.string(forKey: Keys.defaultCodec)
            .flatMap(VideoCodecChoice.init(rawValue:)) ?? .hevc
        self.defaultResolutionScale = store.string(forKey: Keys.defaultResolutionScale)
            .flatMap(ResolutionScaleOption.init(rawValue:)) ?? .original
        self.defaultFrameRateCap = store.string(forKey: Keys.defaultFrameRateCap)
            .flatMap(FrameRateCapOption.init(rawValue:)) ?? .original

        let storedTarget = store.object(forKey: Keys.customTargetMB) != nil
            ? store.double(forKey: Keys.customTargetMB)
            : AppConstants.defaultCustomTargetMB
        self.customTargetMB = max(AppConstants.customTargetMinMB, min(AppConstants.customTargetMaxMB, storedTarget))

        self.preserveMetadata = store.object(forKey: Keys.preserveMetadata) != nil
            ? store.bool(forKey: Keys.preserveMetadata) : true
        self.useCleanAudioBitrate = store.object(forKey: Keys.useCleanAudioBitrate) != nil
            ? store.bool(forKey: Keys.useCleanAudioBitrate) : false
        self.stripAudio = store.object(forKey: Keys.stripAudio) != nil
            ? store.bool(forKey: Keys.stripAudio) : false
        self.hapticsEnabled = store.object(forKey: Keys.hapticsEnabled) != nil
            ? store.bool(forKey: Keys.hapticsEnabled) : true
        self.autoSaveToPhotos = store.object(forKey: Keys.autoSaveToPhotos) != nil
            ? store.bool(forKey: Keys.autoSaveToPhotos) : false
    }

    public func currentSettings(for presetOverride: CompressionPreset? = nil) -> CompressionSettings {
        let activePreset = presetOverride ?? defaultPreset
        if activePreset == .customTargetMB {
            return CompressionSettings(
                preset: activePreset,
                codec: defaultCodec,
                resolutionScale: defaultResolutionScale,
                frameRateCap: defaultFrameRateCap,
                customTargetMB: customTargetMB,
                preserveMetadata: preserveMetadata,
                useCleanAudioBitrate: useCleanAudioBitrate,
                stripAudio: stripAudio
            )
        }
        return CompressionSettings.forPreset(
            activePreset,
            customTargetMB: customTargetMB,
            preserveMetadata: preserveMetadata,
            useCleanAudioBitrate: useCleanAudioBitrate,
            stripAudio: stripAudio
        )
    }

    public func resetAll() {
        selectedLanguageCode = AppLanguages.systemCode
        hasCompletedOnboarding = false
        defaultPreset = .balancedHEVC
        defaultCodec = .hevc
        defaultResolutionScale = .original
        defaultFrameRateCap = .original
        customTargetMB = AppConstants.defaultCustomTargetMB
        preserveMetadata = true
        useCleanAudioBitrate = false
        stripAudio = false
        hapticsEnabled = true
        autoSaveToPhotos = false
    }
}
