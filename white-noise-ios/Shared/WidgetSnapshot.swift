import Foundation

public struct WidgetSoundLayerSummary: Codable, Hashable, Identifiable, Sendable {
    public var id: String { soundType.rawValue }
    public let soundType: ProceduralSoundType
    public let volume: Double

    public init(soundType: ProceduralSoundType, volume: Double) {
        self.soundType = soundType
        self.volume = min(1.0, max(0.0, volume))
    }
}

public struct WidgetPresetSummary: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let name: String
    public let category: PresetCategory
    public let layerCount: Int
    public let primarySound: ProceduralSoundType
    public let isProOnly: Bool

    public init(
        id: UUID,
        name: String,
        category: PresetCategory,
        layerCount: Int,
        primarySound: ProceduralSoundType,
        isProOnly: Bool
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.layerCount = max(1, layerCount)
        self.primarySound = primarySound
        self.isProOnly = isProOnly
    }
}

public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let isPlaying: Bool
    public let activeMixTitle: String
    public let activeLayers: [WidgetSoundLayerSummary]
    public let timerRemainingSeconds: TimeInterval?
    public let timerTotalSeconds: TimeInterval?
    public let timerEndDate: Date?
    public let quickPresets: [WidgetPresetSummary]
    public let savedMixCount: Int
    public let totalSleepMinutesThisWeek: Double
    public let isPro: Bool
    public let updatedAt: Date

    public init(
        isPlaying: Bool,
        activeMixTitle: String,
        activeLayers: [WidgetSoundLayerSummary],
        timerRemainingSeconds: TimeInterval?,
        timerTotalSeconds: TimeInterval?,
        timerEndDate: Date?,
        quickPresets: [WidgetPresetSummary],
        savedMixCount: Int,
        totalSleepMinutesThisWeek: Double,
        isPro: Bool,
        updatedAt: Date = Date()
    ) {
        self.isPlaying = isPlaying
        self.activeMixTitle = activeMixTitle
        self.activeLayers = activeLayers
        self.timerRemainingSeconds = timerRemainingSeconds
        self.timerTotalSeconds = timerTotalSeconds
        self.timerEndDate = timerEndDate
        self.quickPresets = quickPresets
        self.savedMixCount = max(0, savedMixCount)
        self.totalSleepMinutesThisWeek = max(0, totalSleepMinutesThisWeek)
        self.isPro = isPro
        self.updatedAt = updatedAt
    }

    public static func empty(isPro: Bool = false, locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        WidgetSnapshot(
            isPlaying: false,
            activeMixTitle: ProceduralSoundType.pinkNoise.localizedTitle(locale: locale),
            activeLayers: [WidgetSoundLayerSummary(soundType: .pinkNoise, volume: 0.68)],
            timerRemainingSeconds: nil,
            timerTotalSeconds: nil,
            timerEndDate: nil,
            quickPresets: [],
            savedMixCount: 0,
            totalSleepMinutesThisWeek: 0,
            isPro: isPro,
            updatedAt: Date()
        )
    }

    public static func placeholder(locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let presets = [
            WidgetPresetSummary(
                id: UUID(),
                name: L10n.tr("Nursery Womb & Dryer", locale: locale),
                category: .baby,
                layerCount: 3,
                primarySound: .wombHeartbeat,
                isProOnly: true
            ),
            WidgetPresetSummary(
                id: UUID(),
                name: L10n.tr("Tinnitus Relief Green Notch", locale: locale),
                category: .tinnitus,
                layerCount: 3,
                primarySound: .greenNoise,
                isProOnly: true
            ),
            WidgetPresetSummary(
                id: UUID(),
                name: L10n.tr("Gentle Night Rain", locale: locale),
                category: .sleep,
                layerCount: 1,
                primarySound: .rain,
                isProOnly: false
            )
        ]

        return WidgetSnapshot(
            isPlaying: true,
            activeMixTitle: L10n.tr("Cozy Rain & Fireplace", locale: locale),
            activeLayers: [
                WidgetSoundLayerSummary(soundType: .rainOnWindow, volume: 0.72),
                WidgetSoundLayerSummary(soundType: .cozyFireplace, volume: 0.58)
            ],
            timerRemainingSeconds: 2_280,
            timerTotalSeconds: 2_700,
            timerEndDate: Date().addingTimeInterval(2_280),
            quickPresets: presets,
            savedMixCount: 12,
            totalSleepMinutesThisWeek: 420,
            isPro: true,
            updatedAt: Date()
        )
    }
}

public enum WidgetSnapshotStore {
    private static let snapshotKey = "stillhum.widget.snapshot.v1"

    public static func save(_ snapshot: WidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = try? JSONEncoder().encode(snapshot) else {
            return
        }
        defaults.set(data, forKey: snapshotKey)
    }

    public static func load() -> WidgetSnapshot? {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = defaults.data(forKey: snapshotKey),
              let decoded = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return nil
        }
        return decoded
    }
}
