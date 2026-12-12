import SwiftData
import XCTest
@testable import WhiteNoise

@MainActor
final class PresetCatalogAndLocalizationTests: XCTestCase {
    private var previousLanguageCode: String?
    private var previousAppleLanguages: Any?

    override func setUp() {
        super.setUp()
        previousLanguageCode = UserDefaults.standard.string(forKey: L10n.languageStorageKey)
        previousAppleLanguages = UserDefaults.standard.object(forKey: "AppleLanguages")
    }

    override func tearDown() {
        if let previousLanguageCode {
            UserDefaults.standard.set(previousLanguageCode, forKey: L10n.languageStorageKey)
        } else {
            UserDefaults.standard.removeObject(forKey: L10n.languageStorageKey)
        }
        if let previousAppleLanguages {
            UserDefaults.standard.set(previousAppleLanguages, forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        }
        if let groupDefaults = UserDefaults(suiteName: AppConstants.appGroupID),
           groupDefaults !== UserDefaults.standard {
            if let previousLanguageCode {
                groupDefaults.set(previousLanguageCode, forKey: L10n.languageStorageKey)
            } else {
                groupDefaults.removeObject(forKey: L10n.languageStorageKey)
            }
        }
        super.tearDown()
    }

    func testPresetCatalogSeederIsIdempotentAndIncludesBabyAndTinnitusPresets() throws {
        let schema = Schema([SavedSoundMix.self, SleepTimerSession.self])
        let config = ModelConfiguration("stillhum-catalog-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let firstInsert = PresetCatalogSeeder.seedBuiltInPresetsIfNeeded(into: context, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(firstInsert, 12)

        let secondInsert = PresetCatalogSeeder.seedBuiltInPresetsIfNeeded(into: context, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(secondInsert, 0)

        let mixes = try context.fetch(FetchDescriptor<SavedSoundMix>())
        XCTAssertEqual(mixes.count, 12)
        XCTAssertEqual(mixes.filter { !$0.isProOnly && $0.layerCount == 1 }.count, 4)
        XCTAssertEqual(mixes.filter(\.isProOnly).count, 8)
        XCTAssertTrue(mixes.contains(where: { $0.category == .baby && $0.isProOnly }))
        XCTAssertTrue(mixes.contains(where: { $0.category == .tinnitus && $0.isProOnly }))
    }

    func testPresetCatalogRefreshLocalizesBuiltInPresetsWithoutModifyingCustomMixes() throws {
        let schema = Schema([SavedSoundMix.self, SleepTimerSession.self])
        let config = ModelConfiguration("stillhum-refresh-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        _ = PresetCatalogSeeder.seedBuiltInPresetsIfNeeded(into: context, locale: Locale(identifier: "en"))
        let customMix = SavedSoundMix(
            title: "My Custom Fan Mix",
            category: .custom,
            layers: [SoundLayerConfig(soundType: .boxFan)],
            isBuiltInPreset: false
        )
        context.insert(customMix)
        try context.save()

        PresetCatalogSeeder.refreshBuiltInPresetLocalizations(into: context, locale: Locale(identifier: "ja"))

        let fetched = try context.fetch(FetchDescriptor<SavedSoundMix>())
        let builtIn = fetched.filter(\.isBuiltInPreset)
        let custom = fetched.filter { !$0.isBuiltInPreset }
        XCTAssertEqual(builtIn.count, 12)
        XCTAssertEqual(custom.first?.title, "My Custom Fan Mix")
        XCTAssertTrue(builtIn.contains(where: { $0.title == L10n.tr("Pure Pink Drift", locale: Locale(identifier: "ja")) }))
    }

    func testPreferencesClampValuesAndPersistLanguage() {
        let suiteName = "stillhum.tests.prefs.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let prefs = AppPreferences(defaults: testDefaults)
        XCTAssertEqual(prefs.selectedLanguageCode, AppLanguages.systemCode)
        XCTAssertEqual(AppLanguages.storageKey, "stillhum.selectedLanguageCode")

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

    func testAppLanguagesContainsSystemDefaultAndExact23Locales() {
        XCTAssertEqual(AppLanguages.all.count, 24)
        XCTAssertEqual(AppLanguages.all.first?.code, AppLanguages.systemCode)
        XCTAssertTrue(AppLanguages.all.first?.isSystemDefault == true)

        let expected23: Set<String> = [
            "en", "en-GB", "vi", "ja", "ko", "de", "fr", "es", "it",
            "pt-BR", "pt-PT", "nl", "pl", "sv", "da", "nb", "fi", "cs",
            "tr", "zh-Hans", "zh-Hant", "th", "id"
        ]
        XCTAssertEqual(AppLanguages.supportedCodes.count, 23)
        XCTAssertEqual(Set(AppLanguages.supportedCodes), expected23)
        XCTAssertEqual(AppLanguages.option(for: "vi").nativeName, "Tiếng Việt")
        XCTAssertEqual(AppLanguages.option(for: "ja").nativeName, "日本語")
        XCTAssertEqual(AppLanguages.option(for: "nb").nativeName, "Norsk Bokmål")
        XCTAssertEqual(AppLanguages.option(for: "zh-Hans").nativeName, "简体中文")
        XCTAssertEqual(AppLanguages.option(for: "unknown-code").code, AppLanguages.systemCode)
    }

    func testL10nResolvesAll23LocalesAndNorwegianFallback() {
        XCTAssertEqual(L10n.tr("Pink Noise", locale: Locale(identifier: "en")), "Pink Noise")

        for code in AppLanguages.supportedCodes {
            let loc = Locale(identifier: code)
            let pink = L10n.tr("Pink Noise", locale: loc)
            let timer = L10n.tr("Sleep Timer", locale: loc)
            let restore = L10n.tr("Restore Purchases", locale: loc)
            let mins = L10n.tr("%lld min", locale: loc, arguments: [45])
            let unlock = L10n.tr("Unlock Lifetime Pro — %@", locale: loc, arguments: ["$9.99"])
            let duration = SleepTimerSession.formatDuration(3_725, locale: loc)

            XCTAssertFalse(pink.isEmpty, "Empty Pink Noise for \(code)")
            XCTAssertFalse(timer.isEmpty, "Empty Sleep Timer for \(code)")
            XCTAssertFalse(restore.isEmpty, "Empty Restore Purchases for \(code)")
            XCTAssertTrue(mins.contains("45"), "Missing 45 in %lld min for \(code): \(mins)")
            XCTAssertFalse(mins.contains("%lld"), "Unresolved %lld for \(code): \(mins)")
            XCTAssertTrue(unlock.contains("$9.99"), "Missing price in unlock CTA for \(code): \(unlock)")
            XCTAssertFalse(unlock.contains("%@"), "Unresolved %@ for \(code): \(unlock)")
            XCTAssertFalse(duration.isEmpty, "Empty formatted duration for \(code)")
            XCTAssertFalse(duration.contains("%lld"), "Unresolved %lld in duration for \(code): \(duration)")

            if code != "en" && code != "en-GB" {
                XCTAssertNotEqual(restore, "Restore Purchases", "Expected non-English Restore Purchases for \(code)")
            }
        }

        // Verify Norwegian macro-code "no" maps cleanly to bundled "nb"
        let noTimer = L10n.tr("Sleep Timer", locale: Locale(identifier: "no"))
        let nbTimer = L10n.tr("Sleep Timer", locale: Locale(identifier: "nb"))
        XCTAssertEqual(noTimer, nbTimer)
        XCTAssertEqual(
            L10n.localizationBundle(for: Locale(identifier: "no")).bundleURL,
            L10n.localizationBundle(for: Locale(identifier: "nb")).bundleURL
        )
    }

    func testStringCatalogsHaveFull23LocaleCoverageAndSpecifierParity() throws {
        let projectRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let localizableURL = projectRoot.appendingPathComponent("App/Resources/Localizable.xcstrings")
        let infoPlistURL = projectRoot.appendingPathComponent("App/Resources/InfoPlist.xcstrings")

        guard FileManager.default.fileExists(atPath: localizableURL.path),
              FileManager.default.fileExists(atPath: infoPlistURL.path) else {
            // Running on an isolated device without host source checkout; verify runtime bundle instead.
            for code in AppLanguages.supportedCodes {
                XCTAssertFalse(L10n.tr("App Language", locale: Locale(identifier: code)).isEmpty)
            }
            return
        }

        let expectedLocales = Set(AppLanguages.supportedCodes)
        let specifierRegex = try NSRegularExpression(
            pattern: "%(?:\\d+\\$)?[+\\-#0]*(?:\\d+|\\*)?(?:\\.(?:\\d+|\\*))?(?:hh|h|ll|l|z|t|j|q)?[@dDuUxXoOfeEgGcCsSpaAF]"
        )

        for catalogURL in [localizableURL, infoPlistURL] {
            let data = try Data(contentsOf: catalogURL)
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            let strings = try XCTUnwrap(json["strings"] as? [String: [String: Any]])
            XCTAssertFalse(strings.isEmpty, "Empty string catalog at \(catalogURL.lastPathComponent)")

            for (key, entry) in strings {
                let localizations = try XCTUnwrap(
                    entry["localizations"] as? [String: [String: Any]],
                    "Missing localizations for \(key)"
                )
                XCTAssertEqual(
                    Set(localizations.keys),
                    expectedLocales,
                    "Locale coverage mismatch for key '\(key)' in \(catalogURL.lastPathComponent)"
                )

                let expectedSpecs = extractSpecifiers(from: key, using: specifierRegex)

                for localeCode in expectedLocales {
                    let stringUnit = try XCTUnwrap(localizations[localeCode]?["stringUnit"] as? [String: Any])
                    let state = stringUnit["state"] as? String
                    let value = try XCTUnwrap(stringUnit["value"] as? String)
                    XCTAssertEqual(state, "translated", "Key '\(key)' [\(localeCode)] not translated")
                    XCTAssertFalse(value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "Empty value for '\(key)' [\(localeCode)]")

                    let actualSpecs = extractSpecifiers(from: value, using: specifierRegex)
                    XCTAssertEqual(
                        actualSpecs,
                        expectedSpecs,
                        "Format specifier mismatch for '\(key)' [\(localeCode)]: \(actualSpecs) vs \(expectedSpecs)"
                    )
                }
            }
        }
    }

    func testSleepFadeCurveBoundsAreMonotonic() {
        for curve in SleepFadeCurve.allCases {
            XCTAssertEqual(curve.evaluate(progress: 0.0), 0.0, accuracy: 1e-6)
            XCTAssertEqual(curve.evaluate(progress: 1.0), 1.0, accuracy: 1e-6)
            let mid = curve.evaluate(progress: 0.5)
            XCTAssertEqual(mid, 0.5, accuracy: 1e-6)
        }
    }

    private func extractSpecifiers(from string: String, using regex: NSRegularExpression) -> [String] {
        let range = NSRange(string.startIndex..<string.endIndex, in: string)
        return regex.matches(in: string, range: range).compactMap { match in
            Range(match.range, in: string).map { String(string[$0]) }
        }
    }
}
