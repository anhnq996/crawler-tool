import Foundation
import XCTest
@testable import BabyTracker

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
        XCTAssertEqual(AppLanguages.storageKey, "cribnote.selectedLanguageCode")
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
        XCTAssertEqual(AppLanguages.option(for: "zh-Hans").nativeName, "简体中文")
        XCTAssertEqual(AppLanguages.option(for: "unknown-code").code, AppLanguages.systemCode)
    }

    func testL10nResolvesAll23LocalesAndNorwegianFallback() {
        XCTAssertEqual(L10n.tr("Breastfeeding Timer", locale: Locale(identifier: "en")), "Breastfeeding Timer")

        for code in AppLanguages.supportedCodes {
            let loc = Locale(identifier: code)
            let timerTitle = L10n.tr("Breastfeeding Timer", locale: loc)
            let appLanguage = L10n.tr("App Language", locale: loc)
            let percentile = L10n.tr("WHO Percentile: P%lld", locale: loc, arguments: [50])
            let reminder = L10n.tr("Feeding Reminder · %@", locale: loc, arguments: ["Maya"])
            let syncNotice = L10n.tr(
                "Partner Sync merged: %lld new log(s), %lld updated, %lld unchanged.",
                locale: loc,
                arguments: [3, 1, 2]
            )

            XCTAssertFalse(timerTitle.isEmpty, "Empty Breastfeeding Timer for \(code)")
            XCTAssertFalse(appLanguage.isEmpty, "Empty App Language for \(code)")
            XCTAssertTrue(percentile.contains("50"), "Missing 50 in percentile for \(code): \(percentile)")
            XCTAssertFalse(percentile.contains("%lld"), "Unresolved %lld for \(code): \(percentile)")
            XCTAssertTrue(reminder.contains("Maya"), "Missing baby name for \(code): \(reminder)")
            XCTAssertFalse(reminder.contains("%@"), "Unresolved %@ for \(code): \(reminder)")
            XCTAssertTrue(syncNotice.contains("3") && syncNotice.contains("1") && syncNotice.contains("2"))

            if code != "en" && code != "en-GB" {
                XCTAssertNotEqual(timerTitle, "Breastfeeding Timer", "Expected native translation for \(code)")
                XCTAssertNotEqual(appLanguage, "App Language", "Expected native translation for \(code)")
            }
        }

        // Norwegian macro-code "no" maps cleanly to bundled "nb"
        let nbTranslation = L10n.tr("Breastfeeding Timer", locale: Locale(identifier: "nb"))
        let noTranslation = L10n.tr("Breastfeeding Timer", locale: Locale(identifier: "no"))
        XCTAssertEqual(noTranslation, nbTranslation)
    }

    @MainActor
    func testAppPreferencesLanguageSwitchingDefaultsToSystemAndUpdatesStoreCopy() {
        let suiteName = "cribnote.tests.l10n.\(UUID().uuidString)"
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

        let store = CNStoreManager(defaults: isolatedDefaults)
        store.refreshLocalizedCopy(locale: prefs.effectiveLocale)
        XCTAssertEqual(store.packages.count, 2)
        XCTAssertEqual(store.packages.first?.localizedPriceString, "$12.99")
        XCTAssertEqual(store.packages.last?.localizedPriceString, "$5.99")
        XCTAssertNotEqual(store.packages.first?.localizedTitle, "Lifetime Pro")

        prefs.selectedLanguageCode = AppLanguages.systemCode
        XCTAssertEqual(L10n.selectedLanguageCode, AppLanguages.systemCode)
    }

    func testStringCatalogsHaveFull23LocaleCoverageAndSpecifierParity() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let localizableURL = packageRoot.appendingPathComponent("App/Resources/Localizable.xcstrings")
        let infoPlistURL = packageRoot.appendingPathComponent("App/Resources/InfoPlist.xcstrings")

        guard FileManager.default.fileExists(atPath: localizableURL.path),
              FileManager.default.fileExists(atPath: infoPlistURL.path) else {
            return
        }

        let expectedLocales = Set(AppLanguages.supportedCodes)
        let specifierRegex = try NSRegularExpression(pattern: "%(?:\\d+\\$)?(?:ll|l)?(?:\\.\\d+)?[@df]")

        for catalogURL in [localizableURL, infoPlistURL] {
            let data = try Data(contentsOf: catalogURL)
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            let strings = try XCTUnwrap(root["strings"] as? [String: [String: Any]])
            XCTAssertFalse(strings.isEmpty, "Empty catalog at \(catalogURL.lastPathComponent)")

            for (key, entry) in strings {
                let locs = try XCTUnwrap(entry["localizations"] as? [String: [String: Any]], "Missing localizations for \(key)")
                XCTAssertEqual(Set(locs.keys), expectedLocales, "Locale coverage mismatch for key '\(key)' in \(catalogURL.lastPathComponent)")

                let enValue = ((locs["en"]?["stringUnit"] as? [String: Any])?["value"] as? String) ?? ""
                let enSpecs = extractSpecifiers(from: enValue, regex: specifierRegex)

                for code in expectedLocales {
                    let unit = locs[code]?["stringUnit"] as? [String: Any]
                    let state = unit?["state"] as? String
                    let value = unit?["value"] as? String
                    XCTAssertEqual(state, "translated", "Untranslated state for \(key) [\(code)]")
                    XCTAssertNotNil(value)
                    XCTAssertFalse((value ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "Empty value for \(key) [\(code)]")

                    if let value {
                        let codeSpecs = extractSpecifiers(from: value, regex: specifierRegex)
                        XCTAssertEqual(
                            canonicalSpecifiers(codeSpecs),
                            canonicalSpecifiers(enSpecs),
                            "Format specifier mismatch for '\(key)' in [\(code)]: \(value)"
                        )
                    }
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

    private func canonicalSpecifiers(_ specs: [String]) -> [String] {
        specs.map { spec in
            var normalized = spec.replacingOccurrences(of: "%", with: "")
            if let dollarIndex = normalized.firstIndex(of: "$") {
                normalized = String(normalized[normalized.index(after: dollarIndex)...])
            }
            return normalized
        }.sorted()
    }
}
