import XCTest
@testable import VideoCompressor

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
        XCTAssertEqual(AppLanguages.storageKey, "clipslim.selectedLanguageCode")
        XCTAssertEqual(AppLanguages.systemCode, "system")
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
        XCTAssertEqual(L10n.tr("Compress Video", locale: Locale(identifier: "en")), "Compress Video")

        for code in AppLanguages.supportedCodes {
            let loc = Locale(identifier: code)
            let compress = L10n.tr("Compress Video", locale: loc)
            let restore = L10n.tr("Restore Purchases", locale: loc)
            let clips = L10n.tr("%d clips", locale: loc, arguments: [4])
            let unlock = L10n.tr("Unlock Lifetime Pro — %@", locale: loc, arguments: ["$8.99"])

            XCTAssertFalse(compress.isEmpty, "Empty 'Compress Video' for locale \(code)")
            XCTAssertFalse(restore.isEmpty, "Empty 'Restore Purchases' for locale \(code)")
            XCTAssertTrue(clips.contains("4"), "Missing count in '%d clips' for \(code): \(clips)")
            XCTAssertFalse(clips.contains("%d"), "Unresolved %d placeholder for \(code): \(clips)")
            XCTAssertTrue(unlock.contains("$8.99"), "Missing price in unlock CTA for \(code): \(unlock)")
            XCTAssertFalse(unlock.contains("%@"), "Unresolved %@ placeholder for \(code): \(unlock)")

            if code != "en" && code != "en-GB" {
                XCTAssertNotEqual(
                    restore,
                    "Restore Purchases",
                    "Expected translated 'Restore Purchases' for locale \(code), got English fallback"
                )
            }
        }

        // Verify Norwegian macro-code "no" maps cleanly to bundled "nb"
        let noCompress = L10n.tr("Compress Video", locale: Locale(identifier: "no"))
        let nbCompress = L10n.tr("Compress Video", locale: Locale(identifier: "nb"))
        XCTAssertEqual(noCompress, nbCompress)
        XCTAssertEqual(
            L10n.localizationBundle(for: Locale(identifier: "no")).bundleURL,
            L10n.localizationBundle(for: Locale(identifier: "nb")).bundleURL
        )
    }

    @MainActor
    func testAppPreferencesLanguageSwitchingUpdatesLocaleAndStorePackages() {
        let suiteName = "clipslim.tests.l10n.\(UUID().uuidString)"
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

        let viPreset = CompressionPreset.balancedHEVC.localizedTitle(locale: prefs.effectiveLocale)
        XCTAssertNotEqual(viPreset, "Balanced HEVC")

        let store = VCStoreManager(defaults: isolatedDefaults)
        store.refreshLocalizedCopy(locale: prefs.effectiveLocale)
        XCTAssertEqual(store.packages.count, 2)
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
        let localizableURL = repoRoot.appendingPathComponent("App/Resources/Localizable.xcstrings")
        let infoPlistURL = repoRoot.appendingPathComponent("App/Resources/InfoPlist.xcstrings")

        guard FileManager.default.fileExists(atPath: localizableURL.path),
              FileManager.default.fileExists(atPath: infoPlistURL.path) else {
            for code in AppLanguages.supportedCodes {
                XCTAssertFalse(L10n.tr("App Language", locale: Locale(identifier: code)).isEmpty)
            }
            return
        }

        let specifierRegex = try NSRegularExpression(
            pattern: #"%(?:\d+\$)?[+\-#0]*(?:\d+|\*)?(?:\.(?:\d+|\*))?(?:hh|h|ll|l|z|t|j|q)?[@dDuUxXoOfeEgGcCsSpaAF%]"#
        )
        let expectedCodes = Set(AppLanguages.supportedCodes)
        XCTAssertEqual(expectedCodes.count, 23)

        for catalogURL in [localizableURL, infoPlistURL] {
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
                    "\(catalogURL.lastPathComponent) key '\(key)' locale coverage mismatch"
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
