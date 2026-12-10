import Accelerate
import Foundation

public struct AcousticBandLevel: Identifiable, Hashable, Sendable {
    public let id: Int
    public let centerFrequencyHz: Double
    public let label: String
    public let decibels: Double
    public let normalizedLevel: Double

    public init(
        id: Int,
        centerFrequencyHz: Double,
        label: String,
        decibels: Double,
        normalizedLevel: Double
    ) {
        self.id = id
        self.centerFrequencyHz = centerFrequencyHz
        self.label = label
        self.decibels = decibels
        self.normalizedLevel = normalizedLevel
    }
}

public struct AcousticAnalysisFrame: Hashable, Sendable {
    public let instantaneousDB: Double
    public let rmsLinear: Double
    public let dbfs: Double
    public let bandLevels: [AcousticBandLevel]
    public let waveformBars: [Double]

    public init(
        instantaneousDB: Double,
        rmsLinear: Double,
        dbfs: Double,
        bandLevels: [AcousticBandLevel],
        waveformBars: [Double]
    ) {
        self.instantaneousDB = instantaneousDB
        self.rmsLinear = rmsLinear
        self.dbfs = dbfs
        self.bandLevels = bandLevels
        self.waveformBars = waveformBars
    }
}

public struct NoiseDoseResult: Hashable, Sendable {
    public let standard: DosimeterStandard
    public let dosePercent: Double
    public let allowableHoursAtAverage: Double
    public let projected8HourDosePercent: Double
    public let isOverExposureLimit: Bool

    public init(
        standard: DosimeterStandard,
        dosePercent: Double,
        allowableHoursAtAverage: Double,
        projected8HourDosePercent: Double,
        isOverExposureLimit: Bool
    ) {
        self.standard = standard
        self.dosePercent = dosePercent
        self.allowableHoursAtAverage = allowableHoursAtAverage
        self.projected8HourDosePercent = projected8HourDosePercent
        self.isOverExposureLimit = isOverExposureLimit
    }
}

public enum AcousticDSP {
    public static let octaveBandCentersHz: [(hz: Double, label: String)] = [
        (63, "63"),
        (125, "125"),
        (250, "250"),
        (500, "500"),
        (1_000, "1k"),
        (2_000, "2k"),
        (4_000, "4k"),
        (8_000, "8k"),
        (16_000, "16k")
    ]

    public static func placeholderBands(baselineDB: Double = 24.0) -> [AcousticBandLevel] {
        octaveBandCentersHz.enumerated().map { index, band in
            AcousticBandLevel(
                id: index,
                centerFrequencyHz: band.hz,
                label: band.label,
                decibels: baselineDB,
                normalizedLevel: normalizedDB(baselineDB)
            )
        }
    }

    /// Computes linear Root Mean Square amplitude using Apple's Accelerate `vDSP_rmsqv`.
    public static func rms(of samples: [Float]) -> Double {
        guard !samples.isEmpty else { return 0.0 }
        var result: Float = 0.0
        samples.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            vDSP_rmsqv(base, 1, &result, vDSP_Length(samples.count))
        }
        guard result.isFinite, result >= 0 else { return 0.0 }
        return Double(result)
    }

    /// Converts linear RMS amplitude `[0..1+]` into decibels relative to full scale (dBFS).
    public static func dBFS(fromRMS rms: Double, floorDB: Double = -100.0) -> Double {
        guard rms.isFinite, rms > 0 else { return floorDB }
        let safeRMS = max(rms, 1e-9)
        let db = 20.0 * log10(safeRMS)
        return min(0.0, max(floorDB, db))
    }

    /// Maps dBFS into calibrated SPL (dB) bounded cleanly to display limits.
    public static func calibratedSPL(
        dBFS: Double,
        referenceOffsetDB: Double = AppConstants.defaultReferenceOffsetDB,
        userOffsetDB: Double = 0.0
    ) -> Double {
        guard dBFS.isFinite else { return AppConstants.minDisplayDB }
        let raw = dBFS + referenceOffsetDB + userOffsetDB
        return min(AppConstants.maxDisplayDB, max(AppConstants.minDisplayDB, raw))
    }

    public static func normalizedDB(_ decibels: Double) -> Double {
        let span = AppConstants.maxDisplayDB - AppConstants.minDisplayDB
        guard span > 0 else { return 0.0 }
        let fraction = (decibels - AppConstants.minDisplayDB) / span
        return min(1.0, max(0.0, fraction))
    }

    /// IEC 61672-1:2013 A, C, and Z frequency weighting gain in decibels at frequency `hz`.
    public static func weightingGainDB(atFrequencyHz hz: Double, weighting: FrequencyWeighting) -> Double {
        switch weighting {
        case .zWeighted:
            return 0.0
        case .aWeighted, .cWeighted:
            guard hz.isFinite, hz > 0 else { return -120.0 }
            let f2 = hz * hz
            let c1 = 20.598997 * 20.598997
            let c4 = 12194.217 * 12194.217

            if weighting == .cWeighted {
                let numerator = c4 * f2
                let denominator = (f2 + c1) * (f2 + c4)
                guard denominator > 0, numerator > 0 else { return -120.0 }
                let ratio = numerator / denominator
                return 20.0 * log10(ratio) + 0.06
            } else {
                let c2 = 107.65265 * 107.65265
                let c3 = 737.86223 * 737.86223
                let numerator = c4 * f2 * f2
                let denominator = (f2 + c1) * sqrt((f2 + c2) * (f2 + c3)) * (f2 + c4)
                guard denominator > 0, numerator > 0 else { return -120.0 }
                let ratio = numerator / denominator
                return 20.0 * log10(ratio) + 2.00
            }
        }
    }

    /// IEC 61672 exponential time-weighting response (Fast 125 ms / Slow 1000 ms).
    public static func smoothedDecibel(
        previous: Double,
        target: Double,
        deltaTimeSeconds: Double,
        speed: MeterResponseSpeed
    ) -> Double {
        guard previous.isFinite, previous > 0 else { return target }
        guard target.isFinite else { return previous }
        let dt = max(0.001, deltaTimeSeconds)
        let tau = max(0.01, speed.timeConstantSeconds)
        let alpha = min(1.0, max(0.0, 1.0 - exp(-dt / tau)))
        return previous + alpha * (target - previous)
    }

    /// Logarithmic energy-equivalent continuous sound level (LAeq / Leq).
    public static func laeq(fromSamples decibelSamples: [Double]) -> Double {
        let valid = decibelSamples.filter { $0.isFinite && $0 >= 0 }
        guard !valid.isEmpty else { return 0.0 }

        var energySum = 0.0
        for db in valid {
            let clamped = min(160.0, max(0.0, db))
            energySum += pow(10.0, clamped / 10.0)
        }
        let averageEnergy = energySum / Double(valid.count)
        guard averageEnergy > 0 else { return 0.0 }
        return 10.0 * log10(averageEnergy)
    }

    /// Runs RMS, Hann-windowed radix-2 `vDSP` FFT, A/C/Z spectral weighting, and 9-octave band extraction.
    public static func analyzeFrame(
        samples: [Float],
        sampleRate: Double = 48_000.0,
        weighting: FrequencyWeighting = .aWeighted,
        userOffsetDB: Double = 0.0,
        waveformBarCount: Int = 28
    ) -> AcousticAnalysisFrame {
        guard !samples.isEmpty else {
            return AcousticAnalysisFrame(
                instantaneousDB: AppConstants.minDisplayDB,
                rmsLinear: 0.0,
                dbfs: -100.0,
                bandLevels: placeholderBands(),
                waveformBars: Array(repeating: 0.05, count: max(1, waveformBarCount))
            )
        }

        let safeRate = sampleRate > 1_000 ? sampleRate : 48_000.0
        let rmsLinear = rms(of: samples)
        let unweightedDBFS = dBFS(fromRMS: rmsLinear)
        let waveform = downsampleWaveform(samples: samples, barCount: max(1, waveformBarCount))

        let fftSize = selectedFFTSize(for: samples.count)
        var fftInput = [Float](repeating: 0.0, count: fftSize)
        let copyCount = min(samples.count, fftSize)
        for idx in 0..<copyCount {
            fftInput[idx] = samples[idx]
        }

        var window = [Float](repeating: 0.0, count: fftSize)
        vDSP_hann_window(&window, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))

        var windowed = [Float](repeating: 0.0, count: fftSize)
        vDSP_vmul(fftInput, 1, window, 1, &windowed, 1, vDSP_Length(fftSize))

        let halfSize = fftSize / 2
        let log2n = vDSP_Length(round(log2(Double(fftSize))))

        guard let fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2)) else {
            let fallbackSPL = calibratedSPL(dBFS: unweightedDBFS, userOffsetDB: userOffsetDB)
            return AcousticAnalysisFrame(
                instantaneousDB: fallbackSPL,
                rmsLinear: rmsLinear,
                dbfs: unweightedDBFS,
                bandLevels: placeholderBands(baselineDB: fallbackSPL),
                waveformBars: waveform
            )
        }
        defer { vDSP_destroy_fftsetup(fftSetup) }

        var realp = [Float](repeating: 0.0, count: halfSize)
        var imagp = [Float](repeating: 0.0, count: halfSize)
        var magnitudesSq = [Float](repeating: 0.0, count: halfSize)

        realp.withUnsafeMutableBufferPointer { realBuf in
            imagp.withUnsafeMutableBufferPointer { imagBuf in
                guard let realBase = realBuf.baseAddress, let imagBase = imagBuf.baseAddress else { return }
                var splitComplex = DSPSplitComplex(realp: realBase, imagp: imagBase)
                windowed.withUnsafeBufferPointer { winBuf in
                    guard let winBase = winBuf.baseAddress else { return }
                    winBase.withMemoryRebound(to: DSPComplex.self, capacity: halfSize) { complexPtr in
                        vDSP_ctoz(complexPtr, 2, &splitComplex, 1, vDSP_Length(halfSize))
                    }
                }
                vDSP_fft_zrip(fftSetup, &splitComplex, 1, log2n, FFTDirection(FFT_FORWARD))
                vDSP_zvmags(&splitComplex, 1, &magnitudesSq, 1, vDSP_Length(halfSize))
            }
        }

        let binResolutionHz = safeRate / Double(fftSize)
        var unweightedTotalEnergy = 0.0
        var weightedTotalEnergy = 0.0
        var bandEnergies = [Double](repeating: 0.0, count: octaveBandCentersHz.count)
        let sqrt2 = sqrt(2.0)

        for bin in 1..<halfSize {
            let energy = Double(magnitudesSq[bin])
            guard energy.isFinite, energy > 0 else { continue }
            let freqHz = Double(bin) * binResolutionHz
            let gainDB = weightingGainDB(atFrequencyHz: freqHz, weighting: weighting)
            let gainLinear = pow(10.0, gainDB / 10.0)
            let weightedEnergy = energy * gainLinear

            unweightedTotalEnergy += energy
            weightedTotalEnergy += weightedEnergy

            for bandIndex in 0..<octaveBandCentersHz.count {
                let center = octaveBandCentersHz[bandIndex].hz
                let lowEdge = center / sqrt2
                let highEdge = center * sqrt2
                if freqHz >= lowEdge && freqHz < highEdge {
                    bandEnergies[bandIndex] += weightedEnergy
                    break
                }
            }
        }

        let weightingDeltaDB: Double
        if unweightedTotalEnergy > 1e-18 && weightedTotalEnergy > 1e-18 {
            let rawDelta = 10.0 * log10(weightedTotalEnergy / unweightedTotalEnergy)
            weightingDeltaDB = min(6.0, max(-50.0, rawDelta))
        } else {
            weightingDeltaDB = 0.0
        }

        let weightedDBFS = unweightedDBFS + weightingDeltaDB
        let instantaneousSPL = calibratedSPL(dBFS: weightedDBFS, userOffsetDB: userOffsetDB)

        let bands: [AcousticBandLevel] = octaveBandCentersHz.enumerated().map { index, meta in
            let bandEnergy = bandEnergies[index]
            let bandDB: Double
            if weightedTotalEnergy > 1e-18 && bandEnergy > 1e-18 {
                let relDB = 10.0 * log10(bandEnergy / weightedTotalEnergy)
                bandDB = min(AppConstants.maxDisplayDB, max(AppConstants.minDisplayDB, instantaneousSPL + relDB))
            } else {
                bandDB = AppConstants.minDisplayDB
            }
            return AcousticBandLevel(
                id: index,
                centerFrequencyHz: meta.hz,
                label: meta.label,
                decibels: bandDB,
                normalizedLevel: normalizedDB(bandDB)
            )
        }

        return AcousticAnalysisFrame(
            instantaneousDB: instantaneousSPL,
            rmsLinear: rmsLinear,
            dbfs: weightedDBFS,
            bandLevels: bands,
            waveformBars: waveform
        )
    }

    /// Computes cumulative NIOSH or OSHA noise dose percentage from timestamped duration slices.
    public static func calculateNoiseDose(
        samples: [(decibels: Double, durationSeconds: TimeInterval)],
        standard: DosimeterStandard,
        minimumIntegrationDB: Double = 70.0
    ) -> NoiseDoseResult {
        var totalDosePercent = 0.0
        var totalDurationSeconds = 0.0
        var weightedSamples: [Double] = []

        for sample in samples where sample.decibels.isFinite && sample.durationSeconds > 0 {
            totalDurationSeconds += sample.durationSeconds
            weightedSamples.append(sample.decibels)
            guard sample.decibels >= minimumIntegrationDB else { continue }

            let allowableSeconds = allowableDurationSeconds(atDecibels: sample.decibels, standard: standard)
            if allowableSeconds > 0 {
                totalDosePercent += 100.0 * (sample.durationSeconds / allowableSeconds)
            }
        }

        let avgLevel = laeq(fromSamples: weightedSamples)
        let allowableAtAvgHours: Double
        if avgLevel >= minimumIntegrationDB {
            allowableAtAvgHours = allowableDurationSeconds(atDecibels: avgLevel, standard: standard) / 3600.0
        } else {
            allowableAtAvgHours = 24.0
        }

        let projected8Hour: Double
        if totalDurationSeconds > 0 {
            projected8Hour = totalDosePercent * ((standard.referenceHours * 3600.0) / totalDurationSeconds)
        } else {
            projected8Hour = 0.0
        }

        return NoiseDoseResult(
            standard: standard,
            dosePercent: max(0.0, totalDosePercent),
            allowableHoursAtAverage: max(0.0, allowableAtAvgHours),
            projected8HourDosePercent: max(0.0, projected8Hour),
            isOverExposureLimit: totalDosePercent >= 100.0
        )
    }

    public static func calculateNoiseDose(
        averageDB: Double,
        durationSeconds: TimeInterval,
        standard: DosimeterStandard
    ) -> NoiseDoseResult {
        calculateNoiseDose(
            samples: [(decibels: averageDB, durationSeconds: durationSeconds)],
            standard: standard
        )
    }

    public static func allowableDurationSeconds(
        atDecibels decibels: Double,
        standard: DosimeterStandard
    ) -> TimeInterval {
        let exponent = (decibels - standard.criterionDB) / standard.exchangeRateDB
        let referenceSeconds = standard.referenceHours * 3600.0
        let denominator = pow(2.0, exponent)
        guard denominator > 0, denominator.isFinite else { return 0.0 }
        return referenceSeconds / denominator
    }

    private static func selectedFFTSize(for sampleCount: Int) -> Int {
        if sampleCount >= 2048 { return 2048 }
        if sampleCount >= 1024 { return 1024 }
        if sampleCount >= 512 { return 512 }
        return 256
    }

    private static func downsampleWaveform(samples: [Float], barCount: Int) -> [Double] {
        guard !samples.isEmpty, barCount > 0 else { return [] }
        let step = max(1, samples.count / barCount)
        var bars: [Double] = []
        bars.reserveCapacity(barCount)

        for idx in 0..<barCount {
            let start = min(samples.count - 1, idx * step)
            let end = min(samples.count, start + step)
            var peak: Float = 0.0
            for pos in start..<end {
                let mag = abs(samples[pos])
                if mag > peak { peak = mag }
            }
            let db = dBFS(fromRMS: Double(peak) * 0.7071)
            let spl = calibratedSPL(dBFS: db)
            bars.append(max(0.06, normalizedDB(spl)))
        }
        return bars
    }
}
