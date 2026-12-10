import SwiftData
import XCTest
@testable import WhiteNoise

@MainActor
final class PresetCatalogAndLocalizationTests: XCTestCase {
    func testPresetCatalogSeederIsIdempotentAndIncludesBabyAndTinnitusPresets() throws {
        let schema = Schema([SavedSoundMix.self, SleepTimerSession.self])
        let config = ModelConfiguration("hushdrift-catalog-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let firstInsert = PresetCatalogSeeder.seedBuiltInPresetsIfNeeded(into: context, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(firstInsert, 8)

        let secondInsert = PresetCatalogSeeder.seedBuiltInPresetsIfNeeded(into: context, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(secondInsert, 0)

        let mixes = try context.fetch(FetchDescriptor<SavedSoundMix>())
        XCTAssertEqual(mixes.count, 8)
        XCTAssertTrue(mixes.contains(where: { $0.category == .baby && $0.isProOnly }))
        XCTAssertTrue(mixes.contains(where: { $0.category == .tinnitus && $0.isProOnly }))
        XCTAssertTrue(mixes.contains(where: { !$0.isProOnly && $0.layerCount == 1 }))
    }

    func testPreferencesClampValuesAndPersistLanguage() {
        let suiteName = "hushdrift.tests.prefs.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let prefs = AppPreferences(defaults: testDefaults)
        prefs.defaultFadeInSeconds = 999.0
        XCTAssertEqual(prefs.defaultFadeInSeconds, AppConstants.maxFadeInSeconds)

        prefs.defaultFadeOutSeconds = 0.0
        XCTAssertEqual(prefs.defaultFadeOutSeconds, AppConstants.minFadeOutSeconds)

        prefs.defaultSleepTimerMinutes = 2_000
        XCTAssertEqual(prefs.defaultSleepTimerMinutes, AppConstants.maxCustomTimerMinutes)

        prefs.selectedLanguageCode = "vi"
        XCTAssertEqual(prefs.effectiveLocale.identifier, "vi")

        prefs.selectedLanguageCode = "invalid-code"
        XCTAssertEqual(prefs.selectedLanguageCode, AppLanguages.systemCode)
    }

    func testSleepFadeCurveBoundsAreMonotonic() {
        for curve in SleepFadeCurve.allCases {
            XCTAssertEqual(curve.evaluate(progress: 0.0), 0.0, accuracy: 1e-6)
            XCTAssertEqual(curve.evaluate(progress: 1.0), 1.0, accuracy: 1e-6)
            let mid = curve.evaluate(progress: 0.5)
            XCTAssertEqual(mid, 0.5, accuracy: 1e-6)
        }
    }
}
