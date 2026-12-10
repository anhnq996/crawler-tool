import Foundation
import SwiftData

public enum PresetCatalogSeeder {
    private static let builtInPresetIDs: [UUID] = [
        UUID(uuidString: "10000000-0000-4000-8000-000000000001")!,
        UUID(uuidString: "10000000-0000-4000-8000-000000000002")!,
        UUID(uuidString: "10000000-0000-4000-8000-000000000003")!,
        UUID(uuidString: "10000000-0000-4000-8000-000000000004")!,
        UUID(uuidString: "10000000-0000-4000-8000-000000000005")!,
        UUID(uuidString: "10000000-0000-4000-8000-000000000006")!,
        UUID(uuidString: "10000000-0000-4000-8000-000000000007")!,
        UUID(uuidString: "10000000-0000-4000-8000-000000000008")!
    ]

    private typealias BuiltInPresetSpec = (
        id: UUID,
        title: String,
        subtitle: String,
        category: PresetCategory,
        masterVolume: Double,
        timerMinutes: Int,
        fadeOutSeconds: Double,
        isProOnly: Bool,
        layers: [SoundLayerConfig]
    )

    private static func builtInSpecs(locale: Locale) -> [BuiltInPresetSpec] {
        [
            (
                builtInPresetIDs[0],
                L10n.tr("Pure Pink Drift", locale: locale),
                L10n.tr("Single-layer Voss-McCartney -3 dB/oct pink noise for effortless sleep.", locale: locale),
                .sleep,
                0.72,
                45,
                15,
                false,
                [SoundLayerConfig(soundType: .pinkNoise, volume: 0.72)]
            ),
            (
                builtInPresetIDs[1],
                L10n.tr("Warm Rainy Window", locale: locale),
                L10n.tr("Continuous procedural rainfall with soft droplet dispersion.", locale: locale),
                .sleep,
                0.70,
                60,
                20,
                false,
                [SoundLayerConfig(soundType: .rain, volume: 0.74)]
            ),
            (
                builtInPresetIDs[2],
                L10n.tr("Deep Focus Brown", locale: locale),
                L10n.tr("Low-frequency -6 dB/oct brown masking for reading and study.", locale: locale),
                .focus,
                0.74,
                90,
                10,
                false,
                [SoundLayerConfig(soundType: .brownNoise, volume: 0.76)]
            ),
            (
                builtInPresetIDs[3],
                L10n.tr("Nursery Womb & Shush", locale: locale),
                L10n.tr("64 BPM womb heartbeat layered with soft pink shush & warm nursery EQ.", locale: locale),
                .baby,
                0.65,
                60,
                30,
                true,
                [
                    SoundLayerConfig(soundType: .wombHeartbeat, volume: 0.75, lowGainDB: 2.0, midGainDB: -3.0, highGainDB: -8.0),
                    SoundLayerConfig(soundType: .pinkNoise, volume: 0.42, lowGainDB: 1.0, midGainDB: -2.0, highGainDB: -6.0),
                    SoundLayerConfig(soundType: .rain, volume: 0.25, lowGainDB: 0.0, midGainDB: -3.0, highGainDB: -7.0)
                ]
            ),
            (
                builtInPresetIDs[4],
                L10n.tr("Midnight Box Fan & Rain", locale: locale),
                L10n.tr("Classic bedroom box fan smoothed with steady night rainfall.", locale: locale),
                .baby,
                0.68,
                480,
                25,
                true,
                [
                    SoundLayerConfig(soundType: .boxFan, volume: 0.68, lowGainDB: 3.0, midGainDB: -1.5, highGainDB: -5.0),
                    SoundLayerConfig(soundType: .rain, volume: 0.48, lowGainDB: 1.5, midGainDB: -2.0, highGainDB: -4.0)
                ]
            ),
            (
                builtInPresetIDs[5],
                L10n.tr("Tinnitus Relief Green Notch", locale: locale),
                L10n.tr("500 Hz green noise blended with pink & rain and gentle upper rolloff.", locale: locale),
                .tinnitus,
                0.70,
                90,
                20,
                true,
                [
                    SoundLayerConfig(soundType: .greenNoise, volume: 0.72, lowGainDB: 1.5, midGainDB: 2.5, highGainDB: -4.5),
                    SoundLayerConfig(soundType: .pinkNoise, volume: 0.36, lowGainDB: 1.0, midGainDB: 0.5, highGainDB: -4.0),
                    SoundLayerConfig(soundType: .rain, volume: 0.32, lowGainDB: 0.0, midGainDB: 1.5, highGainDB: -3.5)
                ]
            ),
            (
                builtInPresetIDs[6],
                L10n.tr("Coastal Night Surf", locale: locale),
                L10n.tr("Slow ocean swells underpinned by warm brown tide and soft rain.", locale: locale),
                .sleep,
                0.74,
                90,
                25,
                true,
                [
                    SoundLayerConfig(soundType: .oceanSurf, volume: 0.76, lowGainDB: 2.5, midGainDB: -1.0, highGainDB: -3.5),
                    SoundLayerConfig(soundType: .brownNoise, volume: 0.38, lowGainDB: 3.0, midGainDB: -2.0, highGainDB: -6.0),
                    SoundLayerConfig(soundType: .rain, volume: 0.28, lowGainDB: 0.0, midGainDB: -1.5, highGainDB: -4.0)
                ]
            ),
            (
                builtInPresetIDs[7],
                L10n.tr("Red-Eye Cabin Sleep", locale: locale),
                L10n.tr("Pressurized aircraft drone + brown & pink acoustic shield for travel.", locale: locale),
                .focus,
                0.76,
                120,
                15,
                true,
                [
                    SoundLayerConfig(soundType: .cabinDrone, volume: 0.70, lowGainDB: 2.0, midGainDB: -1.0, highGainDB: -4.0),
                    SoundLayerConfig(soundType: .brownNoise, volume: 0.45, lowGainDB: 2.5, midGainDB: -2.0, highGainDB: -5.0),
                    SoundLayerConfig(soundType: .pinkNoise, volume: 0.28, lowGainDB: 0.0, midGainDB: -1.0, highGainDB: -3.0)
                ]
            )
        ]
    }

    @MainActor
    @discardableResult
    public static func seedBuiltInPresetsIfNeeded(
        into context: ModelContext,
        locale: Locale = L10n.activeLocale
    ) -> Int {
        let existing = (try? context.fetch(FetchDescriptor<SavedSoundMix>())) ?? []
        let existingIDs = Set(existing.map(\.id))
        let specs = builtInSpecs(locale: locale)

        var inserted = 0
        for (index, spec) in specs.enumerated() where !existingIDs.contains(spec.id) {
            let mix = SavedSoundMix(
                id: spec.id,
                title: spec.title,
                subtitle: spec.subtitle,
                category: spec.category,
                masterVolume: spec.masterVolume,
                defaultTimerMinutes: spec.timerMinutes,
                fadeOutSeconds: spec.fadeOutSeconds,
                layers: spec.layers,
                isBuiltInPreset: true,
                isFavorite: index == 0 || index == 3,
                isProOnly: spec.isProOnly,
                createdAt: Date().addingTimeInterval(Double(-index * 60)),
                updatedAt: Date().addingTimeInterval(Double(-index * 60))
            )
            context.insert(mix)
            inserted += 1
        }

        if inserted > 0 {
            try? context.save()
        }
        return inserted
    }

    @MainActor
    public static func refreshBuiltInPresetLocalizations(
        into context: ModelContext,
        locale: Locale = L10n.activeLocale
    ) {
        let existing = (try? context.fetch(FetchDescriptor<SavedSoundMix>())) ?? []
        guard !existing.isEmpty else { return }

        var specsByID: [UUID: BuiltInPresetSpec] = [:]
        for spec in builtInSpecs(locale: locale) {
            specsByID[spec.id] = spec
        }

        var modified = false
        for mix in existing where mix.isBuiltInPreset {
            guard let spec = specsByID[mix.id] else { continue }
            if mix.title != spec.title || mix.subtitle != spec.subtitle {
                mix.title = spec.title
                mix.subtitle = spec.subtitle
                modified = true
            }
        }
        if modified {
            try? context.save()
        }
    }

    @MainActor
    @discardableResult
    public static func seedSampleSleepSessionsIfNeeded(
        into context: ModelContext,
        locale: Locale = L10n.activeLocale,
        forceReset: Bool = false
    ) -> Int {
        if forceReset {
            let existing = (try? context.fetch(FetchDescriptor<SleepTimerSession>())) ?? []
            for session in existing where session.isDemo {
                context.delete(session)
            }
        }

        let current = (try? context.fetch(FetchDescriptor<SleepTimerSession>())) ?? []
        if !forceReset && current.contains(where: \.isDemo) {
            return 0
        }

        let now = Date()
        let specs: [(title: String, category: PresetCategory, layers: Int, summary: String, hoursAgo: Double, planned: Double, actual: Double, natural: Bool)] = [
            (
                L10n.tr("Pure Pink Drift", locale: locale),
                .sleep,
                1,
                ProceduralSoundType.pinkNoise.localizedTitle(locale: locale),
                10.0,
                2_700,
                2_700,
                true
            ),
            (
                L10n.tr("Nursery Womb & Shush", locale: locale),
                .baby,
                3,
                "\(ProceduralSoundType.wombHeartbeat.localizedTitle(locale: locale)) + \(ProceduralSoundType.pinkNoise.localizedTitle(locale: locale))",
                34.0,
                3_600,
                3_600,
                true
            ),
            (
                L10n.tr("Tinnitus Relief Green Notch", locale: locale),
                .tinnitus,
                3,
                "\(ProceduralSoundType.greenNoise.localizedTitle(locale: locale)) + \(ProceduralSoundType.rain.localizedTitle(locale: locale))",
                58.0,
                5_400,
                4_200,
                false
            )
        ]

        var inserted = 0
        for spec in specs {
            let start = now.addingTimeInterval(-spec.hoursAgo * 3600.0)
            let session = SleepTimerSession(
                mixID: nil,
                mixTitle: spec.title,
                category: spec.category,
                layerCount: spec.layers,
                layerSummary: spec.summary,
                startedAt: start,
                endedAt: start.addingTimeInterval(spec.actual),
                plannedDurationSeconds: spec.planned,
                actualDurationSeconds: spec.actual,
                fadeOutSeconds: 15.0,
                completedNaturally: spec.natural,
                isDemo: true
            )
            context.insert(session)
            inserted += 1
        }

        try? context.save()
        return inserted
    }
}
