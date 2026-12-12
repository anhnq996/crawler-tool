import SwiftData
import XCTest
@testable import WhiteNoise

@MainActor
final class SleepTimerAndMixerTests: XCTestCase {
    func testFreeTierRestrictsToSingleLayerWhileProAllowsSixLayersAndToneEQ() {
        let suiteName = "stillhum.tests.store.\(UUID().uuidString)"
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

        let freeCount = ProceduralSoundType.allCases.filter { !$0.isProOnly }.count
        let proCount = ProceduralSoundType.allCases.filter(\.isProOnly).count
        XCTAssertEqual(freeCount, 9)
        XCTAssertEqual(proCount, 41)

        let newlyAddedProSounds: [ProceduralSoundType] = [
            .blueNoise, .violetNoise, .grayNoise,
            .summerThunderstorm, .recedingTide, .riverRapids, .steadyShower, .meadowWind,
            .nightFrogs, .summerCicadas, .forestWalk, .windChimes, .cabinWoodstove,
            .vinylCrackle, .clockTicking, .tableFan, .dishwasherHum, .washingMachine,
            .nightSailboat, .distantHighway, .deltaSleepTone, .thetaCalmTone, .babyShush,
            .chillLofi, .acousticGuitar,
        ]
        XCTAssertEqual(newlyAddedProSounds.count, 25)
        for proSound in newlyAddedProSounds {
            XCTAssertTrue(proSound.isProOnly, "\(proSound.rawValue) must be Pro-only")
            XCTAssertFalse(store.canUseSound(proSound), "Free user must not unlock \(proSound.rawValue)")
            XCTAssertFalse(engine.addLayer(proSound), "Free user must not add Pro layer \(proSound.rawValue)")
        }

        XCTAssertEqual(engine.maxAllowedLayers, 1)
        XCTAssertTrue(store.canUseSound(.rain))
        XCTAssertFalse(store.canUseSound(.cozyFireplace))
        XCTAssertFalse(store.canUseToneEQ())
        XCTAssertFalse(store.canSaveCustomMix())
        XCTAssertFalse(store.canExportBackup())
        XCTAssertFalse(store.canUseWidgets())

        // Fallback packages default Annual Pro ($8.99 w/ 7-day trial) first, Lifetime Pro ($14.99) second
        let fallbackPackages = HDStoreManager.deterministicFallbackPackages(locale: Locale(identifier: "en_US"))
        XCTAssertEqual(fallbackPackages.count, 2)
        XCTAssertEqual(fallbackPackages.first?.productID, AppConstants.annualProductID)
        XCTAssertEqual(fallbackPackages.first?.localizedPriceString, "$8.99")
        XCTAssertEqual(fallbackPackages.first?.hasFreeTrial, true)
        XCTAssertEqual(fallbackPackages.last?.productID, AppConstants.lifetimeProductID)
        XCTAssertEqual(fallbackPackages.last?.localizedPriceString, "$14.99")

        // In free tier, stacking a second Free sound switches the 1 active slot instead of growing past 1
        XCTAssertTrue(engine.toggleSound(.rain, allowStacking: true))
        XCTAssertEqual(engine.layers.count, 1)
        XCTAssertEqual(engine.layers.first?.soundType, .rain)

        // Direct addLayer returns false when at free limit or for Pro sound
        XCTAssertFalse(engine.addLayer(.brownNoise))
        XCTAssertFalse(engine.addLayer(.cozyFireplace))

        // Pro unlocks all 50 sounds, up to 6 layers, custom mixes, backup, Widgets, and biquad Tone EQ
        store.applyUITestProOverride(true)
        for proSound in newlyAddedProSounds {
            XCTAssertTrue(store.canUseSound(proSound), "Pro user should unlock \(proSound.rawValue)")
        }
        XCTAssertEqual(engine.maxAllowedLayers, 6)
        XCTAssertTrue(store.canUseSound(.cozyFireplace))
        XCTAssertTrue(store.canUseToneEQ())
        XCTAssertTrue(store.canSaveCustomMix())
        XCTAssertTrue(store.canExportBackup())
        XCTAssertTrue(store.canUseWidgets())

        for sound in [ProceduralSoundType.pinkNoise, .brownNoise, .greenNoise, .cozyFireplace, .oceanSurf] {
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

    func testProSoundPreviewRuns15SecondsThenRestoresPreviousFreeLayerAndPromotesOnUpgrade() {
        let suiteName = "stillhum.tests.preview.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let store = HDStoreManager(defaults: testDefaults)
        store.applyUITestProOverride(false)
        let prefs = AppPreferences(defaults: testDefaults)
        prefs.defaultFadeInSeconds = 0.0

        let engine = SleepAudioEngine(
            renderController: AudioRenderController(),
            storeManager: store,
            preferences: prefs
        )

        var sessionCount = 0
        engine.onSessionCompleted = { _ in
            sessionCount += 1
        }

        // Start on a Free sound
        XCTAssertTrue(engine.toggleSound(.brownNoise, allowStacking: false))
        XCTAssertEqual(engine.layers.first?.soundType, .brownNoise)

        // Tapping a Pro sound starts a 15-second live preview
        let start = Date()
        engine.startProSoundPreview(.cozyFireplace, now: start)
        XCTAssertEqual(engine.previewingProSound, .cozyFireplace)
        XCTAssertEqual(engine.layers.first?.soundType, .cozyFireplace)
        XCTAssertEqual(engine.previewRemainingSeconds, 15.0, accuracy: 0.1)
        XCTAssertTrue(engine.isPlaying)
        XCTAssertNil(engine.timerEndDate)

        // Advance to 14s -> enters smooth fade-out
        engine.advanceTimerTick(now: start.addingTimeInterval(14.0))
        XCTAssertTrue(engine.isFadingOut)
        XCTAssertEqual(engine.previewRemainingSeconds, 1.0, accuracy: 0.1)

        // Finish fade-out -> stops playback, sets ended banner, restores .brownNoise, records 0 sleep sessions
        _ = engine.renderController.renderOfflineStereo(frameCount: 88_200, sampleRate: 44_100.0)
        engine.advanceTimerTick(now: start.addingTimeInterval(16.0))
        XCTAssertFalse(engine.isPlaying)
        XCTAssertNil(engine.previewingProSound)
        XCTAssertEqual(engine.lastPreviewedProSound, .cozyFireplace)
        XCTAssertTrue(engine.showProPreviewEndedBanner)
        XCTAssertEqual(engine.layers.first?.soundType, .brownNoise)
        XCTAssertEqual(sessionCount, 0)

        // Start another preview and upgrade to Pro mid-preview -> promotes seamlessly
        let secondStart = Date()
        engine.startProSoundPreview(.warmPiano, now: secondStart)
        XCTAssertEqual(engine.previewingProSound, .warmPiano)
        store.applyUITestProOverride(true)
        engine.enforceEntitlementTierLimits()
        XCTAssertNil(engine.previewingProSound)
        XCTAssertFalse(engine.showProPreviewEndedBanner)
        XCTAssertEqual(engine.layers.first?.soundType, .warmPiano)
        XCTAssertTrue(engine.isPlaying)
    }

    func testSleepTimerAutomaticFadeOutRecordsSessionToNamedContainer() throws {
        let schema = Schema([SavedSoundMix.self, SleepTimerSession.self])
        let config = ModelConfiguration("stillhum-timer-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let suiteName = "stillhum.tests.timer.\(UUID().uuidString)"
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
        let suiteName = "stillhum.tests.allnight.\(UUID().uuidString)"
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

    func testEditingPresetLayersAndTimerPersistsAcrossSeederAndAppliesToEngine() throws {
        let schema = Schema([SavedSoundMix.self, SleepTimerSession.self])
        let config = ModelConfiguration("stillhum-edit-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        _ = PresetCatalogSeeder.seedBuiltInPresetsIfNeeded(into: context, locale: Locale(identifier: "en_US"))
        let mixes = try context.fetch(FetchDescriptor<SavedSoundMix>())
        let targetMix = try XCTUnwrap(mixes.first(where: { $0.isBuiltInPreset && !$0.isProOnly }))

        // Simulate editing preset in SaveMixSheetView (.edit mode)
        let editedLayers = [
            SoundLayerConfig(soundType: .rainOnWindow, volume: 0.65),
            SoundLayerConfig(soundType: .cozyFireplace, volume: 0.45)
        ]
        targetMix.title = "Custom Night Porch"
        targetMix.layers = editedLayers
        targetMix.defaultTimerMinutes = 27
        targetMix.isBuiltInPreset = false
        targetMix.isProOnly = true
        targetMix.updatedAt = Date()
        try context.save()

        // Re-running seeder & localization refresh must NOT overwrite or duplicate the customized mix
        let secondInsert = PresetCatalogSeeder.seedBuiltInPresetsIfNeeded(into: context, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(secondInsert, 0)
        PresetCatalogSeeder.refreshBuiltInPresetLocalizations(into: context, locale: Locale(identifier: "ja"))

        let refetched = try XCTUnwrap(
            try context.fetch(FetchDescriptor<SavedSoundMix>()).first(where: { $0.id == targetMix.id })
        )
        XCTAssertEqual(refetched.title, "Custom Night Porch")
        XCTAssertFalse(refetched.isBuiltInPreset)
        XCTAssertEqual(refetched.defaultTimerMinutes, 27)
        XCTAssertEqual(refetched.layers.map(\.soundType), [.rainOnWindow, .cozyFireplace])

        let suiteName = "stillhum.tests.editengine.\(UUID().uuidString)"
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

        // A 1-layer Pro sound mix stays blocked for Free users
        let singleProMix = SavedSoundMix(
            title: "Fireplace Only",
            category: .custom,
            defaultTimerMinutes: 30,
            layers: [SoundLayerConfig(soundType: .cozyFireplace)],
            isBuiltInPreset: false,
            isProOnly: true
        )
        XCTAssertFalse(engine.loadMix(singleProMix, startPlayback: false))

        // Pro user loads both customized multi-layer mix and single Pro mix cleanly
        store.applyUITestProOverride(true)
        XCTAssertTrue(engine.loadMix(singleProMix, startPlayback: false))
        XCTAssertTrue(engine.loadMix(refetched, startPlayback: false))
        XCTAssertEqual(engine.layers.map(\.soundType), [.rainOnWindow, .cozyFireplace])
        XCTAssertEqual(engine.layers.first?.volume ?? 0.0, 0.65, accuracy: 0.001)
        XCTAssertEqual(engine.timerTotalSeconds ?? 0.0, 27.0 * 60.0, accuracy: 0.5)

        // Changing timer to 0 (All Night) clears the engine countdown when reloaded
        refetched.defaultTimerMinutes = 0
        try context.save()
        XCTAssertTrue(engine.loadMix(refetched, startPlayback: false))
        XCTAssertNil(engine.timerTotalSeconds)
        XCTAssertNil(engine.timerRemainingSeconds)
    }

    func testSoundAuditionPlaysRestoresPreviousMixAndCapsLockedProAuditionAt15Seconds() {
        let suiteName = "stillhum.tests.audition.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let store = HDStoreManager(defaults: testDefaults)
        store.applyUITestProOverride(false)
        let prefs = AppPreferences(defaults: testDefaults)
        prefs.defaultFadeInSeconds = 0.0

        let engine = SleepAudioEngine(
            renderController: AudioRenderController(),
            storeManager: store,
            preferences: prefs
        )

        var sessionCount = 0
        engine.onSessionCompleted = { _ in
            sessionCount += 1
        }

        // 1. Start on a Free sound with an active 30-min timer
        engine.setSleepTimer(seconds: 1_800.0)
        XCTAssertTrue(engine.toggleSound(.brownNoise, allowStacking: false))
        XCTAssertEqual(engine.layers.first?.soundType, .brownNoise)
        XCTAssertTrue(engine.isPlaying)
        let originalMasterVolume = engine.masterVolume

        // Auditioning a second Free sound plays immediately without a 15s cap and preserves the original snapshot
        engine.startAudition(sound: .rain)
        XCTAssertTrue(engine.isAuditioning(sound: .rain))
        XCTAssertNil(engine.auditionRemainingSeconds)
        XCTAssertNil(engine.timerEndDate)
        XCTAssertEqual(engine.layers.first?.soundType, .rain)

        // Switching to another sound preserves the very first snapshot (.brownNoise)
        engine.startAudition(sound: .pinkNoise)
        XCTAssertTrue(engine.isAuditioning(sound: .pinkNoise))
        XCTAssertFalse(engine.isAuditioning(sound: .rain))
        XCTAssertEqual(engine.layers.first?.soundType, .pinkNoise)

        // Stopping audition restores the previous playing sound and resumes timer countdown
        engine.stopAudition(restorePrevious: true)
        XCTAssertNil(engine.activeAudition)
        XCTAssertEqual(engine.layers.first?.soundType, .brownNoise)
        XCTAssertTrue(engine.isPlaying)
        XCTAssertNotNil(engine.timerEndDate)
        XCTAssertEqual(sessionCount, 0)

        // 2. Free user auditioning a locked Pro sound gets a 15-second cap and auto-restores without Mixer preview banner
        let start = Date()
        engine.startAudition(sound: .cozyFireplace, now: start)
        XCTAssertTrue(engine.isAuditioning(sound: .cozyFireplace))
        XCTAssertEqual(engine.auditionRemainingSeconds ?? 0.0, 15.0, accuracy: 0.1)

        engine.advanceTimerTick(now: start.addingTimeInterval(14.2))
        XCTAssertTrue(engine.isFadingOut)
        XCTAssertEqual(engine.auditionRemainingSeconds ?? 0.0, 0.8, accuracy: 0.1)

        _ = engine.renderController.renderOfflineStereo(frameCount: 88_200, sampleRate: 44_100.0)
        engine.advanceTimerTick(now: start.addingTimeInterval(16.0))
        XCTAssertNil(engine.activeAudition)
        XCTAssertFalse(engine.showProPreviewEndedBanner)
        XCTAssertEqual(engine.layers.first?.soundType, .brownNoise)
        XCTAssertTrue(engine.isPlaying)
        XCTAssertEqual(sessionCount, 0)

        // 3. Draft mix audition supports live layer/volume updates and restores cleanly
        store.applyUITestProOverride(true)
        engine.stopImmediately(recordSession: false)
        XCTAssertFalse(engine.isPlaying)

        let draft = [
            SoundLayerConfig(soundType: .oceanSurf, volume: 0.6),
            SoundLayerConfig(soundType: .warmPiano, volume: 0.4),
        ]
        engine.startAudition(draftLayers: draft, masterVolume: 0.55)
        XCTAssertTrue(engine.isAuditioningDraftMix)
        XCTAssertNil(engine.auditionRemainingSeconds)
        XCTAssertEqual(engine.layers.map(\.soundType), [.oceanSurf, .warmPiano])
        XCTAssertEqual(engine.masterVolume, 0.55, accuracy: 0.001)

        let updatedDraft = [
            SoundLayerConfig(soundType: .oceanSurf, volume: 0.8),
            SoundLayerConfig(soundType: .warmPiano, volume: 0.5),
            SoundLayerConfig(soundType: .rainOnWindow, volume: 0.3),
        ]
        engine.updateDraftMixAudition(layers: updatedDraft, masterVolume: 0.7)
        XCTAssertEqual(engine.layers.map(\.soundType), [.oceanSurf, .warmPiano, .rainOnWindow])
        XCTAssertEqual(engine.masterVolume, 0.7, accuracy: 0.001)

        engine.stopAudition(restorePrevious: true)
        XCTAssertNil(engine.activeAudition)
        XCTAssertFalse(engine.isPlaying)
        XCTAssertEqual(engine.layers.first?.soundType, .brownNoise)
        XCTAssertEqual(engine.masterVolume, originalMasterVolume, accuracy: 0.001)
        XCTAssertEqual(sessionCount, 0)
    }
}
