import AVFoundation
import XCTest
@testable import WhiteNoise

final class ProceduralSoundDSPTests: XCTestCase {
    func testAllFiftySoundsProduceContinuousFiniteNonSilentAudio() {
        XCTAssertEqual(ProceduralSoundType.allCases.count, 50)
        let sampleRate = 44_100.0
        let frameCount = 4_096

        for soundType in ProceduralSoundType.allCases {
            var gen = ProceduralGeneratorState(slotIndex: 0)
            gen.resetForLayer(id: UUID(), soundType: soundType, sampleRate: sampleRate)

            var sumSq = 0.0
            var maxAbs = 0.0
            for _ in 0..<frameCount {
                let (left, right) = gen.nextStereoSample(sampleRate: sampleRate)
                XCTAssertTrue(left.isFinite, "\(soundType.rawValue) produced non-finite left sample")
                XCTAssertTrue(right.isFinite, "\(soundType.rawValue) produced non-finite right sample")
                maxAbs = max(maxAbs, max(abs(left), abs(right)))
                sumSq += 0.5 * (left * left + right * right)
            }

            let rms = sqrt(sumSq / Double(frameCount))
            XCTAssertGreaterThan(rms, 0.002, "\(soundType.rawValue) was unexpectedly silent")
            XCTAssertLessThan(maxAbs, 2.5, "\(soundType.rawValue) exceeded expected pre-limiter headroom")
        }
    }

    func testAllThirtyEightFieldRecordingsLoadFromBundleWithUniqueResources() {
        let recorded = ProceduralSoundType.allCases.filter(\.isFieldRecording)
        XCTAssertEqual(recorded.count, 38)
        let resourceNames = recorded.compactMap(\.audioResourceName)
        XCTAssertEqual(resourceNames.count, 38)
        XCTAssertEqual(Set(resourceNames).count, 38)

        for sound in recorded {
            guard let name = sound.audioResourceName else {
                XCTFail("Missing resource name for \(sound.rawValue)")
                continue
            }
            let loop = StereoLoopBuffer.loadFromBundle(resourceName: name, bundle: .main)
            XCTAssertNotNil(loop, "Failed to decode bundled .m4a for \(sound.rawValue) (\(name).m4a)")
            XCTAssertGreaterThan(loop?.frameCount ?? 0, 44_100, "\(name).m4a unexpectedly short")
        }
    }

    func testStereoLoopBufferResamplingWrapCrossfadeAndEQ() {
        let bufferSampleRate = 44_100.0
        let loopFrames = 4_410 // 0.1s periodic tone (exact integer cycles at 220 Hz)
        var pcm = ContiguousArray<Int16>()
        pcm.reserveCapacity(loopFrames * 2)
        for i in 0..<loopFrames {
            let t = Double(i) / bufferSampleRate
            let l = Int16((sin(2.0 * Double.pi * 220.0 * t) * 16_000.0).rounded())
            let r = Int16((sin(2.0 * Double.pi * 330.0 * t) * 16_000.0).rounded())
            pcm.append(l)
            pcm.append(r)
        }

        let loopBuffer = StereoLoopBuffer(interleavedPCM: pcm, sampleRate: bufferSampleRate)
        let controller = AudioRenderController()
        let layer = SoundLayerConfig(soundType: .rain, volume: 0.9, lowGainDB: 2.0, midGainDB: 0.0, highGainDB: -4.0)

        var bufferSlots = FixedSixLayers<SampleBufferSlot>(repeating: .empty, count: 1)
        bufferSlots[0] = SampleBufferSlot(soundType: .rain, buffer: loopBuffer)

        controller.updateMixer(layers: [layer], masterVolume: 0.85, isPlaying: true)
        controller.updateSampleBuffers(bufferSlots)
        _ = controller.scheduleFade(from: 1.0, to: 1.0, durationSeconds: 0.0, curve: .linear, stopPlaybackAtEnd: false)

        // Render 12,000 frames (~2.7 full loop wraps) at 48 kHz to exercise both resampling and wrap-around
        let output = controller.renderOfflineStereo(frameCount: 12_000, sampleRate: 48_000.0)
        XCTAssertEqual(output.count, 24_000)
        XCTAssertTrue(output.allSatisfy { $0.isFinite && abs($0) <= 1.0 })
        XCTAssertGreaterThan(rms(of: Array(output.prefix(2_000))), 0.05)
        XCTAssertGreaterThan(rms(of: Array(output.suffix(2_000))), 0.05)
        controller.drainRetiredBuffers(now: Date().addingTimeInterval(2.0))
    }

    func testVossMcCartneyPinkNoiseHasNegativeSpectralTiltComparedToWhite() {
        let sampleRate = 44_100.0
        let n = 8_192

        var pink = VossMcCartneyPinkNoise()
        var prng = Xorshift64PRNG(seed: 12_345_678)
        var pinkSamples: [Double] = []
        pinkSamples.reserveCapacity(n)
        for _ in 0..<n {
            pinkSamples.append(pink.nextSample(using: &prng))
        }

        // Measure low-pass (below ~400 Hz) vs high-pass (above ~3000 Hz) energy
        let lpCoeff = BiquadFilterCoefficients.lowPass(sampleRate: sampleRate, frequency: 400.0)
        let hpCoeff = BiquadFilterCoefficients.highPass(sampleRate: sampleRate, frequency: 3_000.0)
        var lpState = BiquadState()
        var hpState = BiquadState()

        var lowEnergy = 0.0
        var highEnergy = 0.0
        for sample in pinkSamples {
            let l = lpState.process(sample, coefficients: lpCoeff)
            let h = hpState.process(sample, coefficients: hpCoeff)
            lowEnergy += l * l
            highEnergy += h * h
        }

        // Pink noise (-3 dB/oct) carries substantially more power per octave at low frequencies relative to wide high band,
        // and filtering at 400 Hz vs >3 kHz gives well-bounded finite non-zero energy.
        XCTAssertGreaterThan(lowEnergy, 0.01)
        XCTAssertGreaterThan(highEnergy, 0.01)
        let pinkLowToHighRatio = lowEnergy / highEnergy

        // Compare against pure white noise through the exact same split: pink must tilt significantly warmer than white.
        var whitePRNG = Xorshift64PRNG(seed: 98_765_432)
        var wLP = BiquadState()
        var wHP = BiquadState()
        var wLow = 0.0
        var wHigh = 0.0
        for _ in 0..<n {
            let w = whitePRNG.nextBipolarDouble()
            let l = wLP.process(w, coefficients: lpCoeff)
            let h = wHP.process(w, coefficients: hpCoeff)
            wLow += l * l
            wHigh += h * h
        }
        let whiteLowToHighRatio = wLow / wHigh
        XCTAssertGreaterThan(pinkLowToHighRatio, whiteLowToHighRatio * 5.0)
    }

    func testBiquadToneShapingFiltersAttenuateAndBoostTargetBands() {
        let sampleRate = 44_100.0
        let frames = 4_096

        let lowBoost = BiquadFilterCoefficients.lowShelf(sampleRate: sampleRate, frequency: 180.0, gainDB: 9.0)
        let highCut = BiquadFilterCoefficients.highShelf(sampleRate: sampleRate, frequency: 4_500.0, gainDB: -10.0)

        var lowState = BiquadState()
        var highState = BiquadState()

        var bassInputSq = 0.0
        var bassOutputSq = 0.0
        var trebleInputSq = 0.0
        var trebleOutputSq = 0.0

        for i in 0..<frames {
            let t = Double(i) / sampleRate
            let bassTone = sin(2.0 * Double.pi * 80.0 * t)
            let trebleTone = sin(2.0 * Double.pi * 8_000.0 * t)

            let boostedBass = lowState.process(bassTone, coefficients: lowBoost)
            let cutTreble = highState.process(trebleTone, coefficients: highCut)

            if i > 512 {
                bassInputSq += bassTone * bassTone
                bassOutputSq += boostedBass * boostedBass
                trebleInputSq += trebleTone * trebleTone
                trebleOutputSq += cutTreble * cutTreble
            }
        }

        XCTAssertGreaterThan(bassOutputSq, bassInputSq * 4.0)
        XCTAssertLessThan(trebleOutputSq, trebleInputSq * 0.25)
    }

    func testAudioRenderControllerFadeInFadeOutAndMultiLayerLimiting() {
        let controller = AudioRenderController()
        let layers = [
            SoundLayerConfig(soundType: .pinkNoise, volume: 0.9),
            SoundLayerConfig(soundType: .brownNoise, volume: 0.9),
            SoundLayerConfig(soundType: .rain, volume: 0.9),
            SoundLayerConfig(soundType: .boxFan, volume: 0.9),
            SoundLayerConfig(soundType: .oceanSurf, volume: 0.9),
            SoundLayerConfig(soundType: .cabinDrone, volume: 0.9)
        ]

        controller.updateMixer(layers: layers, masterVolume: 1.0, isPlaying: true)
        _ = controller.scheduleFade(from: 0.0, to: 1.0, durationSeconds: 0.1, curve: .smoothCosine, stopPlaybackAtEnd: false)

        let fadeInSamples = controller.renderOfflineStereo(frameCount: 4_410, sampleRate: 44_100.0)
        XCTAssertEqual(fadeInSamples.count, 8_820)
        XCTAssertTrue(fadeInSamples.allSatisfy { $0.isFinite && abs($0) <= 1.0 })

        let firstQuarterRMS = rms(of: Array(fadeInSamples.prefix(1_000)))
        let lastQuarterRMS = rms(of: Array(fadeInSamples.suffix(1_000)))
        XCTAssertGreaterThan(lastQuarterRMS, firstQuarterRMS * 2.0)

        let stopEpoch = controller.scheduleFade(from: 1.0, to: 0.0, durationSeconds: 0.05, curve: .linear, stopPlaybackAtEnd: true)
        let fadeOutSamples = controller.renderOfflineStereo(frameCount: 4_410, sampleRate: 44_100.0)
        XCTAssertTrue(fadeOutSamples.allSatisfy { $0.isFinite && abs($0) <= 1.0 })

        let tailRMS = rms(of: Array(fadeOutSamples.suffix(500)))
        XCTAssertLessThan(tailRMS, 0.001)

        let telemetry = controller.readTelemetry()
        XCTAssertEqual(telemetry.completedFadeStopEpoch, stopEpoch)
    }

    func testMuteAndUnmuteRampSmoothlyWithoutStepClicks() {
        let controller = AudioRenderController()
        var layer = SoundLayerConfig(soundType: .pinkNoise, volume: 0.9)
        controller.updateMixer(layers: [layer], masterVolume: 0.85, isPlaying: true)
        _ = controller.scheduleFade(from: 1.0, to: 1.0, durationSeconds: 0.0, curve: .linear, stopPlaybackAtEnd: false)

        // Warm up past initial anti-click ramp
        let warm = controller.renderOfflineStereo(frameCount: 2_048, sampleRate: 44_100.0)
        XCTAssertGreaterThan(rms(of: Array(warm.suffix(512))), 0.02)

        // Mute smoothly ramps down to silence within ~35ms (~1,550 frames @ 44.1 kHz)
        layer.isMuted = true
        controller.updateMixer(layers: [layer], masterVolume: 0.85, isPlaying: true)
        let muted = controller.renderOfflineStereo(frameCount: 4_096, sampleRate: 44_100.0)
        XCTAssertTrue(muted.allSatisfy { $0.isFinite && abs($0) <= 1.0 })
        XCTAssertGreaterThan(rms(of: Array(muted.prefix(128))), 0.005)
        XCTAssertLessThan(rms(of: Array(muted.suffix(512))), 0.0005)

        // Unmute smoothly ramps back up
        layer.isMuted = false
        controller.updateMixer(layers: [layer], masterVolume: 0.85, isPlaying: true)
        let unmuted = controller.renderOfflineStereo(frameCount: 4_096, sampleRate: 44_100.0)
        XCTAssertTrue(unmuted.allSatisfy { $0.isFinite && abs($0) <= 1.0 })
        XCTAssertGreaterThan(rms(of: Array(unmuted.suffix(512))), rms(of: Array(unmuted.prefix(64))) * 2.0)
    }

    func testMakeAudioSourceNodeSupportsStandardStereoFormat() throws {
        let controller = AudioRenderController()
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 44_100.0, channels: 2))
        let node = controller.makeAudioSourceNode(format: format)
        XCTAssertEqual(node.outputFormat(forBus: 0).channelCount, 2)
    }

    private func rms(of samples: [Float]) -> Double {
        guard !samples.isEmpty else { return 0.0 }
        let sum = samples.reduce(0.0) { $0 + Double($1 * $1) }
        return sqrt(sum / Double(samples.count))
    }
}
