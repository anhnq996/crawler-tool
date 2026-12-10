import SwiftData
import XCTest
@testable import PhotoCleaner

@MainActor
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

    func testAppLanguagesContainsSystemDefaultAndExact23Locales() {
        XCTAssertEqual(AppLanguages.storageKey, "cleanroll.selectedLanguageCode")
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

    func testPreferencesPersistLanguageAndClampInvalidCode() {
        let suiteName = "cleanroll.tests.prefs.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let prefs = AppPreferences(defaults: testDefaults)
        XCTAssertEqual(prefs.selectedLanguageCode, AppLanguages.systemCode)

        prefs.selectedLanguageCode = "vi"
        XCTAssertEqual(prefs.effectiveLocale.identifier, "vi")

        prefs.selectedLanguageCode = "ja"
        XCTAssertEqual(prefs.effectiveLocale.identifier, "ja")

        prefs.selectedLanguageCode = "invalid-locale"
        XCTAssertEqual(prefs.selectedLanguageCode, AppLanguages.systemCode)
    }

    func testL10nResolvesAll23LocalesAndNorwegianFallback() {
        XCTAssertEqual(L10n.tr("Smart Clean", locale: Locale(identifier: "en")), "Smart Clean")

        for code in AppLanguages.supportedCodes {
            let loc = Locale(identifier: code)
            let appLang = L10n.tr("App Language", locale: loc)
            let restore = L10n.tr("Restore Purchases", locale: loc)
            let bin = L10n.tr("Safe Review Bin", locale: loc)
            let staged = L10n.tr("%lld item(s) · %@", locale: loc, arguments: [12, "48.0 MB"])
            let unlock = L10n.tr("Unlock Lifetime Pro — %@", locale: loc, arguments: ["$12.99"])

            XCTAssertFalse(appLang.isEmpty, "Empty App Language for \(code)")
            XCTAssertFalse(restore.isEmpty, "Empty Restore Purchases for \(code)")
            XCTAssertFalse(bin.isEmpty, "Empty Safe Review Bin for \(code)")
            XCTAssertTrue(staged.contains("12"), "Missing count in staged label for \(code): \(staged)")
            XCTAssertTrue(staged.contains("48.0 MB"), "Missing size in staged label for \(code): \(staged)")
            XCTAssertFalse(staged.contains("%lld"), "Unresolved %lld for \(code): \(staged)")
            XCTAssertFalse(staged.contains("%@"), "Unresolved %@ for \(code): \(staged)")
            XCTAssertTrue(unlock.contains("$12.99"), "Missing price in unlock CTA for \(code): \(unlock)")
            XCTAssertFalse(unlock.contains("%@"), "Unresolved %@ in unlock CTA for \(code): \(unlock)")

            if code != "en" && code != "en-GB" {
                XCTAssertNotEqual(restore, "Restore Purchases", "Expected localized Restore Purchases for \(code)")
            }
        }

        // Verify Norwegian macro-code "no" maps cleanly to bundled "nb"
        let noBin = L10n.tr("Safe Review Bin", locale: Locale(identifier: "no"))
        let nbBin = L10n.tr("Safe Review Bin", locale: Locale(identifier: "nb"))
        XCTAssertEqual(noBin, nbBin)
        XCTAssertEqual(
            L10n.localizationBundle(for: Locale(identifier: "no")).bundleURL,
            L10n.localizationBundle(for: Locale(identifier: "nb")).bundleURL
        )
    }

    func testStoreManagerInitialStateAndHelpfulBenchURLs() {
        let suiteName = "cleanroll.tests.store.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: suiteName)!
        defer { testDefaults.removePersistentDomain(forName: suiteName) }

        let store = CleanerStoreManager(defaults: testDefaults)
        XCTAssertFalse(store.hasLoadedProducts)
        XCTAssertEqual(store.packages.count, 2)
        XCTAssertTrue(store.canRescueFromBin())

        store.refreshLocalizedCopy(locale: Locale(identifier: "vi"))
        XCTAssertEqual(store.packages.first?.localizedTitle, L10n.tr("Lifetime Pro", locale: Locale(identifier: "vi")))

        XCTAssertEqual(AppConstants.privacyPolicyURL.absoluteString, "https://helpfulbench.com/apps/cleanroll/privacy")
        XCTAssertEqual(AppConstants.supportURL.absoluteString, "https://helpfulbench.com/apps/cleanroll/support")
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
            pattern: "%(?:\\d+\\$)?[+\\-#0]*(?:\\d+|\\*)?(?:\\.(?:\\d+|\\*))?(?:hh|h|ll|l|z|t|j|q)?[@dDuUxXoOfeEgGcCsSpaAF%]"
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
