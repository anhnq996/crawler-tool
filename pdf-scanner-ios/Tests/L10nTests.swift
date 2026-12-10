import XCTest
@testable import PDFScanner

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
        XCTAssertEqual(AppLanguages.storageKey, "vaultscan.selectedLanguageCode")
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
        XCTAssertEqual(L10n.tr("Library", locale: Locale(identifier: "en")), "Library")

        for code in AppLanguages.supportedCodes {
            let loc = Locale(identifier: code)
            let library = L10n.tr("Library", locale: loc)
            let restore = L10n.tr("Restore Purchases", locale: loc)
            let pageCount = L10n.tr("%d page(s)", locale: loc, arguments: [4])
            let unlockCTA = L10n.tr("Unlock Lifetime Pro — %@", locale: loc, arguments: ["$14.99"])

            XCTAssertFalse(library.isEmpty, "Empty Library for \(code)")
            XCTAssertFalse(restore.isEmpty, "Empty Restore Purchases for \(code)")
            XCTAssertTrue(pageCount.contains("4"), "Missing page count in formatted string for \(code): \(pageCount)")
            XCTAssertFalse(pageCount.contains("%d"), "Unresolved %d placeholder for \(code): \(pageCount)")
            XCTAssertTrue(unlockCTA.contains("$14.99"), "Missing price in unlock CTA for \(code): \(unlockCTA)")
            XCTAssertFalse(unlockCTA.contains("%@"), "Unresolved %@ placeholder for \(code): \(unlockCTA)")

            if code != "en" && code != "en-GB" {
                XCTAssertNotEqual(
                    restore,
                    "Restore Purchases",
                    "Expected translated 'Restore Purchases' for locale \(code), got English fallback"
                )
            }
        }

        // Verify Norwegian macro-code "no" maps cleanly to bundled "nb"
        let noRestore = L10n.tr("Restore Purchases", locale: Locale(identifier: "no"))
        let nbRestore = L10n.tr("Restore Purchases", locale: Locale(identifier: "nb"))
        XCTAssertEqual(noRestore, nbRestore)
        XCTAssertEqual(
            L10n.localizationBundle(for: Locale(identifier: "no")).bundleURL,
            L10n.localizationBundle(for: Locale(identifier: "nb")).bundleURL
        )
    }

    @MainActor
    func testAppPreferencesLanguageSwitchingUpdatesLocaleAndStoreCopy() {
        let suiteName = "vaultscan.tests.l10n.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let prefs = AppPreferences(defaults: isolatedDefaults)
        XCTAssertEqual(prefs.selectedLanguageCode, AppLanguages.systemCode)

        prefs.selectedLanguageCode = "vi"
        XCTAssertEqual(prefs.selectedLanguageCode, "vi")
        XCTAssertEqual(prefs.currentLanguageOption.nativeName, "Tiếng Việt")
        XCTAssertEqual(prefs.effectiveLocale.identifier, "vi")
        XCTAssertEqual(UserDefaults.standard.stringArray(forKey: "AppleLanguages"), ["vi"])
        XCTAssertEqual(L10n.selectedLanguageCode, "vi")

        let viPresetTitle = ScanFilterPreset.magicColor.localizedTitle(locale: prefs.effectiveLocale)
        XCTAssertNotEqual(viPresetTitle, "Magic Color")

        let store = VaultStoreManager(defaults: isolatedDefaults)
        XCTAssertFalse(store.hasLoadedStoreProducts)
        store.refreshLocalizedCopy(locale: prefs.effectiveLocale)
        XCTAssertEqual(store.packages.count, 2)
        XCTAssertEqual(store.lifetimePriceDisplay, "$14.99")
        XCTAssertEqual(store.annualPriceDisplay, "$6.99")

        prefs.selectedLanguageCode = AppLanguages.systemCode
        XCTAssertEqual(L10n.selectedLanguageCode, AppLanguages.systemCode)
    }

    func testHelpfulBenchURLsAndIdentifiersMatchConventions() {
        XCTAssertEqual(AppConstants.bundleIdentifier, "com.helpfulbench.pdfscanner")
        XCTAssertEqual(AppConstants.widgetBundleIdentifier, "com.helpfulbench.pdfscanner.widgets")
        XCTAssertEqual(AppConstants.appGroupID, "group.com.helpfulbench.pdfscanner")
        XCTAssertEqual(AppConstants.privacyPolicyURL.absoluteString, "https://helpfulbench.com/apps/vaultscan/privacy")
        XCTAssertEqual(AppConstants.supportURL.absoluteString, "https://helpfulbench.com/apps/vaultscan/support")
        XCTAssertEqual(AppConstants.appleStandardEULAURL.absoluteString, "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")
        XCTAssertEqual(AppConstants.supportEmail, "support@helpfulbench.com")
    }

    func testStringCatalogsHaveFull23LocaleCoverageAndSpecifierParity() throws {
        let projectRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let localizableURL = projectRoot.appendingPathComponent("App/Resources/Localizable.xcstrings")
        let infoPlistURL = projectRoot.appendingPathComponent("App/Resources/InfoPlist.xcstrings")

        guard FileManager.default.fileExists(atPath: localizableURL.path),
              FileManager.default.fileExists(atPath: infoPlistURL.path) else {
            for code in AppLanguages.supportedCodes {
                XCTAssertFalse(L10n.tr("App Language", locale: Locale(identifier: code)).isEmpty)
            }
            return
        }

        let expectedLocales = Set(AppLanguages.supportedCodes)
        let specifierRegex = try NSRegularExpression(
            pattern: "%(?:\\d+\\$)?[+\\-#0]*(?:\\d+|\\*)?(?:\\.(?:\\d+|\\*))?(?:hh|h|ll|l|z|t|j|q)?[@dDuUxXoOfeEgGcCsSpaAF]|%%"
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

    private func extractSpecifiers(from string: String, using regex: NSRegularExpression) -> [String] {
        let range = NSRange(string.startIndex..<string.endIndex, in: string)
        return regex.matches(in: string, range: range).compactMap { match in
            Range(match.range, in: string).map { String(string[$0]) }
        }
    }
}
