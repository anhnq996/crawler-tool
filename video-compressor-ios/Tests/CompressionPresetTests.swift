import XCTest
@testable import VideoCompressor

final class CompressionPresetTests: XCTestCase {
    func testPresetCapabilitiesAndEffectiveTargets() {
        XCTAssertFalse(CompressionPreset.balancedHEVC.requiresPro)
        XCTAssertFalse(CompressionPreset.discord10MB.requiresPro)
        XCTAssertFalse(CompressionPreset.whatsapp16MB.requiresPro)
        XCTAssertFalse(CompressionPreset.email25MB.requiresPro)
        XCTAssertTrue(CompressionPreset.customTargetMB.requiresPro)

        XCTAssertNil(CompressionPreset.balancedHEVC.effectiveTargetMegabytes(customTargetMB: 20))
        XCTAssertEqual(CompressionPreset.discord10MB.nominalTargetMB, 10.0)
        XCTAssertEqual(CompressionPreset.whatsapp16MB.nominalTargetMB, 16.0)
        XCTAssertEqual(CompressionPreset.email25MB.nominalTargetMB, 25.0)

        let discordEffective = CompressionPreset.discord10MB.effectiveTargetMegabytes(customTargetMB: 50) ?? 0
        XCTAssertLessThan(discordEffective, 10.0)
        XCTAssertGreaterThan(discordEffective, 9.0)

        // Custom Target MB clamps within AppConstants bounds
        let lowCustom = CompressionPreset.customTargetMB.effectiveTargetMegabytes(customTargetMB: 0.2) ?? 0
        XCTAssertEqual(lowCustom, AppConstants.customTargetMinMB * CompressionPreset.customTargetMB.safetyFactor, accuracy: 0.001)
    }

    func testByteFormattingAndSavingsPercentage() {
        let enLocale = Locale(identifier: "en_US")
        XCTAssertEqual(ByteFormatting.formatBytes(1_250_000_000, locale: enLocale), "1.25 GB")
        XCTAssertEqual(ByteFormatting.formatBytes(24_600_000, locale: enLocale), "24.6 MB")
        XCTAssertEqual(ByteFormatting.formatBytes(840_000, locale: enLocale), "840 KB")

        XCTAssertEqual(ByteFormatting.formatDuration(3.0), "0:03")
        XCTAssertEqual(ByteFormatting.formatDuration(95.0), "1:35")
        XCTAssertEqual(ByteFormatting.formatDuration(3665.0), "1:01:05")

        XCTAssertEqual(ByteFormatting.savingsPercentage(sourceBytes: 100_000_000, outputBytes: 25_000_000), 75.0, accuracy: 0.01)
        XCTAssertEqual(ByteFormatting.savingsPercentage(sourceBytes: 0, outputBytes: 100), 0.0)
        XCTAssertEqual(ByteFormatting.savingsPercentage(sourceBytes: 1000, outputBytes: 1200), 0.0)
    }

    func testStoreConstantsAndWidgetSnapshotDefaults() {
        XCTAssertEqual(AppConstants.bundleIdentifier, "com.helpfulbench.videocompressor")
        XCTAssertEqual(AppConstants.widgetBundleIdentifier, "com.helpfulbench.videocompressor.widgets")
        XCTAssertEqual(AppConstants.appGroupID, "group.com.helpfulbench.videocompressor")
        XCTAssertEqual(AppConstants.urlScheme, "clipslim")
        XCTAssertEqual(AppConstants.allProductIDs, ["pro_lifetime_v1", "pro_annual_v1"])
        XCTAssertEqual(AppConstants.privacyPolicyURL.absoluteString, "https://helpfulbench.com/apps/clipslim/privacy")
        XCTAssertEqual(AppConstants.supportURL.absoluteString, "https://helpfulbench.com/apps/clipslim/support")
        XCTAssertEqual(
            AppConstants.appleStandardEULAURL.absoluteString,
            "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
        )
        XCTAssertEqual(AppConstants.supportEmail, "support@helpfulbench.com")

        let empty = WidgetSnapshot.empty(isPro: false)
        XCTAssertEqual(empty.totalJobsCount, 0)
        XCTAssertEqual(empty.totalSavedBytes, 0)
        XCTAssertNil(empty.lastJob)

        let placeholder = WidgetSnapshot.placeholder(locale: Locale(identifier: "en"))
        XCTAssertGreaterThan(placeholder.totalJobsCount, 0)
        XCTAssertGreaterThan(placeholder.totalSavedBytes, 0)
        XCTAssertNotNil(placeholder.lastJob)
    }

    @MainActor
    func testStoreManagerInitialStateAndFallbackPackages() {
        let suiteName = "clipslim.tests.store.\(UUID().uuidString)"
        let isolatedDefaults = UserDefaults(suiteName: suiteName)!
        defer { isolatedDefaults.removePersistentDomain(forName: suiteName) }

        let store = VCStoreManager(defaults: isolatedDefaults)
        XCTAssertFalse(store.hasLoadedProducts)
        XCTAssertFalse(store.isPro)
        XCTAssertEqual(store.packages.count, 2)
        XCTAssertEqual(store.lifetimePriceDisplay, "$8.99")
        XCTAssertEqual(store.annualPriceDisplay, "$4.99")
    }
}
