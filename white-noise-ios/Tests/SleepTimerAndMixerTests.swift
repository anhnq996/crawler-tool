import SwiftData
import XCTest
@testable import WhiteNoise

@MainActor
final class SleepTimerAndMixerTests: XCTestCase {
    func testFreeTierRestrictsToSingleLayerWhileProAllowsSixLayersAndToneEQ() {
        let suiteName = "hushdrift.tests.store.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let store = HDStoreManager(defaults: testDefaults)
        store.applyUITestProOverride(false)
        let prefs = AppPreferences(defaults: testDefaults)
        let engine = SleepAudioEngine(
            renderController: AudioRenderController(),
            storeManager: store,
            preferences: prefs
        )

        XCTAssertEqual(engine.maxAllowedLayers, 1)
        XCTAssertFalse(store.canUseToneEQ())
        XCTAssertFalse(store.canUseWidgets())

        // In free tier, stacking a second sound switches the 1 active slot instead of growing past 1
        XCTAssertTrue(engine.toggleSound(.rain, allowStacking: true))
        XCTAssertEqual(engine.layers.count, 1)
        XCTAssertEqual(engine.layers.first?.soundType, .rain)

        // Direct addLayer returns false when at free limit
        XCTAssertFalse(engine.addLayer(.brownNoise))

        // Pro unlocks up to 6 layers and biquad Tone EQ
        store.applyUITestProOverride(true)
        XCTAssertEqual(engine.maxAllowedLayers, 6)
        XCTAssertTrue(store.canUseToneEQ())

        for sound in [ProceduralSoundType.pinkNoise, .brownNoise, .greenNoise, .boxFan, .oceanSurf] {
            XCTAssertTrue(engine.addLayer(sound))
        }
        XCTAssertEqual(engine.layers.count, 6)
        XCTAssertFalse(engine.addLayer(.cabinDrone))

        if let firstID = engine.layers.first?.id {
            engine.applyEQPreset(id: firstID, preset: .warmSleep)
            XCTAssertEqual(engine.layers.first?.lowGainDB, 3.5)
            XCTAssertEqual(engine.layers.first?.highGainDB, -5.5)
        }
    }

    func testSleepTimerAutomaticFadeOutRecordsSessionToNamedContainer() throws {
        let schema = Schema([SavedSoundMix.self, SleepTimerSession.self])
        let config = ModelConfiguration("hushdrift-timer-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let suiteName = "hushdrift.tests.timer.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let store = HDStoreManager(defaults: testDefaults)
        store.applyUITestProOverride(true)
        let prefs = AppPreferences(defaults: testDefaults)
        prefs.defaultFadeInSeconds = 0.0
        prefs.defaultFadeOutSeconds = 5.0

        let engine = SleepAudioEngine(
            renderController: AudioRenderController(),
            storeManager: store,
            preferences: prefs
        )

        var recordedCount = 0
        engine.onSessionCompleted = { session in
            context.insert(session)
            try? context.save()
            recordedCount += 1
        }

        engine.setSleepTimer(seconds: 30.0)
        engine.play()
        XCTAssertTrue(engine.isPlaying)
        XCTAssertFalse(engine.isFadingOut)

        // Advance near endDate within fadeOutSeconds window -> triggers automatic fade-out
        let endDate = try XCTUnwrap(engine.timerEndDate)
        engine.advanceTimerTick(now: endDate.addingTimeInterval(-3.0))
        XCTAssertTrue(engine.isFadingOut)

        // Render enough offline samples for the 3-second fade ramp to finish completely
        _ = engine.renderController.renderOfflineStereo(frameCount: 150_000, sampleRate: 44_100.0)
        engine.advanceTimerTick(now: endDate.addingTimeInterval(0.5))

        XCTAssertFalse(engine.isPlaying)
        XCTAssertFalse(engine.isFadingOut)
        XCTAssertEqual(recordedCount, 1)

        let fetched = try context.fetch(FetchDescriptor<SleepTimerSession>())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertTrue(fetched.first?.completedNaturally == true)
    }

    func testLoadAllNightMixClearsTimerAndStopImmediatelyPreservesRemainingTime() async {
        let suiteName = "hushdrift.tests.allnight.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let store = HDStoreManager(defaults: testDefaults)
        store.applyUITestProOverride(false)
        await store.refreshEntitlements()
        XCTAssertFalse(store.isPro)

        store.applyUITestProOverride(true)
        await store.refreshEntitlements()
        XCTAssertTrue(store.isPro)

        let prefs = AppPreferences(defaults: testDefaults)
        let engine = SleepAudioEngine(
            renderController: AudioRenderController(),
            storeManager: store,
            preferences: prefs
        )

        engine.setSleepTimer(seconds: 600.0)
        engine.play()
        XCTAssertTrue(engine.isPlaying)
        XCTAssertNotNil(engine.timerEndDate)

        engine.stopImmediately(recordSession: false)
        XCTAssertFalse(engine.isPlaying)
        XCTAssertNil(engine.timerEndDate)
        XCTAssertGreaterThan(engine.timerRemainingSeconds ?? 0, 590.0)
        XCTAssertLessThanOrEqual(engine.timerRemainingSeconds ?? 0, 600.0)

        let allNightMix = SavedSoundMix(
            title: "All Night Rain",
            category: .sleep,
            masterVolume: 0.7,
            defaultTimerMinutes: 0,
            layers: [SoundLayerConfig(soundType: .rain)]
        )
        XCTAssertTrue(engine.loadMix(allNightMix, startPlayback: false))
        XCTAssertNil(engine.timerTotalSeconds)
        XCTAssertNil(engine.timerRemainingSeconds)
        XCTAssertNil(engine.timerEndDate)
    }
}
