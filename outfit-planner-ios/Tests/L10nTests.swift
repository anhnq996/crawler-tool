import XCTest
@testable import OutfitPlanner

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
        XCTAssertEqual(AppLanguages.storageKey, "closetcraft.selectedLanguageCode")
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

    func testL10nResolvesAll23LocalesAndNorwegianMacroFallback() {
        let englishCloset = L10n.tr("My Closet", locale: Locale(identifier: "en"))
        XCTAssertEqual(englishCloset, "My Closet")

        // Verify Norwegian macro-code "no" resolves identically to bundled "nb"
        let nbSettings = L10n.tr("Settings", locale: Locale(identifier: "nb"))
        let noSettings = L10n.tr("Settings", locale: Locale(identifier: "no"))
        XCTAssertEqual(noSettings, nbSettings)
        XCTAssertNotEqual(nbSettings, "Settings")

        for code in AppLanguages.supportedCodes {
            let loc = Locale(identifier: code)
            let myCloset = L10n.tr("My Closet", locale: loc)
            let settingsTitle = L10n.tr("Settings", locale: loc)
            let packedFormatted = L10n.tr("%lld of %lld packed", locale: loc, arguments: [Int64(3), Int64(7)])
            let restoredFormatted = L10n.tr("Restored %lld items and %lld outfits.", locale: loc, arguments: [Int64(4), Int64(2)])

            XCTAssertFalse(myCloset.isEmpty, "Empty My Closet for locale \(code)")
            XCTAssertFalse(settingsTitle.isEmpty, "Empty Settings for locale \(code)")
            XCTAssertTrue(packedFormatted.contains("3"), "Missing packed count in formatted string for \(code): \(packedFormatted)")
            XCTAssertTrue(packedFormatted.contains("7"), "Missing total count in formatted string for \(code): \(packedFormatted)")
            XCTAssertFalse(packedFormatted.contains("%lld"), "Unresolved %lld placeholder for \(code): \(packedFormatted)")
            XCTAssertTrue(restoredFormatted.contains("4") && restoredFormatted.contains("2"), "Missing restored counts for \(code): \(restoredFormatted)")
            XCTAssertFalse(restoredFormatted.contains("%lld"), "Unresolved %lld placeholder for \(code): \(restoredFormatted)")

            if code != "en" && code != "en-GB" {
                XCTAssertNotEqual(
                    myCloset,
                    "My Closet",
                    "Expected translated 'My Closet' for locale \(code), got English fallback"
                )
            }
        }
    }

    @MainActor
    func testAppPreferencesLanguageSwitchingUpdatesLocaleAndStorePackages() {
        let suiteName = "closetcraft.tests.l10n.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let prefs = AppPreferences(defaults: isolatedDefaults, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(prefs.selectedLanguageCode, AppLanguages.systemCode)

        prefs.selectedLanguageCode = "vi"
        XCTAssertEqual(prefs.selectedLanguageCode, "vi")
        XCTAssertEqual(prefs.currentLanguageOption.nativeName, "Tiếng Việt")
        XCTAssertEqual(prefs.effectiveLocale.identifier, "vi")
        XCTAssertEqual(UserDefaults.standard.stringArray(forKey: "AppleLanguages"), ["vi"])
        XCTAssertEqual(L10n.selectedLanguageCode, "vi")

        let viTops = ClothingCategory.tops.localizedTitle(locale: prefs.effectiveLocale)
        XCTAssertNotEqual(viTops, "Tops")

        let store = ClosetStoreManager(defaults: isolatedDefaults)
        store.refreshLocalizedCopy(locale: prefs.effectiveLocale)
        XCTAssertEqual(store.packages.count, 2)
        XCTAssertEqual(store.lifetimePriceDisplay, "$19.99")
        XCTAssertEqual(store.annualPriceDisplay, "$9.99")

        // Switch back to System Default clears app-domain AppleLanguages override
        prefs.selectedLanguageCode = AppLanguages.systemCode
        let appDomain = Bundle.main.bundleIdentifier.flatMap { UserDefaults.standard.persistentDomain(forName: $0) }
        XCTAssertNil(appDomain?["AppleLanguages"])
        XCTAssertNotEqual(UserDefaults.standard.stringArray(forKey: "AppleLanguages"), ["vi"])
        XCTAssertEqual(L10n.selectedLanguageCode, AppLanguages.systemCode)
    }
}
