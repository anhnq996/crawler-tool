import Foundation
import SwiftData

public enum DemoDataSeeder {
    @MainActor
    @discardableResult
    public static func seedIfNeeded(
        into context: ModelContext,
        locale: Locale = L10n.activeLocale,
        forceReset: Bool = false
    ) -> Int {
        if forceReset {
            let existing = (try? context.fetch(FetchDescriptor<NoiseSession>())) ?? []
            for session in existing where session.isDemo {
                context.delete(session)
            }
        }

        let current = (try? context.fetch(FetchDescriptor<NoiseSession>())) ?? []
        if !forceReset && current.contains(where: \.isDemo) {
            return 0
        }

        let now = Date()
        let specs: [(
            title: String,
            location: String,
            preset: AcousticEnvironmentPreset,
            weighting: FrequencyWeighting,
            speed: MeterResponseSpeed,
            hoursAgo: Double,
            duration: Double,
            baseline: Double,
            amplitude: Double,
            threshold: Double,
            notes: String
        )] = [
            (
                L10n.tr("Nursery White Noise Check", locale: locale),
                L10n.tr("Baby Nursery", locale: locale),
                .babyNursery,
                .aWeighted,
                .slow,
                2.5,
                600,
                44.0,
                7.5,
                50.0,
                L10n.tr("Sound machine placed 2m from crib; safe AAP range.", locale: locale)
            ),
            (
                L10n.tr("Quiet Bedroom Baseline", locale: locale),
                L10n.tr("Master Bedroom", locale: locale),
                .sleepRoom,
                .aWeighted,
                .slow,
                10.0,
                900,
                38.5,
                5.0,
                45.0,
                L10n.tr("Overnight window-closed ambient floor.", locale: locale)
            ),
            (
                L10n.tr("Street & Neighbor Peak Log", locale: locale),
                L10n.tr("Living Room Window", locale: locale),
                .neighborDispute,
                .cWeighted,
                .fast,
                26.0,
                420,
                64.5,
                14.5,
                65.0,
                L10n.tr("Low-frequency bass spikes documented for landlord report.", locale: locale)
            ),
            (
                L10n.tr("Workshop & Acoustic Check", locale: locale),
                L10n.tr("Home Studio", locale: locale),
                .studioWorkshop,
                .aWeighted,
                .fast,
                52.0,
                480,
                76.0,
                12.5,
                85.0,
                L10n.tr("Checked fan & monitor levels under NIOSH 85 dBA limit.", locale: locale)
            )
        ]

        var inserted = 0
        for spec in specs {
            let start = now.addingTimeInterval(-spec.hoursAgo * 3600.0)
            let end = start.addingTimeInterval(spec.duration)
            _ = makeSampleSession(
                title: spec.title,
                location: spec.location,
                preset: spec.preset,
                weighting: spec.weighting,
                speed: spec.speed,
                startedAt: start,
                endedAt: end,
                durationSeconds: spec.duration,
                baselineDB: spec.baseline,
                amplitudeDB: spec.amplitude,
                thresholdDB: spec.threshold,
                notes: spec.notes,
                into: context
            )
            inserted += 1
        }

        try? context.save()
        return inserted
    }

    @MainActor
    private static func makeSampleSession(
        title: String,
        location: String,
        preset: AcousticEnvironmentPreset,
        weighting: FrequencyWeighting,
        speed: MeterResponseSpeed,
        startedAt: Date,
        endedAt: Date,
        durationSeconds: Double,
        baselineDB: Double,
        amplitudeDB: Double,
        thresholdDB: Double,
        notes: String,
        into context: ModelContext
    ) -> NoiseSession {
        let pointCount = 30
        let stepSeconds = durationSeconds / Double(pointCount)

        var values: [Double] = []
        var peaks: [Double] = []
        var exceedances = 0
        var doseSlices: [(decibels: Double, durationSeconds: TimeInterval)] = []

        let sessionID = UUID()
        var points: [NoiseSamplePoint] = []
        points.reserveCapacity(pointCount)

        for index in 0..<pointCount {
            let progress = Double(index) / Double(max(1, pointCount - 1))
            let wave = sin(progress * .pi * 4.0) * (amplitudeDB * 0.6)
            let spike = (index == 11 || index == 21) ? (amplitudeDB * 0.85) : 0.0
            let db = min(120.0, max(25.0, baselineDB + wave + spike))
            let peak = min(125.0, db + 2.4)
            let isExceeded = peak >= thresholdDB
            if isExceeded { exceedances += 1 }

            values.append(db)
            peaks.append(peak)
            doseSlices.append((decibels: db, durationSeconds: stepSeconds))

            let elapsed = Double(index) * stepSeconds
            let point = NoiseSamplePoint(
                sessionID: sessionID,
                timestamp: startedAt.addingTimeInterval(elapsed),
                elapsedSeconds: elapsed,
                decibelValue: db,
                peakDecibelValue: peak,
                weighting: weighting,
                isExceedance: isExceeded
            )
            points.append(point)
        }

        let minVal = values.min() ?? baselineDB
        let maxVal = peaks.max() ?? baselineDB
        let avgVal = values.reduce(0, +) / Double(values.count)
        let laeqVal = AcousticDSP.laeq(fromSamples: values)
        let niosh = AcousticDSP.calculateNoiseDose(samples: doseSlices, standard: .niosh).dosePercent
        let osha = AcousticDSP.calculateNoiseDose(samples: doseSlices, standard: .osha).dosePercent

        let session = NoiseSession(
            id: sessionID,
            title: title,
            locationLabel: location,
            preset: preset,
            weighting: weighting,
            responseSpeed: speed,
            startedAt: startedAt,
            endedAt: endedAt,
            durationSeconds: durationSeconds,
            minDB: minVal,
            avgDB: avgVal,
            maxDB: maxVal,
            laeqDB: laeqVal,
            calibrationOffsetDB: 0.0,
            thresholdDB: thresholdDB,
            exceedanceCount: exceedances,
            nioshDosePercent: niosh,
            oshaDosePercent: osha,
            isDemo: true,
            notes: notes
        )

        context.insert(session)
        for point in points {
            point.session = session
            context.insert(point)
        }
        session.samplePoints = points
        return session
    }
}
