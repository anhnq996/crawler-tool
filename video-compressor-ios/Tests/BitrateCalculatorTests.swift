import XCTest
@testable import VideoCompressor

final class BitrateCalculatorTests: XCTestCase {
    func testAlignedDimensionsAlwaysEvenAndNeverUpscales() {
        // Odd source dimensions with .original must align to positive even numbers
        let oddOriginal = BitrateCalculator.alignedDimensions(
            sourceWidth: 1081,
            sourceHeight: 1921,
            scaleOption: .original
        )
        XCTAssertEqual(oddOriginal.width % 2, 0)
        XCTAssertEqual(oddOriginal.height % 2, 0)
        XCTAssertGreaterThan(oddOriginal.width, 0)
        XCTAssertGreaterThan(oddOriginal.height, 0)

        // Portrait 4K scaled to 720p max long edge (1280)
        let portrait720 = BitrateCalculator.alignedDimensions(
            sourceWidth: 2160,
            sourceHeight: 3840,
            scaleOption: .p720
        )
        XCTAssertEqual(portrait720.height, 1280)
        XCTAssertEqual(portrait720.width, 720)
        XCTAssertEqual(portrait720.width % 2, 0)
        XCTAssertEqual(portrait720.height % 2, 0)

        // Small 640x360 source must NOT upscale when requesting 1080p Max
        let noUpscale = BitrateCalculator.alignedDimensions(
            sourceWidth: 640,
            sourceHeight: 360,
            scaleOption: .p1080
        )
        XCTAssertEqual(noUpscale.width, 640)
        XCTAssertEqual(noUpscale.height, 360)

        // Odd aspect ratio scaled to 480p stays even-aligned
        let oddAspect = BitrateCalculator.alignedDimensions(
            sourceWidth: 1333,
            sourceHeight: 999,
            scaleOption: .p480
        )
        XCTAssertEqual(oddAspect.width % 2, 0)
        XCTAssertEqual(oddAspect.height % 2, 0)
        XCTAssertLessThanOrEqual(oddAspect.width, 854)
    }

    func testTargetVideoBitrateCalculationAndFloorClamp() {
        // 10 MB target over 20 seconds with 128 kbps audio
        let normal = BitrateCalculator.targetVideoBitrateBps(
            targetMegabytes: 10.0,
            durationSeconds: 20.0,
            audioBitrateBps: 128_000,
            safetyFactor: 0.93
        )
        XCTAssertFalse(normal.clampedToFloor)
        // (10_000_000 * 0.93 * 8 / 20) - 128_000 = 3_720_000 - 128_000 = 3_592_000
        XCTAssertEqual(normal.bitrateBps, 3_592_000)

        // Very long duration for small target MB must clamp safely to minimum bitrate floor
        let longClip = BitrateCalculator.targetVideoBitrateBps(
            targetMegabytes: 5.0,
            durationSeconds: 3600.0,
            audioBitrateBps: 128_000,
            safetyFactor: 0.93
        )
        XCTAssertTrue(longClip.clampedToFloor)
        XCTAssertEqual(longClip.bitrateBps, AppConstants.minVideoBitrateBps)
    }

    func testEstimateRespectsNonBloatingGuardAndDiscordCap() {
        // 80 MB 30s source compressed with Discord < 10 MB preset
        let discordSettings = CompressionSettings.forPreset(.discord10MB)
        let discordEstimate = BitrateCalculator.estimate(
            sourceBytes: 80_000_000,
            durationSeconds: 30.0,
            sourceVideoBitrateBps: 20_000_000,
            settings: discordSettings,
            hasAudio: true
        )
        XCTAssertLessThan(discordEstimate.estimatedOutputBytes, 10_000_000)
        XCTAssertGreaterThan(discordEstimate.estimatedSavingsPercent, 85.0)
        XCTAssertFalse(discordEstimate.cappedToSource)

        // Small 4 MB 10s source with Email < 25 MB preset must NOT bloat larger than source
        let emailSettings = CompressionSettings.forPreset(.email25MB)
        let smallSourceEstimate = BitrateCalculator.estimate(
            sourceBytes: 4_000_000,
            durationSeconds: 10.0,
            sourceVideoBitrateBps: 3_000_000,
            settings: emailSettings,
            hasAudio: true
        )
        XCTAssertTrue(smallSourceEstimate.cappedToSource)
        XCTAssertLessThan(smallSourceEstimate.estimatedOutputBytes, 4_000_000)
    }
}
