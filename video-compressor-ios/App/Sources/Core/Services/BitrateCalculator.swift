import Foundation

public struct AlignedDimensions: Hashable, Sendable {
    public let width: Int
    public let height: Int

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }

    public var label: String {
        "\(width)×\(height)"
    }
}

public struct BitrateEstimate: Hashable, Sendable {
    public let targetVideoBitrateBps: Int
    public let targetAudioBitrateBps: Int
    public let estimatedOutputBytes: Int64
    public let estimatedSavingsBytes: Int64
    public let estimatedSavingsPercent: Double
    public let clampedToFloor: Bool
    public let cappedToSource: Bool

    public init(
        targetVideoBitrateBps: Int,
        targetAudioBitrateBps: Int,
        estimatedOutputBytes: Int64,
        estimatedSavingsBytes: Int64,
        estimatedSavingsPercent: Double,
        clampedToFloor: Bool,
        cappedToSource: Bool
    ) {
        self.targetVideoBitrateBps = targetVideoBitrateBps
        self.targetAudioBitrateBps = targetAudioBitrateBps
        self.estimatedOutputBytes = estimatedOutputBytes
        self.estimatedSavingsBytes = estimatedSavingsBytes
        self.estimatedSavingsPercent = estimatedSavingsPercent
        self.clampedToFloor = clampedToFloor
        self.cappedToSource = cappedToSource
    }
}

public enum BitrateCalculator {
    /// Computes aspect-preserving output dimensions guaranteed to be positive multiples of 2
    /// (required by hardware H.264 / HEVC video encoders) without upscaling smaller videos.
    public static func alignedDimensions(
        sourceWidth: Int,
        sourceHeight: Int,
        scaleOption: ResolutionScaleOption
    ) -> AlignedDimensions {
        guard sourceWidth > 0, sourceHeight > 0 else {
            return AlignedDimensions(width: 1280, height: 720)
        }

        let longEdge = max(sourceWidth, sourceHeight)
        let scale: Double
        if let maxLongEdge = scaleOption.maxLongEdge, longEdge > maxLongEdge {
            scale = Double(maxLongEdge) / Double(longEdge)
        } else {
            scale = 1.0
        }

        let rawWidth = Double(sourceWidth) * scale
        let rawHeight = Double(sourceHeight) * scale

        let evenWidth = alignEven(rawWidth)
        let evenHeight = alignEven(rawHeight)
        return AlignedDimensions(width: evenWidth, height: evenHeight)
    }

    /// Pure calculation of target video bitrate (bps) given a desired file size in decimal MB,
    /// duration in seconds, and audio bitrate in bps.
    public static func targetVideoBitrateBps(
        targetMegabytes: Double,
        durationSeconds: Double,
        audioBitrateBps: Int,
        safetyFactor: Double = 0.93
    ) -> (bitrateBps: Int, clampedToFloor: Bool) {
        let safeDuration = max(0.5, durationSeconds)
        let safeFactor = max(0.5, min(1.0, safetyFactor))
        let targetBytes = max(100_000.0, targetMegabytes * 1_000_000.0 * safeFactor)
        let totalBitsPerSecond = (targetBytes * 8.0) / safeDuration
        let rawVideoBps = totalBitsPerSecond - Double(max(0, audioBitrateBps))

        if rawVideoBps <= Double(AppConstants.minVideoBitrateBps) {
            return (AppConstants.minVideoBitrateBps, true)
        }
        let clamped = min(AppConstants.maxVideoBitrateBps, Int(rawVideoBps.rounded()))
        return (clamped, false)
    }

    public static func estimate(
        sourceBytes: Int64,
        durationSeconds: Double,
        sourceVideoBitrateBps: Double?,
        settings: CompressionSettings,
        hasAudio: Bool
    ) -> BitrateEstimate {
        let safeDuration = max(0.5, durationSeconds)
        let audioBps: Int
        if hasAudio && !settings.stripAudio {
            audioBps = settings.useCleanAudioBitrate
                ? AppConstants.cleanAudioBitrateBps
                : AppConstants.defaultAudioBitrateBps
        } else {
            audioBps = 0
        }

        let inferredTotalSourceBps: Double = sourceBytes > 0
            ? (Double(sourceBytes) * 8.0) / safeDuration
            : 6_000_000.0
        let effectiveSourceVideoBps: Double
        if let known = sourceVideoBitrateBps, known > 10_000 {
            effectiveSourceVideoBps = known
        } else {
            effectiveSourceVideoBps = max(Double(AppConstants.minVideoBitrateBps), inferredTotalSourceBps - Double(audioBps))
        }

        // Guard against output becoming larger than the original file when presets cap above source size.
        let nonBloatVideoCap = max(
            AppConstants.minVideoBitrateBps,
            Int((effectiveSourceVideoBps * 0.85).rounded())
        )

        var videoBps: Int
        var clampedToFloor = false
        var cappedToSource = false

        if let targetMB = settings.preset.effectiveTargetMegabytes(customTargetMB: settings.customTargetMB) {
            let computed = targetVideoBitrateBps(
                targetMegabytes: targetMB,
                durationSeconds: safeDuration,
                audioBitrateBps: audioBps,
                safetyFactor: 1.0 // effectiveTargetMegabytes already applies safetyFactor
            )
            videoBps = computed.bitrateBps
            clampedToFloor = computed.clampedToFloor

            if sourceBytes > 0 && videoBps > nonBloatVideoCap {
                videoBps = nonBloatVideoCap
                cappedToSource = true
            }
        } else {
            let scaled = effectiveSourceVideoBps
                * settings.codec.balancedBitrateRatio
                * settings.resolutionScale.bitrateScaleFactor
                * settings.frameRateCap.bitrateScaleFactor
            let rounded = Int(scaled.rounded())
            if rounded <= AppConstants.minVideoBitrateBps {
                videoBps = AppConstants.minVideoBitrateBps
                clampedToFloor = true
            } else {
                videoBps = min(AppConstants.maxVideoBitrateBps, min(nonBloatVideoCap, rounded))
            }
        }

        let rawPayloadBytes = (Double(videoBps + audioBps) * safeDuration) / 8.0
        let muxedEstimateBytes = Int64((rawPayloadBytes * 1.02).rounded())
        let savingsBytes = sourceBytes > 0 ? max(0, sourceBytes - muxedEstimateBytes) : 0
        let savingsPercent = ByteFormatting.savingsPercentage(
            sourceBytes: sourceBytes,
            outputBytes: muxedEstimateBytes
        )

        return BitrateEstimate(
            targetVideoBitrateBps: videoBps,
            targetAudioBitrateBps: audioBps,
            estimatedOutputBytes: muxedEstimateBytes,
            estimatedSavingsBytes: savingsBytes,
            estimatedSavingsPercent: savingsPercent,
            clampedToFloor: clampedToFloor,
            cappedToSource: cappedToSource
        )
    }

    private static func alignEven(_ value: Double) -> Int {
        let roundedEven = Int((value / 2.0).rounded()) * 2
        return max(2, roundedEven)
    }
}
