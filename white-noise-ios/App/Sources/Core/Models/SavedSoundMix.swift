import Foundation
import SwiftData

@Model
public final class SavedSoundMix {
    public var id: UUID = UUID()
    public var title: String = ""
    public var subtitle: String = ""
    public var categoryRaw: String = PresetCategory.sleep.rawValue
    public var masterVolume: Double = 0.75
    public var defaultTimerMinutes: Int = AppConstants.defaultTimerMinutes
    public var fadeOutSeconds: Double = AppConstants.defaultFadeOutSeconds
    public var layersData: Data = Data()
    public var isBuiltInPreset: Bool = false
    public var isFavorite: Bool = false
    public var isProOnly: Bool = false
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var lastPlayedAt: Date? = nil

    public init(
        id: UUID = UUID(),
        title: String,
        subtitle: String = "",
        category: PresetCategory = .custom,
        masterVolume: Double = 0.75,
        defaultTimerMinutes: Int = AppConstants.defaultTimerMinutes,
        fadeOutSeconds: Double = AppConstants.defaultFadeOutSeconds,
        layers: [SoundLayerConfig] = [SoundLayerConfig(soundType: .pinkNoise)],
        isBuiltInPreset: Bool = false,
        isFavorite: Bool = false,
        isProOnly: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        lastPlayedAt: Date? = nil
    ) {
        self.id = id
        self.title = Self.sanitizeTitle(title, fallbackCategory: category)
        self.subtitle = subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        self.categoryRaw = category.rawValue
        self.masterVolume = min(1.0, max(0.0, masterVolume))
        self.defaultTimerMinutes = max(0, min(AppConstants.maxCustomTimerMinutes, defaultTimerMinutes))
        self.fadeOutSeconds = min(AppConstants.maxFadeOutSeconds, max(AppConstants.minFadeOutSeconds, fadeOutSeconds))
        self.layersData = Self.encodeLayers(layers)
        self.isBuiltInPreset = isBuiltInPreset
        self.isFavorite = isFavorite
        self.isProOnly = isProOnly
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.lastPlayedAt = lastPlayedAt
    }

    public var category: PresetCategory {
        get { PresetCategory(rawValue: categoryRaw) ?? .custom }
        set { categoryRaw = newValue.rawValue }
    }

    public var layers: [SoundLayerConfig] {
        get { Self.decodeLayers(layersData) }
        set {
            layersData = Self.encodeLayers(Array(newValue.prefix(AppConstants.proMaxActiveLayers)))
            updatedAt = Date()
        }
    }

    public var layerCount: Int {
        max(1, layers.count)
    }

    public var primarySound: ProceduralSoundType {
        layers.first?.soundType ?? .pinkNoise
    }

    public func layerSummaryText(locale: Locale = L10n.activeLocale) -> String {
        let active = layers
        guard !active.isEmpty else {
            return ProceduralSoundType.pinkNoise.localizedTitle(locale: locale)
        }
        return active
            .map { $0.soundType.localizedTitle(locale: locale) }
            .joined(separator: " + ")
    }

    public func toWidgetSummary() -> WidgetPresetSummary {
        WidgetPresetSummary(
            id: id,
            name: title,
            category: category,
            layerCount: layerCount,
            primarySound: primarySound,
            isProOnly: isProOnly
        )
    }

    public static func encodeLayers(_ layers: [SoundLayerConfig]) -> Data {
        let clamped = Array(layers.prefix(AppConstants.proMaxActiveLayers))
        return (try? JSONEncoder().encode(clamped)) ?? Data()
    }

    public static func decodeLayers(_ data: Data) -> [SoundLayerConfig] {
        guard !data.isEmpty,
              let decoded = try? JSONDecoder().decode([SoundLayerConfig].self, from: data),
              !decoded.isEmpty else {
            return [SoundLayerConfig(soundType: .pinkNoise)]
        }
        return Array(decoded.prefix(AppConstants.proMaxActiveLayers))
    }

    public static func sanitizeTitle(
        _ raw: String,
        fallbackCategory: PresetCategory = .custom,
        locale: Locale = L10n.activeLocale
    ) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallbackCategory.localizedTitle(locale: locale) : trimmed
    }
}
