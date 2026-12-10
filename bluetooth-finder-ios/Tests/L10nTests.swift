import XCTest
@testable import BluetoothFinder

final class L10nTests: XCTestCase {
    func testSupportedLanguagesAndValidation() {
        XCTAssertTrue(AppLanguages.isValidCode(AppLanguages.systemCode))
        XCTAssertTrue(AppLanguages.isValidCode("en"))
        XCTAssertTrue(AppLanguages.isValidCode("vi"))
        XCTAssertFalse(AppLanguages.isValidCode("fr"))
        XCTAssertEqual(AppLanguages.supportedCodes, ["en", "vi"])
    }

    func testLocalizedFormatSpecifiersRenderWithoutCrash() {
        let enLocale = Locale(identifier: "en")
        let viLocale = Locale(identifier: "vi")

        let enDistance = DistanceUnit.meters.formatDistance(meters: 2.4, locale: enLocale)
        let viDistance = DistanceUnit.meters.formatDistance(meters: 2.4, locale: viLocale)
        XCTAssertTrue(enDistance.contains("2.4"))
        XCTAssertTrue(viDistance.contains("2.4"))

        let enFreeQuota = L10n.tr("%d/%d Free", locale: enLocale, arguments: [1, 2])
        let viFreeQuota = L10n.tr("%d/%d Free", locale: viLocale, arguments: [1, 2])
        XCTAssertTrue(enFreeQuota.contains("1/2"))
        XCTAssertTrue(viFreeQuota.contains("1/2"))
    }
}
