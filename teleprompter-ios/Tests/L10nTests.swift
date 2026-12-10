import XCTest
@testable import Teleprompter

final class L10nTests: XCTestCase {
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

    func testAppLanguagesContainsSystemDefaultAndAll23Locales() {
        XCTAssertEqual(AppLanguages.systemCode, "system")
        XCTAssertEqual(AppLanguages.storageKey, "cuelens.selectedLanguageCode")
        XCTAssertEqual(L10n.languageStorageKey, AppLanguages.storageKey)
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
        XCTAssertTrue(AppLanguages.isValidCode("nb"))
        XCTAssertFalse(AppLanguages.isValidCode("invalid-code"))
        XCTAssertEqual(AppLanguages.option(for: "vi").nativeName, "Tiếng Việt")
        XCTAssertEqual(AppLanguages.option(for: "ja").nativeName, "日本語")
        XCTAssertEqual(AppLanguages.option(for: "zh-Hans").nativeName, "简体中文")
        XCTAssertEqual(AppLanguages.option(for: "unknown-code").code, AppLanguages.systemCode)
    }

    func testL10nResolvesAll23LocalesAndSpecifiersFromCatalog() {
        XCTAssertEqual(L10n.tr("Settings", locale: Locale(identifier: "en")), "Settings")

        for code in AppLanguages.supportedCodes {
            let loc = Locale(identifier: code)
            let settingsLabel = L10n.tr("Settings", locale: loc)
            let startRecording = L10n.tr("Start Recording", locale: loc)
            let savedTake = L10n.tr("Saved take (%@) locally.", locale: loc, arguments: ["Take 1"])
            let imported = L10n.tr(
                "Imported %lld script(s) (%lld duplicate IDs skipped).",
                locale: loc,
                arguments: [3, 1]
            )

            XCTAssertFalse(settingsLabel.isEmpty, "Empty Settings for locale \(code)")
            XCTAssertFalse(startRecording.isEmpty, "Empty Start Recording for locale \(code)")
            XCTAssertTrue(savedTake.contains("Take 1"), "Missing argument in Saved take for \(code): \(savedTake)")
            XCTAssertFalse(savedTake.contains("%@"), "Unresolved %@ in Saved take for \(code): \(savedTake)")
            XCTAssertTrue(imported.contains("3"), "Missing script count in Imported for \(code): \(imported)")
            XCTAssertTrue(imported.contains("1"), "Missing skipped count in Imported for \(code): \(imported)")
            XCTAssertFalse(imported.contains("%lld"), "Unresolved %lld in Imported for \(code): \(imported)")

            if code != "en" && code != "en-GB" {
                XCTAssertNotEqual(
                    startRecording,
                    "Start Recording",
                    "Expected translated 'Start Recording' for locale \(code), got English fallback"
                )
            }
        }

        // Norwegian macro-code "no" should fall back cleanly to bundled "nb"
        let norwegianMacro = L10n.tr("Start Recording", locale: Locale(identifier: "no"))
        let bokmal = L10n.tr("Start Recording", locale: Locale(identifier: "nb"))
        XCTAssertEqual(norwegianMacro, bokmal)
    }

    func testStringCatalogsHave100PercentCoverageAndSpecifierParity() throws {
        let testsDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let projectRoot = testsDir.deletingLastPathComponent()
        let catalogURLs = [
            projectRoot.appendingPathComponent("App/Resources/Localizable.xcstrings"),
            projectRoot.appendingPathComponent("App/Resources/InfoPlist.xcstrings")
        ]

        try XCTSkipUnless(
            catalogURLs.allSatisfy { FileManager.default.fileExists(atPath: $0.path) },
            "Source .xcstrings files are unavailable inside this test bundle."
        )

        let specifierRegex = try NSRegularExpression(
            pattern: #"%(\d+\$)?(lld|ld|d|@|\.\d+f|f)"#,
            options: []
        )

        func extractSpecifiers(_ text: String) -> [String] {
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            return specifierRegex.matches(in: text, options: [], range: range).compactMap { match in
                guard let swiftRange = Range(match.range, in: text) else { return nil }
                return String(text[swiftRange])
            }
        }

        let expectedCodes = Set(AppLanguages.supportedCodes)

        for url in catalogURLs {
            let data = try Data(contentsOf: url)
            let root = try XCTUnwrap(
                JSONSerialization.jsonObject(with: data) as? [String: Any],
                "Invalid JSON object in \(url.lastPathComponent)"
            )
            let strings = try XCTUnwrap(
                root["strings"] as? [String: [String: Any]],
                "Missing strings dictionary in \(url.lastPathComponent)"
            )
            XCTAssertFalse(strings.isEmpty, "Empty strings catalog in \(url.lastPathComponent)")

            for (key, entry) in strings {
                let localizations = try XCTUnwrap(
                    entry["localizations"] as? [String: [String: Any]],
                    "Missing localizations for '\(key)' in \(url.lastPathComponent)"
                )
                XCTAssertEqual(
                    Set(localizations.keys),
                    expectedCodes,
                    "Locale coverage mismatch for '\(key)' in \(url.lastPathComponent)"
                )

                let englishSpecifiers = extractSpecifiers(key)
                let isInfoPlist = url.lastPathComponent == "InfoPlist.xcstrings"

                for code in expectedCodes {
                    let unit = try XCTUnwrap(
                        localizations[code]?["stringUnit"] as? [String: String],
                        "Missing stringUnit for '\(key)' [\(code)] in \(url.lastPathComponent)"
                    )
                    XCTAssertEqual(
                        unit["state"],
                        "translated",
                        "Untranslated state for '\(key)' [\(code)] in \(url.lastPathComponent)"
                    )
                    let value = try XCTUnwrap(unit["value"])
                    XCTAssertFalse(
                        value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                        "Empty localized string for '\(key)' [\(code)] in \(url.lastPathComponent)"
                    )

                    if !isInfoPlist {
                        XCTAssertEqual(
                            extractSpecifiers(value),
                            englishSpecifiers,
                            "Format specifier mismatch for '\(key)' [\(code)] in \(url.lastPathComponent)"
                        )
                    }
                }
            }
        }
    }

    @MainActor
    func testAppPreferencesStoreManagerAndSpeechLocaleCandidatesAcross23Locales() {
        let suiteName = "cuelens.tests.l10n.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let prefs = AppPreferences(defaults: isolatedDefaults)
        prefs.resetAll()
        XCTAssertEqual(prefs.selectedLanguageCode, AppLanguages.systemCode)

        prefs.selectedLanguageCode = "vi"
        XCTAssertEqual(prefs.selectedLanguageCode, "vi")
        XCTAssertEqual(prefs.currentLanguageOption.nativeName, "Tiếng Việt")
        XCTAssertEqual(prefs.effectiveLocale.identifier, "vi")
        XCTAssertEqual(UserDefaults.standard.stringArray(forKey: "AppleLanguages"), ["vi"])
        XCTAssertEqual(L10n.selectedLanguageCode, "vi")

        let viCategory = ScriptCategory.youtubeVideo.localizedTitle(locale: prefs.effectiveLocale)
        XCTAssertNotEqual(viCategory, "YouTube & Long Form")

        let storeManager = CLStoreManager(defaults: isolatedDefaults)
        storeManager.refreshLocalizedCopy(locale: prefs.effectiveLocale)
        XCTAssertEqual(storeManager.packages.count, 2)
        XCTAssertEqual(storeManager.packages.first?.localizedPriceString, "$14.99")
        XCTAssertEqual(storeManager.packages.last?.localizedPriceString, "$6.99")
        XCTAssertNotEqual(storeManager.packages.first?.localizedTitle, "Lifetime Pro")

        for code in AppLanguages.supportedCodes {
            let candidates = VoiceTrackingEngine.speechLocaleCandidates(for: Locale(identifier: code))
            XCTAssertFalse(candidates.isEmpty, "Missing speech locale candidates for \(code)")
        }
        XCTAssertEqual(VoiceTrackingEngine.speechLocaleCandidates(for: Locale(identifier: "no")).first, "no")
        XCTAssertTrue(VoiceTrackingEngine.speechLocaleCandidates(for: Locale(identifier: "no")).contains("nb-NO"))
        XCTAssertTrue(VoiceTrackingEngine.speechLocaleCandidates(for: Locale(identifier: "zh-Hans")).contains("zh-CN"))
        XCTAssertTrue(VoiceTrackingEngine.speechLocaleCandidates(for: Locale(identifier: "zh-Hant")).contains("zh-TW"))

        prefs.selectedLanguageCode = AppLanguages.systemCode
        let appDomain = Bundle.main.bundleIdentifier.flatMap { UserDefaults.standard.persistentDomain(forName: $0) }
        XCTAssertNil(appDomain?["AppleLanguages"])
        XCTAssertNotEqual(UserDefaults.standard.stringArray(forKey: "AppleLanguages"), ["vi"])
        XCTAssertEqual(L10n.selectedLanguageCode, AppLanguages.systemCode)
    }
}
