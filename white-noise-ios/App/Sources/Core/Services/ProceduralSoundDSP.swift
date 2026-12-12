import AVFoundation
import Foundation
import os

// MARK: - Zero-Allocation Fixed 6-Slot Container (Real-Time Audio Thread Safe)

public struct FixedSixLayers<Element: Sendable>: Sendable {
    public var s0: Element
    public var s1: Element
    public var s2: Element
    public var s3: Element
    public var s4: Element
    public var s5: Element
    public var count: Int

    public init(repeating value: Element, count: Int = 0) {
        self.s0 = value
        self.s1 = value
        self.s2 = value
        self.s3 = value
        self.s4 = value
        self.s5 = value
        self.count = min(AppConstants.proMaxActiveLayers, max(0, count))
    }

    public subscript(index: Int) -> Element {
        get {
            switch index {
            case 0: return s0
            case 1: return s1
            case 2: return s2
            case 3: return s3
            case 4: return s4
            default: return s5
            }
        }
        set {
            switch index {
            case 0: s0 = newValue
            case 1: s1 = newValue
            case 2: s2 = newValue
            case 3: s3 = newValue
            case 4: s4 = newValue
            default: s5 = newValue
            }
        }
    }
}

// MARK: - Fast Lock-Free PRNG (Xorshift64*)

public struct Xorshift64PRNG: Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    @inline(__always)
    public mutating func nextUInt64() -> UInt64 {
        var x = state
        x ^= x >> 12
        x ^= x << 25
        x ^= x >> 27
        state = x
        return x &* 0x2545_F491_4F6C_DD1D
    }

    /// Uniform sample in `[-1.0, 1.0]`.
    @inline(__always)
    public mutating func nextBipolarDouble() -> Double {
        let bits = nextUInt64() >> 11
        let unit = Double(bits) / Double(1 << 53)
        return unit * 2.0 - 1.0
    }

    /// Uniform sample in `[0.0, 1.0)`.
    @inline(__always)
    public mutating func nextUnitDouble() -> Double {
        let bits = nextUInt64() >> 11
        return Double(bits) / Double(1 << 53)
    }
}

// MARK: - RBJ Audio EQ Cookbook Biquad Filters (Direct Form II Transposed)

public struct BiquadFilterCoefficients: Equatable, Sendable {
    public let b0: Double
    public let b1: Double
    public let b2: Double
    public let a1: Double
    public let a2: Double

    public static let identity = BiquadFilterCoefficients(b0: 1.0, b1: 0.0, b2: 0.0, a1: 0.0, a2: 0.0)

    public init(b0: Double, b1: Double, b2: Double, a1: Double, a2: Double) {
        self.b0 = b0
        self.b1 = b1
        self.b2 = b2
        self.a1 = a1
        self.a2 = a2
    }

    private static func clampedFrequency(_ freq: Double, sampleRate: Double) -> Double {
        let sr = max(8_000.0, sampleRate)
        return min(sr * 0.45, max(20.0, freq))
    }

    public static func lowPass(sampleRate: Double, frequency: Double, q: Double = 0.707) -> BiquadFilterCoefficients {
        let sr = max(8_000.0, sampleRate)
        let fc = clampedFrequency(frequency, sampleRate: sr)
        let w0 = 2.0 * Double.pi * fc / sr
        let cosW0 = cos(w0)
        let sinW0 = sin(w0)
        let alpha = sinW0 / (2.0 * max(0.1, q))

        let a0 = 1.0 + alpha
        let b0 = ((1.0 - cosW0) * 0.5) / a0
        let b1 = (1.0 - cosW0) / a0
        let b2 = ((1.0 - cosW0) * 0.5) / a0
        let a1 = (-2.0 * cosW0) / a0
        let a2 = (1.0 - alpha) / a0
        return BiquadFilterCoefficients(b0: b0, b1: b1, b2: b2, a1: a1, a2: a2)
    }

    public static func highPass(sampleRate: Double, frequency: Double, q: Double = 0.707) -> BiquadFilterCoefficients {
        let sr = max(8_000.0, sampleRate)
        let fc = clampedFrequency(frequency, sampleRate: sr)
        let w0 = 2.0 * Double.pi * fc / sr
        let cosW0 = cos(w0)
        let sinW0 = sin(w0)
        let alpha = sinW0 / (2.0 * max(0.1, q))

        let a0 = 1.0 + alpha
        let b0 = ((1.0 + cosW0) * 0.5) / a0
        let b1 = -(1.0 + cosW0) / a0
        let b2 = ((1.0 + cosW0) * 0.5) / a0
        let a1 = (-2.0 * cosW0) / a0
        let a2 = (1.0 - alpha) / a0
        return BiquadFilterCoefficients(b0: b0, b1: b1, b2: b2, a1: a1, a2: a2)
    }

    public static func bandPass(sampleRate: Double, frequency: Double, q: Double = 1.0) -> BiquadFilterCoefficients {
        let sr = max(8_000.0, sampleRate)
        let fc = clampedFrequency(frequency, sampleRate: sr)
        let w0 = 2.0 * Double.pi * fc / sr
        let cosW0 = cos(w0)
        let sinW0 = sin(w0)
        let alpha = sinW0 / (2.0 * max(0.1, q))

        let a0 = 1.0 + alpha
        let b0 = alpha / a0
        let b1 = 0.0
        let b2 = -alpha / a0
        let a1 = (-2.0 * cosW0) / a0
        let a2 = (1.0 - alpha) / a0
        return BiquadFilterCoefficients(b0: b0, b1: b1, b2: b2, a1: a1, a2: a2)
    }

    public static func lowShelf(sampleRate: Double, frequency: Double, gainDB: Double, slope: Double = 0.707) -> BiquadFilterCoefficients {
        guard abs(gainDB) >= 0.05 else { return .identity }
        let sr = max(8_000.0, sampleRate)
        let fc = clampedFrequency(frequency, sampleRate: sr)
        let clampedGain = min(18.0, max(-18.0, gainDB))
        let a = pow(10.0, clampedGain / 40.0)
        let w0 = 2.0 * Double.pi * fc / sr
        let cosW0 = cos(w0)
        let sinW0 = sin(w0)
        let alpha = (sinW0 / 2.0) * sqrt(max(0.01, (a + 1.0 / a) * (1.0 / max(0.2, slope) - 1.0) + 2.0))
        let twoSqrtAAlpha = 2.0 * sqrt(a) * alpha

        let a0 = (a + 1.0) + (a - 1.0) * cosW0 + twoSqrtAAlpha
        let b0 = (a * ((a + 1.0) - (a - 1.0) * cosW0 + twoSqrtAAlpha)) / a0
        let b1 = (2.0 * a * ((a - 1.0) - (a + 1.0) * cosW0)) / a0
        let b2 = (a * ((a + 1.0) - (a - 1.0) * cosW0 - twoSqrtAAlpha)) / a0
        let a1 = (-2.0 * ((a - 1.0) + (a + 1.0) * cosW0)) / a0
        let a2 = ((a + 1.0) + (a - 1.0) * cosW0 - twoSqrtAAlpha) / a0
        return BiquadFilterCoefficients(b0: b0, b1: b1, b2: b2, a1: a1, a2: a2)
    }

    public static func highShelf(sampleRate: Double, frequency: Double, gainDB: Double, slope: Double = 0.707) -> BiquadFilterCoefficients {
        guard abs(gainDB) >= 0.05 else { return .identity }
        let sr = max(8_000.0, sampleRate)
        let fc = clampedFrequency(frequency, sampleRate: sr)
        let clampedGain = min(18.0, max(-18.0, gainDB))
        let a = pow(10.0, clampedGain / 40.0)
        let w0 = 2.0 * Double.pi * fc / sr
        let cosW0 = cos(w0)
        let sinW0 = sin(w0)
        let alpha = (sinW0 / 2.0) * sqrt(max(0.01, (a + 1.0 / a) * (1.0 / max(0.2, slope) - 1.0) + 2.0))
        let twoSqrtAAlpha = 2.0 * sqrt(a) * alpha

        let a0 = (a + 1.0) - (a - 1.0) * cosW0 + twoSqrtAAlpha
        let b0 = (a * ((a + 1.0) + (a - 1.0) * cosW0 + twoSqrtAAlpha)) / a0
        let b1 = (-2.0 * a * ((a - 1.0) + (a + 1.0) * cosW0)) / a0
        let b2 = (a * ((a + 1.0) + (a - 1.0) * cosW0 - twoSqrtAAlpha)) / a0
        let a1 = (2.0 * ((a - 1.0) - (a + 1.0) * cosW0)) / a0
        let a2 = ((a + 1.0) - (a - 1.0) * cosW0 - twoSqrtAAlpha) / a0
        return BiquadFilterCoefficients(b0: b0, b1: b1, b2: b2, a1: a1, a2: a2)
    }

    public static func peakingEQ(sampleRate: Double, frequency: Double, gainDB: Double, q: Double = 0.9) -> BiquadFilterCoefficients {
        guard abs(gainDB) >= 0.05 else { return .identity }
        let sr = max(8_000.0, sampleRate)
        let fc = clampedFrequency(frequency, sampleRate: sr)
        let clampedGain = min(18.0, max(-18.0, gainDB))
        let a = pow(10.0, clampedGain / 40.0)
        let w0 = 2.0 * Double.pi * fc / sr
        let cosW0 = cos(w0)
        let sinW0 = sin(w0)
        let alpha = sinW0 / (2.0 * max(0.1, q))

        let a0 = 1.0 + alpha / a
        let b0 = (1.0 + alpha * a) / a0
        let b1 = (-2.0 * cosW0) / a0
        let b2 = (1.0 - alpha * a) / a0
        let a1 = (-2.0 * cosW0) / a0
        let a2 = (1.0 - alpha / a) / a0
        return BiquadFilterCoefficients(b0: b0, b1: b1, b2: b2, a1: a1, a2: a2)
    }
}

public struct BiquadState: Sendable {
    public var z1: Double = 0.0
    public var z2: Double = 0.0

    public init() {}

    @inline(__always)
    public mutating func process(_ input: Double, coefficients c: BiquadFilterCoefficients) -> Double {
        let output = c.b0 * input + z1
        let nextZ1 = c.b1 * input - c.a1 * output + z2
        let nextZ2 = c.b2 * input - c.a2 * output
        z1 = abs(nextZ1) < 1e-18 ? 0.0 : nextZ1
        z2 = abs(nextZ2) < 1e-18 ? 0.0 : nextZ2
        return output
    }

    public mutating func reset() {
        z1 = 0.0
        z2 = 0.0
    }
}

// MARK: - 16-Row Voss-McCartney Pink Noise Generator (-3 dB/octave)

public struct VossMcCartneyPinkNoise: Sendable {
    private var r0: Double = 0; private var r1: Double = 0; private var r2: Double = 0; private var r3: Double = 0
    private var r4: Double = 0; private var r5: Double = 0; private var r6: Double = 0; private var r7: Double = 0
    private var r8: Double = 0; private var r9: Double = 0; private var r10: Double = 0; private var r11: Double = 0
    private var r12: Double = 0; private var r13: Double = 0; private var r14: Double = 0; private var r15: Double = 0
    private var runningSum: Double = 0.0
    private var counter: UInt32 = 0

    public init() {}

    public mutating func reset() {
        r0 = 0; r1 = 0; r2 = 0; r3 = 0
        r4 = 0; r5 = 0; r6 = 0; r7 = 0
        r8 = 0; r9 = 0; r10 = 0; r11 = 0
        r12 = 0; r13 = 0; r14 = 0; r15 = 0
        runningSum = 0.0
        counter = 0
    }

    @inline(__always)
    public mutating func nextSample(using prng: inout Xorshift64PRNG) -> Double {
        counter &+= 1
        let row = counter.trailingZeroBitCount & 15
        let newRand = prng.nextBipolarDouble()
        let oldRand: Double
        switch row {
        case 0: oldRand = r0; r0 = newRand
        case 1: oldRand = r1; r1 = newRand
        case 2: oldRand = r2; r2 = newRand
        case 3: oldRand = r3; r3 = newRand
        case 4: oldRand = r4; r4 = newRand
        case 5: oldRand = r5; r5 = newRand
        case 6: oldRand = r6; r6 = newRand
        case 7: oldRand = r7; r7 = newRand
        case 8: oldRand = r8; r8 = newRand
        case 9: oldRand = r9; r9 = newRand
        case 10: oldRand = r10; r10 = newRand
        case 11: oldRand = r11; r11 = newRand
        case 12: oldRand = r12; r12 = newRand
        case 13: oldRand = r13; r13 = newRand
        case 14: oldRand = r14; r14 = newRand
        default: oldRand = r15; r15 = newRand
        }
        runningSum += (newRand - oldRand)
        let whiteLeak = prng.nextBipolarDouble() * 0.5
        return (runningSum + whiteLeak) * 0.14
    }
}

// MARK: - Immutable Pre-Decoded Stereo Loop Buffer (Zero-Allocation Playback)

/// Immutable, pre-decoded stereo PCM loop buffer loaded from bundled `.m4a` field recordings.
/// Reads strictly via atomic index math on the CoreAudio render thread; callers retain instances
/// across swaps so deallocation never occurs on the real-time audio thread.
public final class StereoLoopBuffer: @unchecked Sendable {
    public let samples: ContiguousArray<Int16>
    public let frameCount: Int
    public let sampleRate: Double

    public init(interleavedPCM: ContiguousArray<Int16>, sampleRate: Double) {
        self.sampleRate = max(8_000.0, sampleRate)
        if interleavedPCM.count >= 2 {
            let validEvenCount = interleavedPCM.count - (interleavedPCM.count & 1)
            self.samples = ContiguousArray(interleavedPCM.prefix(validEvenCount))
            self.frameCount = validEvenCount / 2
        } else {
            self.samples = [0, 0]
            self.frameCount = 1
        }
    }

    public static func loadFromBundle(resourceName: String, bundle: Bundle = .main) -> StereoLoopBuffer? {
        let fileURL = bundle.url(forResource: resourceName, withExtension: "m4a", subdirectory: "Sounds")
            ?? bundle.url(forResource: resourceName, withExtension: "m4a")
        guard let url = fileURL else { return nil }

        guard let audioFile = try? AVAudioFile(forReading: url) else { return nil }
        let format = audioFile.processingFormat
        let sampleRate = format.sampleRate
        let channelCount = Int(format.channelCount)
        let totalFileFrames = Int(max(0, audioFile.length))
        guard sampleRate > 0, channelCount >= 1, totalFileFrames > 0 else { return nil }

        var leftChannel: [Float] = []
        var rightChannel: [Float] = []
        leftChannel.reserveCapacity(totalFileFrames)
        rightChannel.reserveCapacity(totalFileFrames)

        let chunkCapacity: AVAudioFrameCount = 65_536
        guard let readBuffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunkCapacity) else {
            return nil
        }

        while audioFile.framePosition < audioFile.length {
            let remainingFrames = audioFile.length - audioFile.framePosition
            let framesToRead = AVAudioFrameCount(min(Int64(chunkCapacity), remainingFrames))
            guard framesToRead > 0 else { break }
            readBuffer.frameLength = 0
            do {
                try audioFile.read(into: readBuffer, frameCount: framesToRead)
            } catch {
                if !leftChannel.isEmpty {
                    break
                }
                return nil
            }
            let framesRead = Int(readBuffer.frameLength)
            if framesRead == 0 {
                break
            }
            guard let floatData = readBuffer.floatChannelData else { break }
            let ch0 = floatData[0]
            let ch1 = channelCount >= 2 ? floatData[1] : ch0
            for i in 0..<framesRead {
                leftChannel.append(ch0[i])
                rightChannel.append(ch1[i])
            }
        }

        let rawFrames = leftChannel.count
        guard rawFrames > 64 else { return nil }

        // Trim ~44ms encoder priming/padding on files longer than 4s, then apply a 100ms wrap crossfade.
        let minTrimSamples = Int((4.0 * sampleRate).rounded())
        let trimEdge = rawFrames > minTrimSamples ? Int((0.044 * sampleRate).rounded()) : 0
        let startIndex = min(rawFrames / 8, trimEdge)
        let endIndex = max(startIndex + 64, rawFrames - min(rawFrames / 8, trimEdge))
        let trimmedCount = endIndex - startIndex

        let targetFade = Int((0.100 * sampleRate).rounded())
        let fadeFrames = min(trimmedCount / 4, max(0, targetFade))
        let effectiveFrames = max(32, trimmedCount - fadeFrames)

        var pcm = ContiguousArray<Int16>()
        pcm.reserveCapacity(effectiveFrames * 2)

        for i in 0..<effectiveFrames {
            var sL = leftChannel[startIndex + i]
            var sR = rightChannel[startIndex + i]

            if i < fadeFrames && fadeFrames > 0 {
                let progress = Double(i) / Double(fadeFrames)
                let fadeIn = Float(sin(progress * Double.pi * 0.5))
                let fadeOut = Float(cos(progress * Double.pi * 0.5))
                let tailIndex = startIndex + effectiveFrames + i
                sL = sL * fadeIn + leftChannel[tailIndex] * fadeOut
                sR = sR * fadeIn + rightChannel[tailIndex] * fadeOut
            }

            let clampedL = min(1.0, max(-1.0, sL.isFinite ? sL : 0.0))
            let clampedR = min(1.0, max(-1.0, sR.isFinite ? sR : 0.0))
            pcm.append(Int16((clampedL * 32_767.0).rounded()))
            pcm.append(Int16((clampedR * 32_767.0).rounded()))
        }

        return StereoLoopBuffer(interleavedPCM: pcm, sampleRate: sampleRate)
    }

    @inline(__always)
    public func sampleLinear(atFrame position: Double) -> (left: Double, right: Double) {
        guard frameCount > 0 else { return (0.0, 0.0) }
        let countD = Double(frameCount)
        var wrapped = position.truncatingRemainder(dividingBy: countD)
        if wrapped < 0.0 {
            wrapped += countD
        }

        let idx0 = Int(wrapped) % frameCount
        let idx1 = (idx0 + 1) % frameCount
        let frac = wrapped - floor(wrapped)
        let scale = 1.0 / 32_767.0

        let base0 = idx0 &* 2
        let base1 = idx1 &* 2
        let l0 = Double(samples[base0]) * scale
        let l1 = Double(samples[base1]) * scale
        let r0 = Double(samples[base0 &+ 1]) * scale
        let r1 = Double(samples[base1 &+ 1]) * scale

        return (l0 + (l1 - l0) * frac, r0 + (r1 - r0) * frac)
    }
}

// MARK: - Procedural Stereo Sound Generator + 3-Band Tone EQ

public struct ProceduralGeneratorState: Sendable {
    public var soundType: ProceduralSoundType = .pinkNoise
    public var prngLeft: Xorshift64PRNG
    public var prngRight: Xorshift64PRNG
    public var pinkLeft = VossMcCartneyPinkNoise()
    public var pinkRight = VossMcCartneyPinkNoise()

    private var brownLeft: Double = 0.0
    private var brownRight: Double = 0.0
    private var dcPrevInL: Double = 0.0
    private var dcPrevOutL: Double = 0.0
    private var dcPrevInR: Double = 0.0
    private var dcPrevOutR: Double = 0.0

    private var greenHPL = BiquadState()
    private var greenLPL = BiquadState()
    private var greenHPR = BiquadState()
    private var greenTPR = BiquadState()

    private var whiteLPL = BiquadState()
    private var whiteLPR = BiquadState()

    private var fanPhase: Double = 0.0
    private var fanLfoPhase: Double = 0.0
    private var fanLPL = BiquadState()
    private var fanLPR = BiquadState()

    private var dropletEnvL: Double = 0.0
    private var dropletEnvR: Double = 0.0
    private var dropletBandL = BiquadState()
    private var dropletBandR = BiquadState()
    private var rainBedLPL = BiquadState()
    private var rainBedLPR = BiquadState()

    private var surfPhaseA: Double = 0.0
    private var surfPhaseB: Double = 0.7
    private var surfToneL: Double = 0.0
    private var surfToneR: Double = 0.0

    private var cabinPhase1: Double = 0.0
    private var cabinPhase2: Double = 0.0
    private var cabinLPL = BiquadState()
    private var cabinLPR = BiquadState()

    private var heartBeatClock: Double = 0.0
    private var heartPhase: Double = 0.0
    private var wombLPL = BiquadState()
    private var wombLPR = BiquadState()

    // Blue, Violet, Binaural (Delta/Theta) & Baby Shush DSP states
    private var bluePrevL: Double = 0.0
    private var bluePrevR: Double = 0.0
    private var binauralPhaseL: Double = 0.0
    private var binauralPhaseR: Double = 0.0
    private var shushClock: Double = 0.0
    private var blueHPCoeff = BiquadFilterCoefficients.identity

    // Cached voice coefficients for current sampleRate
    private var cachedSampleRate: Double = 0.0
    private var whiteLPCoeff = BiquadFilterCoefficients.identity
    private var greenHPCoeff = BiquadFilterCoefficients.identity
    private var greenLPCoeff = BiquadFilterCoefficients.identity
    private var fanLPCoeff = BiquadFilterCoefficients.identity
    private var dropletBandCoeff = BiquadFilterCoefficients.identity
    private var rainBedLPCoeff = BiquadFilterCoefficients.identity
    private var cabinLPCoeff = BiquadFilterCoefficients.identity
    private var wombLPCoeff = BiquadFilterCoefficients.identity

    // Per-channel 3-band Biquad Tone EQ
    private var eqLowGainDB: Double = 0.0
    private var eqMidGainDB: Double = 0.0
    private var eqHighGainDB: Double = 0.0
    private var eqLowCoeff = BiquadFilterCoefficients.identity
    private var eqMidCoeff = BiquadFilterCoefficients.identity
    private var eqHighCoeff = BiquadFilterCoefficients.identity
    private var eqActive: Bool = false

    private var eqLowStateL = BiquadState()
    private var eqMidStateL = BiquadState()
    private var eqHighStateL = BiquadState()
    private var eqLowStateR = BiquadState()
    private var eqMidStateR = BiquadState()
    private var eqHighStateR = BiquadState()

    // Playback cursor for bundled stereo sample buffers
    private var samplePlayhead: Double = 0.0

    // Click-free slot ramp & gain smoothing
    public var slotID: UUID = UUID()
    private var antiClickRampSamplesRemaining: Int = 0
    private var antiClickRampTotal: Int = 1
    private var smoothedLayerGain: Double = 0.0
    private var hasInitializedLayerGain: Bool = false

    public init(slotIndex: Int) {
        let baseSeed = UInt64(0x6A09_E667_F3BC_C909) &+ UInt64(slotIndex + 1) &* 0x9E37_79B9_7F4A_7C15
        self.prngLeft = Xorshift64PRNG(seed: baseSeed)
        self.prngRight = Xorshift64PRNG(seed: baseSeed ^ 0xBF58_476D_1CE4_E5B9)
    }

    public mutating func resetForLayer(id: UUID, soundType: ProceduralSoundType, sampleRate: Double) {
        self.slotID = id
        self.soundType = soundType
        samplePlayhead = 0.0
        pinkLeft.reset()
        pinkRight.reset()
        brownLeft = 0.0
        brownRight = 0.0
        dcPrevInL = 0.0
        dcPrevOutL = 0.0
        dcPrevInR = 0.0
        dcPrevOutR = 0.0
        greenHPL.reset()
        greenLPL.reset()
        greenHPR.reset()
        greenTPR.reset()
        whiteLPL.reset()
        whiteLPR.reset()
        fanLPL.reset()
        fanLPR.reset()
        dropletEnvL = 0.0
        dropletEnvR = 0.0
        dropletBandL.reset()
        dropletBandR.reset()
        rainBedLPL.reset()
        rainBedLPR.reset()
        surfToneL = 0.0
        surfToneR = 0.0
        cabinLPL.reset()
        cabinLPR.reset()
        heartBeatClock = 0.0
        heartPhase = 0.0
        wombLPL.reset()
        wombLPR.reset()
        bluePrevL = 0.0
        bluePrevR = 0.0
        binauralPhaseL = 0.0
        binauralPhaseR = 0.0
        shushClock = 0.0
        eqLowStateL.reset()
        eqMidStateL.reset()
        eqHighStateL.reset()
        eqLowStateR.reset()
        eqMidStateR.reset()
        eqHighStateR.reset()

        let ramp = max(64, Int((0.015 * max(8_000.0, sampleRate)).rounded()))
        antiClickRampTotal = ramp
        antiClickRampSamplesRemaining = ramp
        smoothedLayerGain = 0.0
        hasInitializedLayerGain = false
        ensureVoiceCoefficients(sampleRate: sampleRate)
    }

    @inline(__always)
    public mutating func stepLayerGain(targetGain: Double, smoothingAlpha: Double) -> Double {
        let clamped = min(1.0, max(0.0, targetGain))
        if !hasInitializedLayerGain {
            smoothedLayerGain = clamped
            hasInitializedLayerGain = true
            return clamped
        }
        smoothedLayerGain += smoothingAlpha * (clamped - smoothedLayerGain)
        if abs(clamped - smoothedLayerGain) < 1e-6 {
            smoothedLayerGain = clamped
        }
        return smoothedLayerGain
    }

    public mutating func updateEQ(lowDB: Double, midDB: Double, highDB: Double, sampleRate: Double) {
        let sr = max(8_000.0, sampleRate)
        let srChanged = abs(sr - cachedSampleRate) > 1.0
        if srChanged {
            ensureVoiceCoefficients(sampleRate: sr)
        }
        let eqChanged = abs(lowDB - eqLowGainDB) >= 0.05
            || abs(midDB - eqMidGainDB) >= 0.05
            || abs(highDB - eqHighGainDB) >= 0.05
        if eqChanged || srChanged {
            let wasActive = eqActive
            eqLowGainDB = lowDB
            eqMidGainDB = midDB
            eqHighGainDB = highDB
            eqLowCoeff = BiquadFilterCoefficients.lowShelf(sampleRate: sr, frequency: AppConstants.lowEQFrequencyHz, gainDB: lowDB)
            eqMidCoeff = BiquadFilterCoefficients.peakingEQ(sampleRate: sr, frequency: AppConstants.midEQFrequencyHz, gainDB: midDB, q: 0.9)
            eqHighCoeff = BiquadFilterCoefficients.highShelf(sampleRate: sr, frequency: AppConstants.highEQFrequencyHz, gainDB: highDB)
            eqActive = abs(lowDB) >= 0.05 || abs(midDB) >= 0.05 || abs(highDB) >= 0.05
            if wasActive && !eqActive {
                eqLowStateL.reset()
                eqMidStateL.reset()
                eqHighStateL.reset()
                eqLowStateR.reset()
                eqMidStateR.reset()
                eqHighStateR.reset()
            }
        }
    }

    private mutating func ensureVoiceCoefficients(sampleRate: Double) {
        let sr = max(8_000.0, sampleRate)
        guard abs(sr - cachedSampleRate) > 1.0 else { return }
        cachedSampleRate = sr
        whiteLPCoeff = BiquadFilterCoefficients.lowPass(sampleRate: sr, frequency: 13_500.0, q: 0.707)
        greenHPCoeff = BiquadFilterCoefficients.highPass(sampleRate: sr, frequency: 160.0, q: 0.707)
        greenLPCoeff = BiquadFilterCoefficients.lowPass(sampleRate: sr, frequency: 1_750.0, q: 0.707)
        fanLPCoeff = BiquadFilterCoefficients.lowPass(sampleRate: sr, frequency: 920.0, q: 0.65)
        dropletBandCoeff = BiquadFilterCoefficients.bandPass(sampleRate: sr, frequency: 2_350.0, q: 1.8)
        rainBedLPCoeff = BiquadFilterCoefficients.lowPass(sampleRate: sr, frequency: 3_600.0, q: 0.65)
        cabinLPCoeff = BiquadFilterCoefficients.lowPass(sampleRate: sr, frequency: 740.0, q: 0.70)
        wombLPCoeff = BiquadFilterCoefficients.lowPass(sampleRate: sr, frequency: 280.0, q: 0.75)
        blueHPCoeff = BiquadFilterCoefficients.highPass(sampleRate: sr, frequency: 240.0, q: 0.707)

        eqLowCoeff = BiquadFilterCoefficients.lowShelf(sampleRate: sr, frequency: AppConstants.lowEQFrequencyHz, gainDB: eqLowGainDB)
        eqMidCoeff = BiquadFilterCoefficients.peakingEQ(sampleRate: sr, frequency: AppConstants.midEQFrequencyHz, gainDB: eqMidGainDB, q: 0.9)
        eqHighCoeff = BiquadFilterCoefficients.highShelf(sampleRate: sr, frequency: AppConstants.highEQFrequencyHz, gainDB: eqHighGainDB)
    }

    @inline(__always)
    private mutating func nextBrownSample(isLeft: Bool) -> Double {
        let white = isLeft ? prngLeft.nextBipolarDouble() : prngRight.nextBipolarDouble()
        if isLeft {
            brownLeft = (brownLeft * 0.994) + (white * 0.055)
            brownLeft = min(1.5, max(-1.5, brownLeft))
            let hp = brownLeft - dcPrevInL + 0.996 * dcPrevOutL
            dcPrevInL = brownLeft
            dcPrevOutL = hp
            return hp * 0.85
        } else {
            brownRight = (brownRight * 0.994) + (white * 0.055)
            brownRight = min(1.5, max(-1.5, brownRight))
            let hp = brownRight - dcPrevInR + 0.996 * dcPrevOutR
            dcPrevInR = brownRight
            dcPrevOutR = hp
            return hp * 0.85
        }
    }

    @inline(__always)
    private mutating func nextRainFallback(sampleRate sr: Double, dropletDensity: Double, bedLevel: Double) -> (left: Double, right: Double) {
        let bedL = rainBedLPL.process(pinkLeft.nextSample(using: &prngLeft) * bedLevel, coefficients: rainBedLPCoeff)
        let bedR = rainBedLPR.process(pinkRight.nextSample(using: &prngRight) * bedLevel, coefficients: rainBedLPCoeff)

        if prngLeft.nextUnitDouble() < (dropletDensity / sr) {
            dropletEnvL = 0.25 + prngLeft.nextUnitDouble() * 0.35
        }
        if prngRight.nextUnitDouble() < (dropletDensity / sr) {
            dropletEnvR = 0.25 + prngRight.nextUnitDouble() * 0.35
        }
        dropletEnvL *= 0.992
        dropletEnvR *= 0.992

        let dropL = dropletBandL.process(prngLeft.nextBipolarDouble() * dropletEnvL, coefficients: dropletBandCoeff)
        let dropR = dropletBandR.process(prngRight.nextBipolarDouble() * dropletEnvR, coefficients: dropletBandCoeff)
        return (bedL + dropL * 0.95, bedR + dropR * 0.95)
    }

    @inline(__always)
    private mutating func nextOceanFallback(sampleRate sr: Double) -> (left: Double, right: Double) {
        let dt = 1.0 / sr
        surfPhaseA += 2.0 * Double.pi * 0.085 * dt
        if surfPhaseA > 2.0 * Double.pi { surfPhaseA -= 2.0 * Double.pi }
        surfPhaseB += 2.0 * Double.pi * 0.052 * dt
        if surfPhaseB > 2.0 * Double.pi { surfPhaseB -= 2.0 * Double.pi }

        let swellL = 0.30 + 0.70 * pow(0.5 + 0.5 * sin(surfPhaseA), 1.6)
        let swellR = 0.30 + 0.70 * pow(0.5 + 0.5 * sin(surfPhaseA + 0.35), 1.6)
        let secondary = 0.75 + 0.25 * sin(surfPhaseB)

        let rawL = pinkLeft.nextSample(using: &prngLeft) * 0.75 + nextBrownSample(isLeft: true) * 0.35
        let rawR = pinkRight.nextSample(using: &prngRight) * 0.75 + nextBrownSample(isLeft: false) * 0.35

        let cutoffAlphaL = min(0.45, 0.02 + swellL * 0.22)
        let cutoffAlphaR = min(0.45, 0.02 + swellR * 0.22)
        surfToneL += cutoffAlphaL * (rawL - surfToneL)
        surfToneR += cutoffAlphaR * (rawR - surfToneR)

        return (surfToneL * swellL * secondary * 0.92, surfToneR * swellR * secondary * 0.92)
    }

    @inline(__always)
    private mutating func nextCabinFallback(sampleRate sr: Double) -> (left: Double, right: Double) {
        let dt = 1.0 / sr
        cabinPhase1 += 2.0 * Double.pi * 92.0 * dt
        if cabinPhase1 > 2.0 * Double.pi { cabinPhase1 -= 2.0 * Double.pi }
        cabinPhase2 += 2.0 * Double.pi * 138.0 * dt
        if cabinPhase2 > 2.0 * Double.pi { cabinPhase2 -= 2.0 * Double.pi }

        let turbine = sin(cabinPhase1) * 0.05 + sin(cabinPhase2) * 0.03
        let rumbleL = cabinLPL.process(nextBrownSample(isLeft: true) * 0.70 + pinkLeft.nextSample(using: &prngLeft) * 0.35, coefficients: cabinLPCoeff)
        let rumbleR = cabinLPR.process(nextBrownSample(isLeft: false) * 0.70 + pinkRight.nextSample(using: &prngRight) * 0.35, coefficients: cabinLPCoeff)
        return (rumbleL + turbine, rumbleR + turbine * 0.96)
    }

    @inline(__always)
    public mutating func nextStereoSample(sampleRate: Double, sampleBuffer: StereoLoopBuffer? = nil) -> (left: Double, right: Double) {
        let sr = max(8_000.0, sampleRate)
        ensureVoiceCoefficients(sampleRate: sr)

        var left = 0.0
        var right = 0.0

        if let sampleBuffer {
            let sample = sampleBuffer.sampleLinear(atFrame: samplePlayhead)
            let step = max(0.1, sampleBuffer.sampleRate / sr)
            let nextPos = samplePlayhead + step
            let limit = Double(max(1, sampleBuffer.frameCount))
            samplePlayhead = nextPos >= limit ? nextPos.truncatingRemainder(dividingBy: limit) : nextPos
            left = sample.left
            right = sample.right
        } else {
            switch soundType {
            case .whiteNoise:
                let wL = prngLeft.nextBipolarDouble() * 0.38
                let wR = prngRight.nextBipolarDouble() * 0.38
                left = whiteLPL.process(wL, coefficients: whiteLPCoeff)
                right = whiteLPR.process(wR, coefficients: whiteLPCoeff)

            case .pinkNoise:
                left = pinkLeft.nextSample(using: &prngLeft) * 0.82
                right = pinkRight.nextSample(using: &prngRight) * 0.82

            case .brownNoise:
                left = nextBrownSample(isLeft: true) * 0.72
                right = nextBrownSample(isLeft: false) * 0.72

            case .greenNoise:
                let pL = pinkLeft.nextSample(using: &prngLeft) * 1.15
                let pR = pinkRight.nextSample(using: &prngRight) * 1.15
                left = greenLPL.process(greenHPL.process(pL, coefficients: greenHPCoeff), coefficients: greenLPCoeff)
                right = greenTPR.process(greenHPR.process(pR, coefficients: greenHPCoeff), coefficients: greenLPCoeff)

            case .blueNoise:
                // +3 dB/oct differentiated light pink/white blend shaped safely below Nyquist
                let wL = pinkLeft.nextSample(using: &prngLeft) * 0.55 + prngLeft.nextBipolarDouble() * 0.25
                let wR = pinkRight.nextSample(using: &prngRight) * 0.55 + prngRight.nextBipolarDouble() * 0.25
                let diffL = wL - 0.52 * bluePrevL
                let diffR = wR - 0.52 * bluePrevR
                bluePrevL = wL
                bluePrevR = wR
                left = whiteLPL.process(greenHPL.process(diffL, coefficients: blueHPCoeff), coefficients: whiteLPCoeff) * 0.92
                right = whiteLPR.process(greenHPR.process(diffR, coefficients: blueHPCoeff), coefficients: whiteLPCoeff) * 0.92

            case .violetNoise:
                // +6 dB/oct differentiated noise gently rolled off above 13.5 kHz for crisp tinnitus masking
                let wL = prngLeft.nextBipolarDouble() * 0.34
                let wR = prngRight.nextBipolarDouble() * 0.34
                let diffL = wL - bluePrevL
                let diffR = wR - bluePrevR
                bluePrevL = wL
                bluePrevR = wR
                left = whiteLPL.process(diffL, coefficients: whiteLPCoeff)
                right = whiteLPR.process(diffR, coefficients: whiteLPCoeff)

            case .grayNoise:
                // Balanced equal-loudness psychoacoustic contour combining warm low foundation and soft air
                let bL = nextBrownSample(isLeft: true) * 0.48
                let bR = nextBrownSample(isLeft: false) * 0.48
                let pL = pinkLeft.nextSample(using: &prngLeft) * 0.36
                let pR = pinkRight.nextSample(using: &prngRight) * 0.36
                let airL = whiteLPL.process(greenHPL.process(prngLeft.nextBipolarDouble() * 0.16, coefficients: greenHPCoeff), coefficients: whiteLPCoeff)
                let airR = whiteLPR.process(greenHPR.process(prngRight.nextBipolarDouble() * 0.16, coefficients: greenHPCoeff), coefficients: whiteLPCoeff)
                left = bL + pL + airL
                right = bR + pR + airR

            case .deltaSleepTone:
                let dt = 1.0 / sr
                binauralPhaseL += 2.0 * Double.pi * 128.0 * dt
                binauralPhaseR += 2.0 * Double.pi * 130.0 * dt
                if binauralPhaseL > 2.0 * Double.pi { binauralPhaseL -= 2.0 * Double.pi }
                if binauralPhaseR > 2.0 * Double.pi { binauralPhaseR -= 2.0 * Double.pi }
                let padL = wombLPL.process(pinkLeft.nextSample(using: &prngLeft) * 0.30, coefficients: wombLPCoeff)
                let padR = wombLPR.process(pinkRight.nextSample(using: &prngRight) * 0.30, coefficients: wombLPCoeff)
                left = sin(binauralPhaseL) * 0.16 + sin(binauralPhaseL * 0.5) * 0.05 + padL
                right = sin(binauralPhaseR) * 0.16 + sin(binauralPhaseR * 0.5) * 0.05 + padR

            case .thetaCalmTone:
                let dt = 1.0 / sr
                binauralPhaseL += 2.0 * Double.pi * 174.0 * dt
                binauralPhaseR += 2.0 * Double.pi * 180.0 * dt
                if binauralPhaseL > 2.0 * Double.pi { binauralPhaseL -= 2.0 * Double.pi }
                if binauralPhaseR > 2.0 * Double.pi { binauralPhaseR -= 2.0 * Double.pi }
                let padL = cabinLPL.process(pinkLeft.nextSample(using: &prngLeft) * 0.28, coefficients: cabinLPCoeff)
                let padR = cabinLPR.process(pinkRight.nextSample(using: &prngRight) * 0.28, coefficients: cabinLPCoeff)
                left = sin(binauralPhaseL) * 0.15 + sin(binauralPhaseL * 1.5) * 0.03 + padL
                right = sin(binauralPhaseR) * 0.15 + sin(binauralPhaseR * 1.5) * 0.03 + padR

            case .babyShush:
                let dt = 1.0 / sr
                let period = 1.54
                shushClock += dt
                if shushClock >= period { shushClock -= period }
                let norm = shushClock / period
                let burst = norm < 0.58 ? sin((norm / 0.58) * Double.pi) : 0.0
                let env = 0.18 + 0.82 * pow(burst, 1.35)
                let breathL = rainBedLPL.process(pinkLeft.nextSample(using: &prngLeft) * 0.72, coefficients: rainBedLPCoeff)
                let breathR = rainBedLPR.process(pinkRight.nextSample(using: &prngRight) * 0.72, coefficients: rainBedLPCoeff)
                left = breathL * env
                right = breathR * env

            case .boxFan:
                let dt = 1.0 / sr
                fanPhase += 2.0 * Double.pi * 58.0 * dt
                if fanPhase > 2.0 * Double.pi { fanPhase -= 2.0 * Double.pi }
                fanLfoPhase += 2.0 * Double.pi * 0.85 * dt
                if fanLfoPhase > 2.0 * Double.pi { fanLfoPhase -= 2.0 * Double.pi }

                let hum = sin(fanPhase) * 0.065 + sin(fanPhase * 2.0) * 0.032 + sin(fanPhase * 3.0) * 0.015
                let mod = 0.84 + 0.16 * sin(fanLfoPhase)
                let airL = fanLPL.process(pinkLeft.nextSample(using: &prngLeft) * 0.90, coefficients: fanLPCoeff)
                let airR = fanLPR.process(pinkRight.nextSample(using: &prngRight) * 0.90, coefficients: fanLPCoeff)
                left = (airL * mod) + hum
                right = (airR * (0.84 + 0.16 * cos(fanLfoPhase * 0.97))) + hum * 0.96

            case .wombHeartbeat:
                let dt = 1.0 / sr
                let cycleSeconds = 60.0 / 64.0
                heartBeatClock += dt
                if heartBeatClock >= cycleSeconds {
                    heartBeatClock -= cycleSeconds
                }
                heartPhase += 2.0 * Double.pi * 56.0 * dt
                if heartPhase > 2.0 * Double.pi { heartPhase -= 2.0 * Double.pi }

                let lubEnv = exp(-pow((heartBeatClock - 0.09) / 0.042, 2.0))
                let dubEnv = exp(-pow((heartBeatClock - 0.30) / 0.046, 2.0)) * 0.72
                let pulse = sin(heartPhase) * (lubEnv + dubEnv) * 0.26

                let flowL = wombLPL.process(nextBrownSample(isLeft: true) * 0.85, coefficients: wombLPCoeff)
                let flowR = wombLPR.process(nextBrownSample(isLeft: false) * 0.85, coefficients: wombLPCoeff)
                let flowMod = 0.82 + 0.22 * (lubEnv + dubEnv)
                left = flowL * flowMod + pulse
                right = flowR * flowMod + pulse

            // Procedural fallback voices for the 38 field-recording types when bundle buffers are not loaded (e.g. unit tests / async decode gap)
            case .rain, .rainOnWindow, .rainOnPorchRoof, .steadyShower:
                let sample = nextRainFallback(sampleRate: sr, dropletDensity: 38.0, bedLevel: 0.68)
                left = sample.left
                right = sample.right

            case .heavyRain, .riverRapids:
                let sample = nextRainFallback(sampleRate: sr, dropletDensity: 72.0, bedLevel: 0.85)
                left = sample.left
                right = sample.right

            case .oceanSurf, .forestStream, .recedingTide, .nightSailboat:
                let sample = nextOceanFallback(sampleRate: sr)
                left = sample.left
                right = sample.right

            case .distantThunder, .summerThunderstorm, .cabinDrone, .nightTrain, .airConditioner,
                 .clothesDryer, .tableFan, .dishwasherHum, .washingMachine, .distantHighway:
                let sample = nextCabinFallback(sampleRate: sr)
                left = sample.left
                right = sample.right

            case .pineForestBreeze, .nightCrickets, .morningBirds, .cozyFireplace, .coffeeShop,
                 .purringCat, .meadowWind, .nightFrogs, .summerCicadas, .forestWalk,
                 .windChimes, .cabinWoodstove, .vinylCrackle, .clockTicking:
                let pL = pinkLeft.nextSample(using: &prngLeft) * 0.75
                let pR = pinkRight.nextSample(using: &prngRight) * 0.75
                left = rainBedLPL.process(pL, coefficients: rainBedLPCoeff)
                right = rainBedLPR.process(pR, coefficients: rainBedLPCoeff)

            case .warmPiano, .deepSleepDrone, .chillLofi, .acousticGuitar:
                let dt = 1.0 / sr
                cabinPhase1 += 2.0 * Double.pi * 110.0 * dt
                if cabinPhase1 > 2.0 * Double.pi { cabinPhase1 -= 2.0 * Double.pi }
                let pad = sin(cabinPhase1) * 0.08 + sin(cabinPhase1 * 1.5) * 0.04
                let warmL = wombLPL.process(pinkLeft.nextSample(using: &prngLeft) * 0.35, coefficients: cabinLPCoeff)
                let warmR = wombLPR.process(pinkRight.nextSample(using: &prngRight) * 0.35, coefficients: cabinLPCoeff)
                left = warmL + pad
                right = warmR + pad * 0.96
            }
        }

        if eqActive {
            left = eqHighStateL.process(
                eqMidStateL.process(eqLowStateL.process(left, coefficients: eqLowCoeff), coefficients: eqMidCoeff),
                coefficients: eqHighCoeff
            )
            right = eqHighStateR.process(
                eqMidStateR.process(eqLowStateR.process(right, coefficients: eqLowCoeff), coefficients: eqMidCoeff),
                coefficients: eqHighCoeff
            )
        }

        if antiClickRampSamplesRemaining > 0 {
            let done = antiClickRampTotal - antiClickRampSamplesRemaining + 1
            let rampGain = Double(done) / Double(max(1, antiClickRampTotal))
            antiClickRampSamplesRemaining -= 1
            left *= rampGain
            right *= rampGain
        }

        return (left, right)
    }
}

// MARK: - Thread-Safe Audio Render Controller (Zero @MainActor Access on Audio Thread)

public struct RenderLayerControl: Equatable, Sendable {
    public var id: UUID
    public var soundType: ProceduralSoundType
    public var volume: Double
    public var isMuted: Bool
    public var lowGainDB: Double
    public var midGainDB: Double
    public var highGainDB: Double

    public static let empty = RenderLayerControl(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!,
        soundType: .pinkNoise,
        volume: 0.0,
        isMuted: true,
        lowGainDB: 0.0,
        midGainDB: 0.0,
        highGainDB: 0.0
    )

    public init(
        id: UUID,
        soundType: ProceduralSoundType,
        volume: Double,
        isMuted: Bool,
        lowGainDB: Double,
        midGainDB: Double,
        highGainDB: Double
    ) {
        self.id = id
        self.soundType = soundType
        self.volume = volume
        self.isMuted = isMuted
        self.lowGainDB = lowGainDB
        self.midGainDB = midGainDB
        self.highGainDB = highGainDB
    }

    public init(from layer: SoundLayerConfig) {
        self.init(
            id: layer.id,
            soundType: layer.soundType,
            volume: layer.volume,
            isMuted: layer.isMuted,
            lowGainDB: layer.lowGainDB,
            midGainDB: layer.midGainDB,
            highGainDB: layer.highGainDB
        )
    }
}

public struct FadeRampControl: Equatable, Sendable {
    public var epoch: UInt64 = 0
    public var startFromCurrent: Bool = true
    public var startGain: Double = 0.0
    public var endGain: Double = 1.0
    public var durationSeconds: Double = 3.0
    public var curve: SleepFadeCurve = .smoothCosine
    public var stopPlaybackAtEnd: Bool = false
}

public struct RenderControlSnapshot: Sendable {
    public var isPlaying: Bool = false
    public var masterVolume: Double = 0.75
    public var layers: FixedSixLayers<RenderLayerControl> = FixedSixLayers(repeating: .empty, count: 0)
    public var fade: FadeRampControl = FadeRampControl()
}

public struct RenderTelemetry: Equatable, Sendable {
    public var rmsLevel: Double = 0.0
    public var currentEnvelopeGain: Double = 0.0
    public var completedFadeStopEpoch: UInt64 = 0
}

public struct SampleBufferSlot: Sendable {
    public var soundType: ProceduralSoundType
    public var buffer: StereoLoopBuffer?

    public static let empty = SampleBufferSlot(soundType: .pinkNoise, buffer: nil)

    public init(soundType: ProceduralSoundType, buffer: StereoLoopBuffer?) {
        self.soundType = soundType
        self.buffer = buffer
    }
}

private struct AudioThreadDSPBank: Sendable {
    var channels = FixedSixLayers<ProceduralGeneratorState>(repeating: ProceduralGeneratorState(slotIndex: 0), count: 6)
    var activeSampleBuffers = FixedSixLayers<SampleBufferSlot>(repeating: .empty, count: 6)
    var activeCount: Int = 0
    var lastFadeEpoch: UInt64 = 0
    var fadeActive: Bool = false
    var fadeCursorSamples: Int = 0
    var fadeTotalSamples: Int = 1
    var fadeStartGain: Double = 0.0
    var fadeEndGain: Double = 1.0
    var fadeCurve: SleepFadeCurve = .smoothCosine
    var stopAtEndOfFade: Bool = false
    var currentEnvelopeGain: Double = 0.0
    var lastControlSnapshot = RenderControlSnapshot()
    var smoothedMasterVolume: Double = 0.75
    var hasInitializedMasterVolume: Bool = false
    var wasActiveLastBuffer: Bool = false

    init() {
        channels.s0 = ProceduralGeneratorState(slotIndex: 0)
        channels.s1 = ProceduralGeneratorState(slotIndex: 1)
        channels.s2 = ProceduralGeneratorState(slotIndex: 2)
        channels.s3 = ProceduralGeneratorState(slotIndex: 3)
        channels.s4 = ProceduralGeneratorState(slotIndex: 4)
        channels.s5 = ProceduralGeneratorState(slotIndex: 5)
    }
}

/// Thread-safe, zero-allocation bridge between `@MainActor` `SleepAudioEngine` and the real-time `AVAudioSourceNode` render thread.
/// Never dispatches to `@MainActor`, allocates Swift objects, or blocks on `NSLock` inside `AVAudioSourceNode` callbacks.
public final class AudioRenderController: Sendable {
    private let controlLock = OSAllocatedUnfairLock(initialState: RenderControlSnapshot())
    private let bufferLock = OSAllocatedUnfairLock(initialState: FixedSixLayers<SampleBufferSlot>(repeating: .empty, count: 6))
    private let retainedBufferHistoryLock = OSAllocatedUnfairLock<[(addedAt: Date, buffers: FixedSixLayers<SampleBufferSlot>)]>(initialState: [])
    private let telemetryLock = OSAllocatedUnfairLock(initialState: RenderTelemetry())
    private let dspLock = OSAllocatedUnfairLock(initialState: AudioThreadDSPBank())

    public init() {}

    public func updateSampleBuffers(_ buffers: FixedSixLayers<SampleBufferSlot>) {
        bufferLock.withLock { slotStorage in
            slotStorage = buffers
        }
        retainedBufferHistoryLock.withLock { history in
            history.append((addedAt: Date(), buffers: buffers))
        }
    }

    public func drainRetiredBuffers(now: Date = Date()) {
        retainedBufferHistoryLock.withLock { history in
            guard history.count > 1 else { return }
            let cutoff = now.addingTimeInterval(-0.6)
            let latest = history.last!
            var kept = history.dropLast().filter { $0.addedAt > cutoff }
            kept.append(latest)
            history = kept
        }
    }

    public func updateMixer(layers: [SoundLayerConfig], masterVolume: Double, isPlaying: Bool) {
        var fixed = FixedSixLayers<RenderLayerControl>(repeating: .empty, count: min(AppConstants.proMaxActiveLayers, layers.count))
        for (idx, layer) in layers.prefix(AppConstants.proMaxActiveLayers).enumerated() {
            fixed[idx] = RenderLayerControl(from: layer)
        }

        let fixedSnapshot = fixed
        let clampedMaster = min(1.0, max(0.0, masterVolume))
        controlLock.withLock { snapshot in
            snapshot.layers = fixedSnapshot
            snapshot.masterVolume = clampedMaster
            snapshot.isPlaying = isPlaying
        }
    }

    @discardableResult
    public func scheduleFade(
        from explicitStart: Double? = nil,
        to endGain: Double,
        durationSeconds: TimeInterval,
        curve: SleepFadeCurve,
        stopPlaybackAtEnd: Bool
    ) -> UInt64 {
        controlLock.withLock { snapshot in
            let nextEpoch = snapshot.fade.epoch &+ 1
            snapshot.fade = FadeRampControl(
                epoch: nextEpoch,
                startFromCurrent: explicitStart == nil,
                startGain: min(1.0, max(0.0, explicitStart ?? 0.0)),
                endGain: min(1.0, max(0.0, endGain)),
                durationSeconds: max(0.0, durationSeconds),
                curve: curve,
                stopPlaybackAtEnd: stopPlaybackAtEnd
            )
            snapshot.isPlaying = true
            return nextEpoch
        }
    }

    public func stopImmediate() {
        controlLock.withLock { snapshot in
            snapshot.isPlaying = false
            let nextEpoch = snapshot.fade.epoch &+ 1
            snapshot.fade = FadeRampControl(
                epoch: nextEpoch,
                startFromCurrent: false,
                startGain: 0.0,
                endGain: 0.0,
                durationSeconds: 0.0,
                curve: .linear,
                stopPlaybackAtEnd: true
            )
        }
        telemetryLock.withLock { telemetry in
            telemetry.rmsLevel = 0.0
            telemetry.currentEnvelopeGain = 0.0
        }
    }

    public func readTelemetry() -> RenderTelemetry {
        telemetryLock.withLock { $0 }
    }

    public func makeAudioSourceNode(format: AVAudioFormat) -> AVAudioSourceNode {
        let sampleRate = max(8_000.0, format.sampleRate)
        return AVAudioSourceNode(format: format) { [weak self] isSilence, _, frameCount, outputData -> OSStatus in
            guard let self else {
                isSilence.pointee = true
                return noErr
            }
            let buffers = UnsafeMutableAudioBufferListPointer(outputData)
            let frames = Int(frameCount)
            guard frames > 0, !buffers.isEmpty else {
                isSilence.pointee = true
                return noErr
            }

            if buffers.count >= 2,
               let leftPtr = buffers[0].mData?.assumingMemoryBound(to: Float.self),
               let rightPtr = buffers[1].mData?.assumingMemoryBound(to: Float.self) {
                let hadAudio = self.renderStereoBuffers(
                    left: leftPtr,
                    right: rightPtr,
                    frameCount: frames,
                    sampleRate: sampleRate,
                    isRealtime: true
                )
                isSilence.pointee = ObjCBool(!hadAudio)
                return noErr
            }

            if let ptr = buffers[0].mData?.assumingMemoryBound(to: Float.self) {
                let channelCount = Int(buffers[0].mNumberChannels)
                if channelCount >= 2 {
                    let hadAudio = self.renderInterleavedStereoBuffer(
                        interleaved: ptr,
                        frameCount: frames,
                        channelCount: channelCount,
                        sampleRate: sampleRate,
                        isRealtime: true
                    )
                    isSilence.pointee = ObjCBool(!hadAudio)
                } else {
                    let hadAudio = self.renderMonoBuffer(
                        mono: ptr,
                        frameCount: frames,
                        sampleRate: sampleRate,
                        isRealtime: true
                    )
                    isSilence.pointee = ObjCBool(!hadAudio)
                }
                return noErr
            }

            isSilence.pointee = true
            return noErr
        }
    }

    /// Deterministic offline render path for XCTest verification (returns interleaved stereo `[L, R, L, R, ...]`).
    public func renderOfflineStereo(frameCount: Int, sampleRate: Double) -> [Float] {
        guard frameCount > 0 else { return [] }
        var interleaved = [Float](repeating: 0, count: frameCount * 2)
        interleaved.withUnsafeMutableBufferPointer { buf in
            if let base = buf.baseAddress {
                _ = renderInterleavedStereoBuffer(
                    interleaved: base,
                    frameCount: frameCount,
                    channelCount: 2,
                    sampleRate: sampleRate,
                    isRealtime: false
                )
            }
        }
        return interleaved
    }

    @inline(__always)
    private func renderStereoBuffers(
        left: UnsafeMutablePointer<Float>,
        right: UnsafeMutablePointer<Float>,
        frameCount: Int,
        sampleRate: Double,
        isRealtime: Bool
    ) -> Bool {
        renderFrames(frameCount: frameCount, sampleRate: sampleRate, isRealtime: isRealtime) { i, outL, outR in
            left[i] = outL
            right[i] = outR
        }
    }

    @inline(__always)
    private func renderInterleavedStereoBuffer(
        interleaved: UnsafeMutablePointer<Float>,
        frameCount: Int,
        channelCount: Int,
        sampleRate: Double,
        isRealtime: Bool
    ) -> Bool {
        renderFrames(frameCount: frameCount, sampleRate: sampleRate, isRealtime: isRealtime) { i, outL, outR in
            let base = i * channelCount
            interleaved[base] = outL
            interleaved[base + 1] = outR
            if channelCount > 2 {
                for ch in 2..<channelCount {
                    interleaved[base + ch] = 0.0
                }
            }
        }
    }

    @inline(__always)
    private func renderMonoBuffer(
        mono: UnsafeMutablePointer<Float>,
        frameCount: Int,
        sampleRate: Double,
        isRealtime: Bool
    ) -> Bool {
        renderFrames(frameCount: frameCount, sampleRate: sampleRate, isRealtime: isRealtime) { i, outL, outR in
            mono[i] = (outL + outR) * 0.5
        }
    }

    @inline(__always)
    private func renderFrames(
        frameCount: Int,
        sampleRate: Double,
        isRealtime: Bool,
        writeSample: (Int, Float, Float) -> Void
    ) -> Bool {
        if isRealtime {
            if let result = dspLock.withLockIfAvailable({ dspBank in
                renderFramesBody(
                    dspBank: &dspBank,
                    frameCount: frameCount,
                    sampleRate: sampleRate,
                    isRealtime: true,
                    writeSample: writeSample
                )
            }) {
                return result
            }
            for i in 0..<frameCount {
                writeSample(i, 0.0, 0.0)
            }
            return false
        } else {
            return dspLock.withLock { dspBank in
                renderFramesBody(
                    dspBank: &dspBank,
                    frameCount: frameCount,
                    sampleRate: sampleRate,
                    isRealtime: false,
                    writeSample: writeSample
                )
            }
        }
    }

    @inline(__always)
    private func renderFramesBody(
        dspBank: inout AudioThreadDSPBank,
        frameCount: Int,
        sampleRate: Double,
        isRealtime: Bool,
        writeSample: (Int, Float, Float) -> Void
    ) -> Bool {
        if isRealtime {
            if let latest = controlLock.withLockIfAvailable({ $0 }) {
                dspBank.lastControlSnapshot = latest
            }
            if let latestBuffers = bufferLock.withLockIfAvailable({ $0 }) {
                dspBank.activeSampleBuffers = latestBuffers
            }
        } else {
            dspBank.lastControlSnapshot = controlLock.withLock { $0 }
            dspBank.activeSampleBuffers = bufferLock.withLock { $0 }
        }

        let control = dspBank.lastControlSnapshot
        let fadeCompletedEpoch = Self.syncFadeAndLayers(dspBank: &dspBank, control: control, sampleRate: sampleRate)

        let activeCount = min(AppConstants.proMaxActiveLayers, control.layers.count)
        let alreadyHalted = dspBank.stopAtEndOfFade && !dspBank.fadeActive && dspBank.currentEnvelopeGain <= 0.0001
        let shouldPlay = control.isPlaying && activeCount > 0 && !alreadyHalted

        if !shouldPlay {
            dspBank.wasActiveLastBuffer = false
            for i in 0..<frameCount {
                writeSample(i, 0.0, 0.0)
            }
            let envNow = dspBank.currentEnvelopeGain
            let completedEpoch = max(fadeCompletedEpoch, alreadyHalted ? dspBank.lastFadeEpoch : 0)
            Self.publishTelemetry(
                telemetryLock: telemetryLock,
                isRealtime: isRealtime,
                rms: 0.0,
                envelopeGain: envNow,
                completedFadeStopEpoch: completedEpoch
            )
            return false
        }

        let sr = max(8_000.0, sampleRate)
        let gainSmoothAlpha = 1.0 - exp(-1.0 / (0.006 * sr))
        if !dspBank.wasActiveLastBuffer || !dspBank.hasInitializedMasterVolume {
            dspBank.smoothedMasterVolume = control.masterVolume
            dspBank.hasInitializedMasterVolume = true
        }
        dspBank.wasActiveLastBuffer = true

        var sumSq = 0.0
        var latestCompletedFade = fadeCompletedEpoch
        let targetMaster = control.masterVolume

        for i in 0..<frameCount {
            let envGain = Self.advanceEnvelopeSample(dspBank: &dspBank)
            if dspBank.stopAtEndOfFade && !dspBank.fadeActive && envGain <= 0.0001 {
                latestCompletedFade = max(latestCompletedFade, dspBank.lastFadeEpoch)
            }

            dspBank.smoothedMasterVolume += gainSmoothAlpha * (targetMaster - dspBank.smoothedMasterVolume)
            if abs(targetMaster - dspBank.smoothedMasterVolume) < 1e-6 {
                dspBank.smoothedMasterVolume = targetMaster
            }

            let gain = dspBank.smoothedMasterVolume * envGain
            var mixL = 0.0
            var mixR = 0.0

            if gain > 0.00001 {
                for slot in 0..<activeCount {
                    let layer = control.layers[slot]
                    let targetLayerGain = layer.isMuted ? 0.0 : layer.volume
                    let layerGain = dspBank.channels[slot].stepLayerGain(
                        targetGain: targetLayerGain,
                        smoothingAlpha: gainSmoothAlpha
                    )
                    guard layerGain > 0.00001 else { continue }
                    let slotBuf = dspBank.activeSampleBuffers[slot]
                    let matchingBuffer = (slotBuf.soundType == layer.soundType) ? slotBuf.buffer : nil
                    let sample = dspBank.channels[slot].nextStereoSample(sampleRate: sr, sampleBuffer: matchingBuffer)
                    mixL += sample.left * layerGain
                    mixR += sample.right * layerGain
                }
                mixL = tanh(mixL * gain * 0.90) * 0.95
                mixR = tanh(mixR * gain * 0.90) * 0.95
            }

            if !mixL.isFinite { mixL = 0.0 }
            if !mixR.isFinite { mixR = 0.0 }

            let outL = Float(mixL)
            let outR = Float(mixR)
            writeSample(i, outL, outR)
            sumSq += Double(outL * outL + outR * outR) * 0.5
        }

        let rms = sqrt(sumSq / Double(max(1, frameCount)))
        let envNow = dspBank.currentEnvelopeGain
        Self.publishTelemetry(
            telemetryLock: telemetryLock,
            isRealtime: isRealtime,
            rms: rms,
            envelopeGain: envNow,
            completedFadeStopEpoch: latestCompletedFade
        )

        return true
    }

    @inline(__always)
    private static func publishTelemetry(
        telemetryLock: OSAllocatedUnfairLock<RenderTelemetry>,
        isRealtime: Bool,
        rms: Double,
        envelopeGain: Double,
        completedFadeStopEpoch: UInt64
    ) {
        let update: @Sendable (inout RenderTelemetry) -> Void = { telemetry in
            telemetry.rmsLevel = rms
            telemetry.currentEnvelopeGain = envelopeGain
            if completedFadeStopEpoch > telemetry.completedFadeStopEpoch {
                telemetry.completedFadeStopEpoch = completedFadeStopEpoch
            }
        }
        if isRealtime {
            _ = telemetryLock.withLockIfAvailable(update)
        } else {
            telemetryLock.withLock(update)
        }
    }

    @inline(__always)
    private static func syncFadeAndLayers(
        dspBank: inout AudioThreadDSPBank,
        control: RenderControlSnapshot,
        sampleRate: Double
    ) -> UInt64 {
        let count = min(AppConstants.proMaxActiveLayers, control.layers.count)
        dspBank.activeCount = count

        for slot in 0..<count {
            let layer = control.layers[slot]
            if dspBank.channels[slot].slotID != layer.id || dspBank.channels[slot].soundType != layer.soundType {
                dspBank.channels[slot].resetForLayer(id: layer.id, soundType: layer.soundType, sampleRate: sampleRate)
            }
            dspBank.channels[slot].updateEQ(
                lowDB: layer.lowGainDB,
                midDB: layer.midGainDB,
                highDB: layer.highGainDB,
                sampleRate: sampleRate
            )
        }

        var immediateFinishedEpoch: UInt64 = 0
        if control.fade.epoch != dspBank.lastFadeEpoch {
            dspBank.lastFadeEpoch = control.fade.epoch
            dspBank.fadeStartGain = control.fade.startFromCurrent
                ? dspBank.currentEnvelopeGain
                : control.fade.startGain
            dspBank.fadeEndGain = control.fade.endGain
            dspBank.fadeCurve = control.fade.curve
            dspBank.stopAtEndOfFade = control.fade.stopPlaybackAtEnd

            let totalSamples = Int((control.fade.durationSeconds * max(8_000.0, sampleRate)).rounded())
            if totalSamples <= 1 {
                dspBank.fadeActive = false
                dspBank.fadeCursorSamples = 0
                dspBank.fadeTotalSamples = 1
                dspBank.currentEnvelopeGain = dspBank.fadeEndGain
                if dspBank.stopAtEndOfFade && dspBank.currentEnvelopeGain <= 0.0001 {
                    immediateFinishedEpoch = dspBank.lastFadeEpoch
                }
            } else {
                dspBank.fadeActive = true
                dspBank.fadeCursorSamples = 0
                dspBank.fadeTotalSamples = totalSamples
                dspBank.currentEnvelopeGain = dspBank.fadeStartGain
            }
        }

        return immediateFinishedEpoch
    }

    @inline(__always)
    private static func advanceEnvelopeSample(dspBank: inout AudioThreadDSPBank) -> Double {
        guard dspBank.fadeActive else {
            return dspBank.currentEnvelopeGain
        }
        dspBank.fadeCursorSamples += 1
        let progress = Double(dspBank.fadeCursorSamples) / Double(max(1, dspBank.fadeTotalSamples))
        let curved = dspBank.fadeCurve.evaluate(progress: progress)
        let gain = dspBank.fadeStartGain + (dspBank.fadeEndGain - dspBank.fadeStartGain) * curved
        dspBank.currentEnvelopeGain = min(1.0, max(0.0, gain))

        if dspBank.fadeCursorSamples >= dspBank.fadeTotalSamples {
            dspBank.fadeActive = false
            dspBank.currentEnvelopeGain = dspBank.fadeEndGain
        }
        return dspBank.currentEnvelopeGain
    }
}
