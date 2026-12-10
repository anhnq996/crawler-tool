import Foundation
import SwiftData

@Model
public final class NoiseSession {
    public var id: UUID = UUID()
    public var title: String = ""
    public var locationLabel: String = ""
    public var presetRaw: String = AcousticEnvironmentPreset.custom.rawValue
    public var weightingRaw: String = FrequencyWeighting.aWeighted.rawValue
    public var responseSpeedRaw: String = MeterResponseSpeed.fast.rawValue
    public var startedAt: Date = Date()
    public var endedAt: Date = Date()
    public var durationSeconds: Double = 0
    public var minDB: Double = 0
    public var avgDB: Double = 0
    public var maxDB: Double = 0
    public var laeqDB: Double = 0
    public var calibrationOffsetDB: Double = 0
    public var thresholdDB: Double = 60
    public var exceedanceCount: Int = 0
    public var nioshDosePercent: Double = 0
    public var oshaDosePercent: Double = 0
    public var isDemo: Bool = false
    public var notes: String = ""

    @Relationship(deleteRule: .cascade, inverse: \NoiseSamplePoint.session)
    public var samplePoints: [NoiseSamplePoint] = []

    public init(
        id: UUID = UUID(),
        title: String,
        locationLabel: String = "",
        preset: AcousticEnvironmentPreset = .custom,
        weighting: FrequencyWeighting = .aWeighted,
        responseSpeed: MeterResponseSpeed = .fast,
        startedAt: Date = Date(),
        endedAt: Date = Date(),
        durationSeconds: Double = 0,
        minDB: Double = 0,
        avgDB: Double = 0,
        maxDB: Double = 0,
        laeqDB: Double = 0,
        calibrationOffsetDB: Double = 0,
        thresholdDB: Double = 60,
        exceedanceCount: Int = 0,
        nioshDosePercent: Double = 0,
        oshaDosePercent: Double = 0,
        isDemo: Bool = false,
        notes: String = "",
        samplePoints: [NoiseSamplePoint] = []
    ) {
        self.id = id
        self.title = Self.sanitizeTitle(title, fallbackPreset: preset)
        self.locationLabel = locationLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        self.presetRaw = preset.rawValue
        self.weightingRaw = weighting.rawValue
        self.responseSpeedRaw = responseSpeed.rawValue
        self.startedAt = startedAt
        self.endedAt = endedAt >= startedAt ? endedAt : startedAt
        self.durationSeconds = max(0, durationSeconds)
        self.minDB = minDB
        self.avgDB = avgDB
        self.maxDB = maxDB
        self.laeqDB = laeqDB
        self.calibrationOffsetDB = min(AppConstants.maxCalibrationOffsetDB, max(AppConstants.minCalibrationOffsetDB, calibrationOffsetDB))
        self.thresholdDB = min(AppConstants.maxMonitorThresholdDB, max(AppConstants.minMonitorThresholdDB, thresholdDB))
        self.exceedanceCount = max(0, exceedanceCount)
        self.nioshDosePercent = max(0, nioshDosePercent)
        self.oshaDosePercent = max(0, oshaDosePercent)
        self.isDemo = isDemo
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        self.samplePoints = samplePoints
    }

    public var preset: AcousticEnvironmentPreset {
        get { AcousticEnvironmentPreset(rawValue: presetRaw) ?? .custom }
        set { presetRaw = newValue.rawValue }
    }

    public var weighting: FrequencyWeighting {
        get { FrequencyWeighting(rawValue: weightingRaw) ?? .aWeighted }
        set { weightingRaw = newValue.rawValue }
    }

    public var responseSpeed: MeterResponseSpeed {
        get { MeterResponseSpeed(rawValue: responseSpeedRaw) ?? .fast }
        set { responseSpeedRaw = newValue.rawValue }
    }

    public var exposureZone: NoiseExposureZone {
        NoiseExposureZone.from(decibels: laeqDB > 0 ? laeqDB : avgDB)
    }

    public var sortedSamplePoints: [NoiseSamplePoint] {
        samplePoints.sorted {
            if $0.elapsedSeconds != $1.elapsedSeconds {
                return $0.elapsedSeconds < $1.elapsedSeconds
            }
            return $0.timestamp < $1.timestamp
        }
    }

    public var formattedDuration: String {
        let total = max(0, Int(durationSeconds.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%dh %02dm %02ds", hours, minutes, seconds)
        }
        if minutes > 0 {
            return String(format: "%dm %02ds", minutes, seconds)
        }
        return "\(seconds)s"
    }

    public func dosePercent(for standard: DosimeterStandard) -> Double {
        switch standard {
        case .niosh: return nioshDosePercent
        case .osha: return oshaDosePercent
        }
    }

    public func toWidgetSummary() -> WidgetSessionSummary {
        WidgetSessionSummary(
            id: id,
            title: title,
            preset: preset,
            weighting: weighting,
            averageDB: avgDB,
            peakDB: maxDB,
            laeqDB: laeqDB,
            durationSeconds: durationSeconds,
            startedAt: startedAt
        )
    }

    public static func sanitizeTitle(
        _ raw: String,
        fallbackPreset: AcousticEnvironmentPreset = .custom,
        locale: Locale = L10n.activeLocale
    ) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallbackPreset.localizedTitle(locale: locale) : trimmed
    }
}
