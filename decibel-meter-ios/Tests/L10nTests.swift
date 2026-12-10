import XCTest
@testable import DecibelMeter

final class L10nTests: XCTestCase {
    private var previousLanguageCode: String?
    private var previousGroupLanguageCode: String?
    private var previousAppleLanguages: Any?

    override func setUp() {
        super.setUp()
        previousLanguageCode = UserDefaults.standard.string(forKey: L10n.languageStorageKey)
        previousGroupLanguageCode = UserDefaults(suiteName: AppConstants.appGroupID)?
            .string(forKey: L10n.languageStorageKey)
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
            if let previousGroupLanguageCode {
                groupDefaults.set(previousGroupLanguageCode, forKey: L10n.languageStorageKey)
            } else {
                groupDefaults.removeObject(forKey: L10n.languageStorageKey)
            }
        }
        super.tearDown()
    }

    func testAppLanguagesContainsSystemDefaultAndAll23Locales() {
        XCTAssertEqual(AppLanguages.storageKey, "decibellab.selectedLanguageCode")
        XCTAssertEqual(AppLanguages.systemCode, "system")
        XCTAssertEqual(AppLanguages.all.count, 24)
        XCTAssertEqual(AppLanguages.all.first?.code, AppLanguages.systemCode)
        XCTAssertTrue(AppLanguages.all.first?.isSystemDefault == true)

        let expected23: Set<String> = [
            "en", "en-GB", "vi", "ja", "ko", "de", "fr", "es", "it",
            "pt-BR", "pt-PT", "nl", "pl", "sv", "da", "nb", "fi", "cs",
            "tr", "zh-Hans", "zh-Hant", "th", "id"
        ]
        XCTAssertEqual(Set(AppLanguages.supportedCodes), expected23)
        XCTAssertEqual(AppLanguages.option(for: "vi").nativeName, "Tiếng Việt")
        XCTAssertEqual(AppLanguages.option(for: "ja").nativeName, "日本語")
        XCTAssertEqual(AppLanguages.option(for: "zh-Hans").nativeName, "简体中文")
        XCTAssertEqual(AppLanguages.option(for: "unknown-code").code, AppLanguages.systemCode)
    }

    func testL10nResolvesAll23LocalesAndNorwegianFallback() {
        XCTAssertEqual(L10n.tr("Live Meter", locale: Locale(identifier: "en")), "Live Meter")

        for code in AppLanguages.supportedCodes {
            let loc = Locale(identifier: code)
            let liveMeter = L10n.tr("Live Meter", locale: loc)
            let roomMonitor = L10n.tr("Room Monitor", locale: loc)
            let formatted = L10n.tr(
                "0 Ads · Free Live Meter · %lld/%lld saved sessions",
                locale: loc,
                arguments: [2, 5]
            )

            XCTAssertFalse(liveMeter.isEmpty, "Empty 'Live Meter' for locale \(code)")
            XCTAssertFalse(roomMonitor.isEmpty, "Empty 'Room Monitor' for locale \(code)")
            XCTAssertTrue(formatted.contains("2"), "Missing count in formatted string for \(code): \(formatted)")
            XCTAssertTrue(formatted.contains("5"), "Missing limit in formatted string for \(code): \(formatted)")
            XCTAssertFalse(formatted.contains("%lld"), "Unresolved %lld placeholder for \(code): \(formatted)")

            if code != "en" && code != "en-GB" {
                XCTAssertNotEqual(
                    liveMeter,
                    "Live Meter",
                    "Expected translated 'Live Meter' for locale \(code), got English fallback"
                )
            }
        }

        // Verify Norwegian macro-code "no" falls back cleanly to "nb" bundle
        let noTranslation = L10n.tr("Live Meter", locale: Locale(identifier: "no"))
        let nbTranslation = L10n.tr("Live Meter", locale: Locale(identifier: "nb"))
        XCTAssertEqual(noTranslation, nbTranslation)
    }

    @MainActor
    func testAppPreferencesLanguageSwitchingUpdatesLocaleAndStorePackages() {
        let suiteName = "decibellab.tests.l10n.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let prefs = AppPreferences(defaults: isolatedDefaults)
        XCTAssertEqual(prefs.selectedLanguageCode, AppLanguages.systemCode)
        XCTAssertEqual(prefs.currentLanguageOption.code, AppLanguages.systemCode)

        prefs.selectedLanguageCode = "vi"
        XCTAssertEqual(prefs.selectedLanguageCode, "vi")
        XCTAssertEqual(prefs.currentLanguageOption.nativeName, "Tiếng Việt")
        XCTAssertEqual(prefs.effectiveLocale.identifier, "vi")
        XCTAssertEqual(UserDefaults.standard.stringArray(forKey: "AppleLanguages"), ["vi"])
        XCTAssertEqual(L10n.selectedLanguageCode, "vi")

        let viWeighting = FrequencyWeighting.aWeighted.localizedTitle(locale: prefs.effectiveLocale)
        XCTAssertNotEqual(viWeighting, "A-Weighted (Human Ear)")

        let store = DMStoreManager(defaults: isolatedDefaults)
        XCTAssertFalse(store.hasLoadedProducts)
        store.refreshLocalizedCopy(locale: prefs.effectiveLocale)
        XCTAssertEqual(store.packages.count, 2)
        XCTAssertEqual(store.lifetimePriceDisplay, "$8.99")
        XCTAssertEqual(store.annualPriceDisplay, "$4.99")
        XCTAssertEqual(store.packages.first?.localizedPriceString, "$8.99")
        XCTAssertEqual(store.packages.last?.localizedPriceString, "$4.99")

        // Switch back to System Default clears app-domain AppleLanguages override
        prefs.selectedLanguageCode = AppLanguages.systemCode
        let appDomain = Bundle.main.bundleIdentifier.flatMap { UserDefaults.standard.persistentDomain(forName: $0) }
        XCTAssertNil(appDomain?["AppleLanguages"])
        XCTAssertEqual(L10n.selectedLanguageCode, AppLanguages.systemCode)
    }

    func testStringCatalogsHaveFull23LocaleCoverageAndSpecifierParity() throws {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let catalogURLs = [
            repoRoot.appendingPathComponent("App/Resources/Localizable.xcstrings"),
            repoRoot.appendingPathComponent("App/Resources/InfoPlist.xcstrings")
        ]

        let specifierRegex = try NSRegularExpression(
            pattern: #"%(?:\d+\$)?(?:ll|l)?[@dDfFuUxXoOsScCpP]|%[+\-]?\.\d+f|%%"#
        )
        let expectedCodes = Set(AppLanguages.supportedCodes)
        XCTAssertEqual(expectedCodes.count, 23)

        for catalogURL in catalogURLs {
            guard FileManager.default.fileExists(atPath: catalogURL.path) else {
                XCTFail("Missing string catalog at \(catalogURL.path)")
                continue
            }

            let data = try Data(contentsOf: catalogURL)
            let root = try XCTUnwrap(
                JSONSerialization.jsonObject(with: data) as? [String: Any],
                "Invalid JSON in \(catalogURL.lastPathComponent)"
            )
            let strings = try XCTUnwrap(
                root["strings"] as? [String: Any],
                "Missing strings dictionary in \(catalogURL.lastPathComponent)"
            )
            XCTAssertFalse(strings.isEmpty, "Empty strings in \(catalogURL.lastPathComponent)")

            for (key, rawEntry) in strings {
                let entry = try XCTUnwrap(rawEntry as? [String: Any])
                let localizations = try XCTUnwrap(entry["localizations"] as? [String: Any])
                XCTAssertEqual(
                    Set(localizations.keys),
                    expectedCodes,
                    "\(catalogURL.lastPathComponent) key '\(key)' is missing locales"
                )

                let keySpecs = extractSpecifiers(from: key, regex: specifierRegex)
                for locale in expectedCodes {
                    let locEntry = try XCTUnwrap(localizations[locale] as? [String: Any])
                    let unit = try XCTUnwrap(locEntry["stringUnit"] as? [String: Any])
                    XCTAssertEqual(unit["state"] as? String, "translated")
                    let value = try XCTUnwrap(unit["value"] as? String)
                    XCTAssertFalse(value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    let valSpecs = extractSpecifiers(from: value, regex: specifierRegex)
                    XCTAssertEqual(
                        valSpecs,
                        keySpecs,
                        "\(catalogURL.lastPathComponent) specifier mismatch for key '\(key)' in locale '\(locale)'"
                    )
                }
            }
        }
    }

    private func extractSpecifiers(from text: String, regex: NSRegularExpression) -> [String] {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            Range(match.range, in: text).map { String(text[$0]) }
        }
    }
}
