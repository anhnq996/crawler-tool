import Foundation
import SwiftData

/// Core blood pressure & pulse reading entity.
/// CloudKit-ready schema: no `@Attribute(.unique)`, all stored properties defaulted or optional.
@Model
public final class BPReading {
    public var id: UUID = UUID()
    public var profileID: UUID = UUID()
    public var systolic: Int = 120
    public var diastolic: Int = 80
    public var pulse: Int? = nil
    public var measuredAt: Date = Date()
    public var armRaw: String = MeasurementArm.left.rawValue
    public var postureRaw: String = MeasurementPosture.seated.rawValue
    public var tagsRaw: [String] = []
    public var medicationNote: String = ""
    public var notes: String = ""
    public var healthKitSampleID: String? = nil
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    public init(
        id: UUID = UUID(),
        profileID: UUID = UUID(),
        systolic: Int,
        diastolic: Int,
        pulse: Int? = nil,
        measuredAt: Date = Date(),
        arm: MeasurementArm = .left,
        posture: MeasurementPosture = .seated,
        tags: [ReadingTag] = [],
        medicationNote: String = "",
        notes: String = "",
        healthKitSampleID: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        let normalized = Self.normalizeVitals(systolic: systolic, diastolic: diastolic, pulse: pulse)
        self.id = id
        self.profileID = profileID
        self.systolic = normalized.systolic
        self.diastolic = normalized.diastolic
        self.pulse = normalized.pulse
        self.measuredAt = measuredAt
        self.armRaw = arm.rawValue
        self.postureRaw = posture.rawValue
        self.tagsRaw = Array(Set(tags.map(\.rawValue))).sorted()
        self.medicationNote = medicationNote.trimmingCharacters(in: .whitespacesAndNewlines)
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        self.healthKitSampleID = healthKitSampleID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    // MARK: - Typed Accessors

    public var arm: MeasurementArm {
        get { MeasurementArm(rawValue: armRaw) ?? .left }
        set {
            armRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var posture: MeasurementPosture {
        get { MeasurementPosture(rawValue: postureRaw) ?? .seated }
        set {
            postureRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var tags: [ReadingTag] {
        get { tagsRaw.compactMap { ReadingTag(rawValue: $0) } }
        set {
            tagsRaw = Array(Set(newValue.map(\.rawValue))).sorted()
            updatedAt = Date()
        }
    }

    // MARK: - Clinical Computed Metrics

    public var category: BPCategory {
        BPCategory.classify(systolic: systolic, diastolic: diastolic)
    }

    /// Pulse Pressure = Systolic - Diastolic (mmHg).
    public var pulsePressure: Int {
        max(0, systolic - diastolic)
    }

    /// Mean Arterial Pressure (MAP) = Diastolic + (Systolic - Diastolic) / 3.
    public var meanArterialPressure: Double {
        Double(diastolic) + Double(systolic - diastolic) / 3.0
    }

    public var isLowBloodPressure: Bool {
        BPCategory.isLowBloodPressure(systolic: systolic, diastolic: diastolic)
    }

    public var formattedReading: String {
        BPFormatting.formatReading(systolic: systolic, diastolic: diastolic)
    }

    public func timeOfDayBucket(calendar: Calendar = .current) -> TimeOfDayBucket {
        TimeOfDayBucket.bucket(for: measuredAt, calendar: calendar)
    }

    // MARK: - Safe Mutation Helpers

    public func updateVitals(systolic: Int, diastolic: Int, pulse: Int?) {
        let normalized = Self.normalizeVitals(systolic: systolic, diastolic: diastolic, pulse: pulse)
        self.systolic = normalized.systolic
        self.diastolic = normalized.diastolic
        self.pulse = normalized.pulse
        self.updatedAt = Date()
    }

    /// Enforces physiological bounds and strict `systolic > diastolic` invariant.
    public static func normalizeVitals(
        systolic: Int,
        diastolic: Int,
        pulse: Int?
    ) -> (systolic: Int, diastolic: Int, pulse: Int?) {
        let clampedSys = BPFormatting.clampSystolic(systolic)
        var clampedDia = BPFormatting.clampDiastolic(diastolic)
        if clampedSys <= clampedDia {
            clampedDia = max(AppConstants.minDiastolic, clampedSys - 10)
        }
        let clampedPulse = pulse.map { BPFormatting.clampPulse($0) }
        return (clampedSys, clampedDia, clampedPulse)
    }
}
