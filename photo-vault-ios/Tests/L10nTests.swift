import Foundation
import XCTest
@testable import PhotoVault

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
        XCTAssertEqual(AppLanguages.storageKey, "aegisvault.selectedLanguageCode")
        XCTAssertEqual(AppLanguages.all.count, 24)
        XCTAssertEqual(AppLanguages.all.first?.code, AppLanguages.systemCode)
        XCTAssertTrue(AppLanguages.all.first?.isSystemDefault == true)

        let expected23: Set<String> = [
            "en", "en-GB", "vi", "ja", "ko", "de", "fr", "es", "it",
            "pt-BR", "pt-PT", "nl", "pl", "sv", "da", "nb", "fi", "cs",
            "tr", "zh-Hans", "zh-Hant", "th", "id"
        ]
        XCTAssertEqual(Set(AppLanguages.supportedCodes), expected23)
        XCTAssertEqual(AppLanguages.supportedCodes.count, 23)
        XCTAssertEqual(AppLanguages.option(for: "vi").nativeName, "Tiếng Việt")
        XCTAssertEqual(AppLanguages.option(for: "ja").nativeName, "日本語")
        XCTAssertEqual(AppLanguages.option(for: "zh-Hans").nativeName, "简体中文")
        XCTAssertEqual(AppLanguages.option(for: "unknown-code").code, AppLanguages.systemCode)
    }

    func testL10nResolvesAll23LocalesAndSpecifiers() {
        XCTAssertEqual(L10n.tr("Encrypted Vault", locale: Locale(identifier: "en")), "Encrypted Vault")

        for code in AppLanguages.supportedCodes {
            let loc = Locale(identifier: code)
            let vaultTitle = L10n.tr("Encrypted Vault", locale: loc)
            let settingsTitle = L10n.tr("Settings", locale: loc)
            let pinMessage = L10n.tr("PIN must be %lld numeric digits.", locale: loc, arguments: [6])
            let restoredMessage = L10n.tr(
                "Restored %lld album(s) and %lld encrypted item(s) cleanly.",
                locale: loc,
                arguments: [3, 14]
            )

            XCTAssertFalse(vaultTitle.isEmpty, "Empty vault title for locale \(code)")
            XCTAssertFalse(settingsTitle.isEmpty, "Empty settings title for locale \(code)")
            XCTAssertTrue(pinMessage.contains("6"), "Missing digit count for \(code): \(pinMessage)")
            XCTAssertFalse(pinMessage.contains("%lld"), "Unresolved %lld for \(code): \(pinMessage)")
            XCTAssertTrue(restoredMessage.contains("3"), "Missing album count for \(code): \(restoredMessage)")
            XCTAssertTrue(restoredMessage.contains("14"), "Missing item count for \(code): \(restoredMessage)")
            XCTAssertFalse(restoredMessage.contains("%lld"), "Unresolved %lld for \(code): \(restoredMessage)")

            if code != "en" && code != "en-GB" {
                XCTAssertNotEqual(
                    vaultTitle,
                    "Encrypted Vault",
                    "Expected localized 'Encrypted Vault' for \(code), got English fallback"
                )
            }
        }
    }

    func testNorwegianMacroCodeMapsToBokmalBundle() {
        let nbBundle = L10n.localizationBundle(for: Locale(identifier: "nb"))
        let noBundle = L10n.localizationBundle(for: Locale(identifier: "no"))
        XCTAssertEqual(noBundle.bundleURL, nbBundle.bundleURL)
    }

    @MainActor
    func testAppPreferencesLanguageSwitchingUpdatesLocaleAndStoreCopy() {
        let suiteName = "aegisvault.tests.l10n.\(UUID().uuidString)"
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

        let viPhoto = VaultMediaKind.photo.localizedTitle(locale: prefs.effectiveLocale)
        XCTAssertNotEqual(viPhoto, "Photo")

        let storeManager = PVStoreManager(defaults: isolatedDefaults)
        XCTAssertFalse(storeManager.hasLoadedStoreProducts)
        storeManager.refreshLocalizedCopy()
        XCTAssertFalse(storeManager.packages.isEmpty)

        prefs.selectedLanguageCode = "invalid-locale"
        XCTAssertEqual(prefs.selectedLanguageCode, AppLanguages.systemCode)
        XCTAssertNil(UserDefaults.standard.object(forKey: "AppleLanguages"))
    }

    func testStringCatalogsHave100Percent23LocaleCoverageAndSpecifierParity() throws {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let projectRoot = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let catalogPaths = [
            projectRoot.appendingPathComponent("App/Resources/Localizable.xcstrings"),
            projectRoot.appendingPathComponent("App/Resources/InfoPlist.xcstrings")
        ]

        // Only run direct file inspection when executing from the source tree
        guard FileManager.default.fileExists(atPath: catalogPaths[0].path) else {
            return
        }

        let expectedLocales = Set(AppLanguages.supportedCodes)
        XCTAssertEqual(expectedLocales.count, 23)

        let specifierRegex = try NSRegularExpression(
            pattern: "%(?:[0-9]+\\$)?(?:lld|ld|d|@|[0-9.]*f)"
        )

        for catalogURL in catalogPaths {
            let data = try Data(contentsOf: catalogURL)
            let json = try XCTUnwrap(
                JSONSerialization.jsonObject(with: data) as? [String: Any],
                "Invalid JSON object in \(catalogURL.lastPathComponent)"
            )
            let strings = try XCTUnwrap(
                json["strings"] as? [String: [String: Any]],
                "Missing strings dictionary in \(catalogURL.lastPathComponent)"
            )
            XCTAssertFalse(strings.isEmpty, "Empty strings in \(catalogURL.lastPathComponent)")

            for (key, entry) in strings {
                let localizations = try XCTUnwrap(
                    entry["localizations"] as? [String: [String: Any]],
                    "Missing localizations for \(key)"
                )

                let englishUnit = try XCTUnwrap(
                    localizations["en"]?["stringUnit"] as? [String: Any],
                    "Missing en stringUnit for \(key)"
                )
                let englishValue = try XCTUnwrap(englishUnit["value"] as? String)
                let expectedSpecs = extractSpecifiers(from: englishValue, regex: specifierRegex)

                for code in expectedLocales {
                    let unit = try XCTUnwrap(
                        localizations[code]?["stringUnit"] as? [String: Any],
                        "Missing \(code) localization for key '\(key)' in \(catalogURL.lastPathComponent)"
                    )
                    let state = unit["state"] as? String
                    XCTAssertEqual(state, "translated", "Expected translated state for '\(key)' [\(code)]")
                    let value = try XCTUnwrap(unit["value"] as? String)
                    XCTAssertFalse(
                        value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                        "Empty value for '\(key)' [\(code)] in \(catalogURL.lastPathComponent)"
                    )
                    let localeSpecs = extractSpecifiers(from: value, regex: specifierRegex)
                    XCTAssertEqual(
                        localeSpecs,
                        expectedSpecs,
                        "Format specifier mismatch for '\(key)' [\(code)]"
                    )
                }
            }
        }
    }

    private func extractSpecifiers(from text: String, regex: NSRegularExpression) -> [String] {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard let swiftRange = Range(match.range, in: text) else { return nil }
            return String(text[swiftRange])
        }
    }
}
