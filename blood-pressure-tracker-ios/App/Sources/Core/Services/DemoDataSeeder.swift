import Foundation
import SwiftData

public enum DemoDataSeeder {
    /// Guarantees at least one primary profile ("Me") exists in SwiftData.
    @MainActor
    @discardableResult
    public static func ensurePrimaryProfile(
        in context: ModelContext,
        locale: Locale = L10n.activeLocale
    ) -> BPProfile {
        let descriptor = FetchDescriptor<BPProfile>(sortBy: [SortDescriptor(\.createdAt)])
        let profiles = (try? context.fetch(descriptor)) ?? []
        if let primary = profiles.first(where: { $0.isPrimary }) ?? profiles.first {
            return primary
        }

        let profile = BPProfile(
            name: L10n.tr("Me", locale: locale),
            relationshipLabel: L10n.tr("Self", locale: locale),
            avatarSymbol: "person.crop.circle.fill",
            accentColorHex: ProfileAvatarColor.blue.hex,
            targetSystolic: 120,
            targetDiastolic: 80,
            isPrimary: true
        )
        context.insert(profile)
        try? context.save()
        return profile
    }

    /// Seeds realistic morning/evening sample blood pressure readings for onboarding preview or demos.
    /// Returns the exact number of inserted readings (`0` if data already exists and `forceReset == false`).
    @MainActor
    @discardableResult
    public static func seedIfNeeded(
        into context: ModelContext,
        locale: Locale = L10n.activeLocale,
        forceReset: Bool = false
    ) -> Int {
        let existingReadings = (try? context.fetch(FetchDescriptor<BPReading>())) ?? []
        if !forceReset && !existingReadings.isEmpty {
            return 0
        }

        if forceReset {
            for reading in existingReadings {
                context.delete(reading)
            }
        }

        let primaryProfile = ensurePrimaryProfile(in: context, locale: locale)
        let calendar = Calendar.current
        let now = Date()

        func dateOffset(daysAgo: Int, hour: Int, minute: Int) -> Date {
            let base = calendar.date(byAdding: .day, value: -daysAgo, to: now) ?? now
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: base) ?? base
        }

        struct SampleEntry {
            let daysAgo: Int
            let hour: Int
            let minute: Int
            let sys: Int
            let dia: Int
            let pulse: Int
            let arm: MeasurementArm
            let posture: MeasurementPosture
            let tags: [ReadingTag]
            let medNote: String
            let note: String
        }

        let samples: [SampleEntry] = [
            SampleEntry(daysAgo: 0, hour: 7, minute: 50, sys: 118, dia: 76, pulse: 66, arm: .left, posture: .seated, tags: [.morning, .rested], medNote: "Lisinopril 10mg", note: "Calm morning reading before coffee."),
            SampleEntry(daysAgo: 1, hour: 20, minute: 15, sys: 121, dia: 78, pulse: 69, arm: .left, posture: .seated, tags: [.evening, .rested], medNote: "", note: "After dinner walk."),
            SampleEntry(daysAgo: 1, hour: 8, minute: 5, sys: 122, dia: 79, pulse: 68, arm: .left, posture: .seated, tags: [.morning, .beforeMedication], medNote: "Lisinopril 10mg", note: ""),
            SampleEntry(daysAgo: 2, hour: 19, minute: 45, sys: 119, dia: 75, pulse: 64, arm: .left, posture: .seated, tags: [.evening, .afterMedication], medNote: "", note: ""),
            SampleEntry(daysAgo: 2, hour: 7, minute: 40, sys: 124, dia: 79, pulse: 70, arm: .left, posture: .seated, tags: [.morning], medNote: "Lisinopril 10mg", note: "Slept well."),
            SampleEntry(daysAgo: 3, hour: 20, minute: 30, sys: 126, dia: 81, pulse: 72, arm: .left, posture: .seated, tags: [.evening, .stressed], medNote: "", note: "Long work day."),
            SampleEntry(daysAgo: 4, hour: 8, minute: 10, sys: 123, dia: 78, pulse: 67, arm: .left, posture: .seated, tags: [.morning, .rested], medNote: "Lisinopril 10mg", note: ""),
            SampleEntry(daysAgo: 5, hour: 20, minute: 0, sys: 128, dia: 82, pulse: 71, arm: .left, posture: .seated, tags: [.evening], medNote: "", note: "Salty takeout meal."),
            SampleEntry(daysAgo: 6, hour: 7, minute: 55, sys: 125, dia: 79, pulse: 69, arm: .left, posture: .seated, tags: [.morning, .afterCoffee], medNote: "Lisinopril 10mg", note: "Had espresso 30 min prior."),
            SampleEntry(daysAgo: 8, hour: 20, minute: 10, sys: 131, dia: 84, pulse: 74, arm: .left, posture: .seated, tags: [.evening], medNote: "", note: ""),
            SampleEntry(daysAgo: 9, hour: 8, minute: 20, sys: 132, dia: 85, pulse: 73, arm: .left, posture: .seated, tags: [.morning, .beforeMedication], medNote: "Lisinopril 10mg", note: ""),
            SampleEntry(daysAgo: 11, hour: 19, minute: 50, sys: 129, dia: 83, pulse: 72, arm: .right, posture: .seated, tags: [.evening, .afterExercise], medNote: "", note: "30 min brisk walk."),
            SampleEntry(daysAgo: 13, hour: 8, minute: 0, sys: 135, dia: 86, pulse: 75, arm: .left, posture: .seated, tags: [.morning], medNote: "Lisinopril 10mg", note: ""),
            SampleEntry(daysAgo: 15, hour: 20, minute: 25, sys: 134, dia: 85, pulse: 74, arm: .left, posture: .seated, tags: [.evening], medNote: "", note: "Started reducing sodium."),
            SampleEntry(daysAgo: 18, hour: 8, minute: 15, sys: 138, dia: 88, pulse: 76, arm: .left, posture: .seated, tags: [.morning, .stressed], medNote: "Lisinopril 10mg", note: "Before doctor check-in."),
            SampleEntry(daysAgo: 21, hour: 20, minute: 5, sys: 141, dia: 91, pulse: 78, arm: .left, posture: .seated, tags: [.evening], medNote: "", note: "Baseline reading before lifestyle changes.")
        ]

        for entry in samples {
            let measured = dateOffset(daysAgo: entry.daysAgo, hour: entry.hour, minute: entry.minute)
            let reading = BPReading(
                profileID: primaryProfile.id,
                systolic: entry.sys,
                diastolic: entry.dia,
                pulse: entry.pulse,
                measuredAt: measured,
                arm: entry.arm,
                posture: entry.posture,
                tags: entry.tags,
                medicationNote: entry.medNote,
                notes: entry.note,
                createdAt: measured,
                updatedAt: measured
            )
            context.insert(reading)
        }

        try? context.save()
        return samples.count
    }
}
