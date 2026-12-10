import XCTest
@testable import SubscriptionTracker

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

    func testL10nResolvesAll23LocalesFromStringCatalog() {
        let englishMonthly = L10n.tr("Monthly", locale: Locale(identifier: "en"))
        XCTAssertEqual(englishMonthly, "Monthly")

        // Verify all 23 locales resolve cleanly and non-English locales translate properly
        for code in AppLanguages.supportedCodes {
            let loc = Locale(identifier: code)
            let monthly = L10n.tr("Monthly", locale: loc)
            let freeTrial = L10n.tr("Free Trial", locale: loc)
            let renewsFormatted = L10n.tr("Renews in %lld days: %@", locale: loc, arguments: [5, "Netflix"])

            XCTAssertFalse(monthly.isEmpty, "Empty Monthly for locale \(code)")
            XCTAssertFalse(freeTrial.isEmpty, "Empty Free Trial for locale \(code)")
            XCTAssertTrue(renewsFormatted.contains("Netflix"), "Missing item name in formatted string for \(code): \(renewsFormatted)")
            XCTAssertTrue(renewsFormatted.contains("5"), "Missing days count in formatted string for \(code): \(renewsFormatted)")
            XCTAssertFalse(renewsFormatted.contains("%lld"), "Unresolved %lld placeholder for \(code): \(renewsFormatted)")
            XCTAssertFalse(renewsFormatted.contains("%@"), "Unresolved %@ placeholder for \(code): \(renewsFormatted)")

            if code != "en" && code != "en-GB" {
                XCTAssertNotEqual(
                    monthly,
                    "Monthly",
                    "Expected translated 'Monthly' for locale \(code), got English fallback"
                )
            }
        }
    }

    @MainActor
    func testAppPreferencesLanguageSwitchingUpdatesLocaleAndCoreStrings() {
        let suiteName = "kanso.tests.l10n.\(UUID().uuidString)"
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

        let viMonthly = BillingCycle.monthly.localizedTitle
        XCTAssertNotEqual(viMonthly, "Monthly")

        let rc = RevenueCatManager(defaults: isolatedDefaults)
        rc.refreshLocalizedCopy()
        XCTAssertEqual(rc.packages.count, 2)
        XCTAssertEqual(rc.packages.first?.localizedPriceString, "$14.99")
        XCTAssertEqual(rc.packages.last?.localizedPriceString, "$10.00")

        // Switch back to System Default clears app-domain AppleLanguages override
        prefs.selectedLanguageCode = AppLanguages.systemCode
        let appDomain = Bundle.main.bundleIdentifier.flatMap { UserDefaults.standard.persistentDomain(forName: $0) }
        XCTAssertNil(appDomain?["AppleLanguages"])
        XCTAssertNotEqual(UserDefaults.standard.stringArray(forKey: "AppleLanguages"), ["vi"])
        XCTAssertEqual(L10n.selectedLanguageCode, AppLanguages.systemCode)
    }
}
