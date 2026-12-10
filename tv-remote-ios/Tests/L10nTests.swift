import XCTest
@testable import TVRemote

final class L10nTests: XCTestCase {
    private static let expectedSupportedCodes: [String] = [
        "en", "en-GB", "vi", "ja", "ko", "de", "fr", "es", "it",
        "pt-BR", "pt-PT", "nl", "pl", "sv", "da", "nb", "fi", "cs",
        "tr", "zh-Hans", "zh-Hant", "th", "id"
    ]

    func testAppLanguagesCatalogMatchesSystemPlus23Locales() {
        XCTAssertEqual(AppLanguages.systemCode, "system")
        XCTAssertEqual(AppLanguages.storageKey, "beamremote.selectedLanguageCode")
        XCTAssertEqual(L10n.languageStorageKey, "beamremote.selectedLanguageCode")

        XCTAssertEqual(AppLanguages.all.count, 24)
        XCTAssertEqual(AppLanguages.all.first?.code, AppLanguages.systemCode)
        XCTAssertTrue(AppLanguages.all.first?.isSystemDefault == true)
        XCTAssertEqual(AppLanguages.supportedCodes, Self.expectedSupportedCodes)

        XCTAssertTrue(AppLanguages.isValidCode("system"))
        for code in Self.expectedSupportedCodes {
            XCTAssertTrue(AppLanguages.isValidCode(code), "Missing supported code \(code)")
            let option = AppLanguages.option(for: code)
            XCTAssertEqual(option.code, code)
            XCTAssertFalse(option.nativeName.isEmpty)
            XCTAssertFalse(option.englishName.isEmpty)
            XCTAssertFalse(option.flag.isEmpty)
        }

        XCTAssertFalse(AppLanguages.isValidCode("no"))
        XCTAssertFalse(AppLanguages.isValidCode("invalid-locale"))
        XCTAssertEqual(AppLanguages.option(for: "unknown").code, AppLanguages.systemCode)
    }

    @MainActor
    func testAppPreferencesLanguagePersistenceAndStoreManagerState() {
        let suiteName = "com.helpfulbench.tvremote.tests.\(UUID().uuidString)"
        guard let testDefaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Failed to allocate isolated UserDefaults suite")
            return
        }

        let previousStandardCode = UserDefaults.standard.object(forKey: AppLanguages.storageKey)
        let previousAppleLanguages = UserDefaults.standard.object(forKey: "AppleLanguages")
        let groupDefaults = UserDefaults(suiteName: AppConstants.appGroupID)
        let previousGroupCode = groupDefaults?.object(forKey: AppLanguages.storageKey)

        defer {
            testDefaults.removePersistentDomain(forName: suiteName)
            if let previousStandardCode {
                UserDefaults.standard.set(previousStandardCode, forKey: AppLanguages.storageKey)
            } else {
                UserDefaults.standard.removeObject(forKey: AppLanguages.storageKey)
            }
            if let previousAppleLanguages {
                UserDefaults.standard.set(previousAppleLanguages, forKey: "AppleLanguages")
            } else {
                UserDefaults.standard.removeObject(forKey: "AppleLanguages")
            }
            if let previousGroupCode {
                groupDefaults?.set(previousGroupCode, forKey: AppLanguages.storageKey)
            } else {
                groupDefaults?.removeObject(forKey: AppLanguages.storageKey)
            }
        }

        let preferences = AppPreferences(defaults: testDefaults)
        preferences.resetAll()
        XCTAssertEqual(preferences.selectedLanguageCode, AppLanguages.systemCode)

        preferences.selectedLanguageCode = "vi"
        XCTAssertEqual(preferences.selectedLanguageCode, "vi")
        XCTAssertEqual(preferences.currentLanguageOption.code, "vi")
        XCTAssertEqual(preferences.effectiveLocale.identifier, "vi")
        XCTAssertEqual(testDefaults.string(forKey: AppLanguages.storageKey), "vi")

        preferences.selectedLanguageCode = "xx-INVALID"
        XCTAssertEqual(preferences.selectedLanguageCode, AppLanguages.systemCode)

        let storeManager = TVStoreManager(defaults: testDefaults)
        XCTAssertFalse(storeManager.hasLoadedProducts)
        XCTAssertEqual(storeManager.packages.count, 2)
        XCTAssertEqual(storeManager.lifetimePriceDisplay, "$9.99")
        XCTAssertEqual(storeManager.annualPriceDisplay, "$4.99")
        storeManager.refreshLocalizedCopy(locale: Locale(identifier: "ja"))
        XCTAssertEqual(storeManager.packages.count, 2)
        XCTAssertEqual(storeManager.lifetimePriceDisplay, "$9.99")
        XCTAssertEqual(storeManager.annualPriceDisplay, "$4.99")
    }

    func testLocalizedEnumsHelpfulBenchURLsAndNorwegianFallback() {
        let english = Locale(identifier: "en")
        XCTAssertTrue(TVCommand.number(5).localizedTitle(locale: english).contains("5"))
        XCTAssertTrue(TVCommand.launchApp(.netflix).localizedTitle(locale: english).contains("Netflix"))
        XCTAssertFalse(TVConnectionState.awaitingTVApproval.localizedLabel(locale: english).isEmpty)
        XCTAssertFalse(TouchpadSensitivity.medium.localizedTitle(locale: english).isEmpty)

        // Ensure "no" macro-code lookup and bundle resolution do not fail or loop.
        _ = L10n.localizationBundle(for: Locale(identifier: "no"))
        _ = L10n.localizationBundle(for: Locale(identifier: "nb"))
        XCTAssertEqual(L10n.tr("Number %d", locale: english, arguments: [5]), "Number 5")

        XCTAssertEqual(AppConstants.privacyPolicyURL.absoluteString, "https://helpfulbench.com/apps/beamremote/privacy")
        XCTAssertEqual(AppConstants.supportURL.absoluteString, "https://helpfulbench.com/apps/beamremote/support")
        XCTAssertEqual(AppConstants.appleStandardEULAURL.absoluteString, "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")
        XCTAssertEqual(AppConstants.supportEmail, "support@helpfulbench.com")
    }

    func testXcstringsCatalogsCoverAll23LocalesWithFormatSpecifierParity() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let resourcesDir = packageRoot.appendingPathComponent("App/Resources")

        try assertCatalogCompleteness(
            at: resourcesDir.appendingPathComponent("Localizable.xcstrings"),
            minimumKeys: 247,
            expectedExactKeys: nil
        )
        try assertCatalogCompleteness(
            at: resourcesDir.appendingPathComponent("InfoPlist.xcstrings"),
            minimumKeys: 2,
            expectedExactKeys: ["CFBundleDisplayName", "NSLocalNetworkUsageDescription"]
        )
    }

    private func assertCatalogCompleteness(
        at url: URL,
        minimumKeys: Int,
        expectedExactKeys: Set<String>?
    ) throws {
        let data = try Data(contentsOf: url)
        let rootObject = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(rootObject["sourceLanguage"] as? String, "en", "Unexpected sourceLanguage in \(url.lastPathComponent)")
        XCTAssertEqual(rootObject["version"] as? String, "1.0", "Unexpected version in \(url.lastPathComponent)")

        let strings = try XCTUnwrap(rootObject["strings"] as? [String: [String: Any]])
        XCTAssertGreaterThanOrEqual(strings.count, minimumKeys, "\(url.lastPathComponent) has fewer keys than expected")
        if let expectedExactKeys {
            XCTAssertEqual(Set(strings.keys), expectedExactKeys)
        }

        let expectedLocaleSet = Set(Self.expectedSupportedCodes)
        for (key, entry) in strings {
            let localizations = try XCTUnwrap(
                entry["localizations"] as? [String: [String: Any]],
                "Missing localizations for '\(key)' in \(url.lastPathComponent)"
            )
            XCTAssertEqual(
                Set(localizations.keys),
                expectedLocaleSet,
                "Locale coverage mismatch for '\(key)' in \(url.lastPathComponent)"
            )

            let expectedSpecifiers = extractFormatSpecifiers(from: key)
            for localeCode in Self.expectedSupportedCodes {
                let unit = try XCTUnwrap(localizations[localeCode]?["stringUnit"] as? [String: Any])
                XCTAssertEqual(unit["state"] as? String, "translated", "Untranslated '\(key)' [\(localeCode)]")
                let value = try XCTUnwrap(unit["value"] as? String)
                XCTAssertFalse(
                    value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    "Empty translation for '\(key)' [\(localeCode)]"
                )

                if key != "CFBundleDisplayName" && key != "NSLocalNetworkUsageDescription" {
                    XCTAssertEqual(
                        extractFormatSpecifiers(from: value),
                        expectedSpecifiers,
                        "Format specifier mismatch for '\(key)' [\(localeCode)]: '\(value)'"
                    )
                }
            }
        }
    }

    private func extractFormatSpecifiers(from string: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "%(?:\\d+\\$)?[@dDuUxXoOfeEgGcCsSp]|%lld|%ld") else {
            return []
        }
        let nsRange = NSRange(string.startIndex..<string.endIndex, in: string)
        let matches = regex.matches(in: string, range: nsRange).compactMap { result -> String? in
            guard let range = Range(result.range, in: string) else { return nil }
            return String(string[range])
        }
        return matches.sorted()
    }
}
