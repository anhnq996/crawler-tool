import Foundation
import SwiftData

@MainActor
public enum DemoDataSeeder {
    /// Seeds a realistic 12-week-old sample baby ("Maya") with 7 days of feeding, sleep,
    /// diaper, pumping, and multi-month WHO growth measurements for instant evaluation.
    @discardableResult
    public static func seedIfNeeded(
        into context: ModelContext,
        locale: Locale = L10n.activeLocale,
        forceReset: Bool = false
    ) -> Int {
        if forceReset {
            if let babies = try? context.fetch(FetchDescriptor<BabyProfile>()) {
                for baby in babies {
                    context.delete(baby)
                }
                try? context.save()
            }
        } else {
            let existingCount = (try? context.fetchCount(FetchDescriptor<BabyProfile>())) ?? 0
            if existingCount > 0 {
                return 0
            }
        }

        let now = Date()
        let calendar = Calendar.current
        let birthDate = calendar.date(byAdding: .day, value: -92, to: now) ?? now.addingTimeInterval(-92 * 86_400)

        let baby = BabyProfile(
            name: "Maya",
            birthDate: birthDate,
            sex: .girl,
            avatarTheme: .sage,
            isPrimary: true,
            notes: L10n.tr("Sample baby profile for quick evaluation.", locale: locale),
            createdAt: birthDate,
            updatedAt: now
        )
        context.insert(baby)

        var insertedLogs = 0

        // Multi-month WHO Growth curve points (Birth -> 1m -> 2m -> 3m)
        let growthSpecs: [(daysAfterBirth: Int, weightKg: Double, lengthCm: Double, headCm: Double, note: String)] = [
            (0, 3.28, 49.4, 34.0, L10n.tr("Birth checkup", locale: locale)),
            (31, 4.30, 54.0, 36.7, L10n.tr("1-month well visit", locale: locale)),
            (62, 5.28, 57.6, 38.5, L10n.tr("2-month vaccines & growth", locale: locale)),
            (90, 6.02, 60.4, 39.8, L10n.tr("3-month checkup", locale: locale))
        ]
        for spec in growthSpecs {
            let measuredAt = calendar.date(byAdding: .day, value: spec.daysAfterBirth, to: birthDate) ?? now
            let item = GrowthMeasurement(
                babyID: baby.id,
                measuredAt: measuredAt,
                weightKg: spec.weightKg,
                lengthCm: spec.lengthCm,
                headCircumferenceCm: spec.headCm,
                notes: spec.note,
                updatedAt: measuredAt,
                baby: baby
            )
            context.insert(item)
            baby.growthMeasurements.append(item)
            insertedLogs += 1
        }

        // Last 7 days of Feeding, Sleep, Diaper & Pumping logs
        for dayOffset in 0..<7 {
            let dayDate = calendar.date(byAdding: .day, value: -dayOffset, to: now) ?? now
            let dayStart = calendar.startOfDay(for: dayDate)

            if dayOffset == 0 {
                // Today's realistic recent timeline relative to `now`
                let feedTimes: [(hoursAgo: Double, type: FeedingType, leftSec: Int, rightSec: Int, lastSide: BreastSide, bottleML: Double)] = [
                    (1.8, .nursing, 480, 420, .right, 0),
                    (4.9, .bottle, 0, 0, .left, 118.3),
                    (8.0, .nursing, 540, 360, .left, 0),
                    (11.2, .nursing, 420, 480, .right, 0)
                ]
                for spec in feedTimes {
                    let ts = now.addingTimeInterval(-spec.hoursAgo * 3600.0)
                    let feed = FeedingLog(
                        babyID: baby.id,
                        timestamp: ts,
                        endedAt: ts.addingTimeInterval(Double(spec.leftSec + spec.rightSec)),
                        feedingType: spec.type,
                        bottleContent: .breastMilk,
                        leftDurationSeconds: spec.leftSec,
                        rightDurationSeconds: spec.rightSec,
                        lastSide: spec.lastSide,
                        amountML: spec.bottleML,
                        notes: "",
                        updatedAt: ts,
                        baby: baby
                    )
                    context.insert(feed)
                    baby.feedingLogs.append(feed)
                    insertedLogs += 1
                }

                // Last nap ended 58 min ago -> right inside 75-120 min wake window!
                let nap1End = now.addingTimeInterval(-58 * 60.0)
                let nap1Start = nap1End.addingTimeInterval(-52 * 60.0)
                let nap1 = SleepSession(
                    babyID: baby.id,
                    startedAt: nap1Start,
                    endedAt: nap1End,
                    sleepType: .nap,
                    durationSeconds: 3120,
                    baby: baby
                )
                context.insert(nap1)
                baby.sleepSessions.append(nap1)
                insertedLogs += 1

                let nightEnd = nap1Start.addingTimeInterval(-105 * 60.0)
                let nightStart = nightEnd.addingTimeInterval(-8.5 * 3600.0)
                let night = SleepSession(
                    babyID: baby.id,
                    startedAt: nightStart,
                    endedAt: nightEnd,
                    sleepType: .night,
                    durationSeconds: Int(8.5 * 3600.0),
                    baby: baby
                )
                context.insert(night)
                baby.sleepSessions.append(night)
                insertedLogs += 1

                let diaperOffsets: [(Double, DiaperKind)] = [
                    (1.2, .wet),
                    (3.6, .mixed),
                    (6.8, .wet),
                    (9.5, .dirty)
                ]
                for (hrs, kind) in diaperOffsets {
                    let ts = now.addingTimeInterval(-hrs * 3600.0)
                    let diaper = DiaperLog(babyID: baby.id, timestamp: ts, kind: kind, updatedAt: ts, baby: baby)
                    context.insert(diaper)
                    baby.diaperLogs.append(diaper)
                    insertedLogs += 1
                }

                let pumpTs = now.addingTimeInterval(-3.0 * 3600.0)
                let pump = PumpingLog(
                    babyID: baby.id,
                    timestamp: pumpTs,
                    durationSeconds: 900,
                    leftAmountML: 65,
                    rightAmountML: 55,
                    updatedAt: pumpTs,
                    baby: baby
                )
                context.insert(pump)
                baby.pumpingLogs.append(pump)
                insertedLogs += 1
            } else {
                // Prior 6 days for rich Swift Charts 7-day trends
                let feedHours = [7.0, 10.0, 13.0, 16.0, 19.0, 22.0]
                for (idx, hr) in feedHours.enumerated() {
                    let ts = dayStart.addingTimeInterval(hr * 3600.0)
                    let isBottle = idx == 2 || idx == 5
                    let side: BreastSide = idx % 2 == 0 ? .left : .right
                    let feed = FeedingLog(
                        babyID: baby.id,
                        timestamp: ts,
                        endedAt: ts.addingTimeInterval(isBottle ? 600 : 900),
                        feedingType: isBottle ? .bottle : .nursing,
                        bottleContent: idx == 5 ? .formula : .breastMilk,
                        leftDurationSeconds: isBottle ? 0 : 480,
                        rightDurationSeconds: isBottle ? 0 : 420,
                        lastSide: side,
                        amountML: isBottle ? 120 : 0,
                        updatedAt: ts,
                        baby: baby
                    )
                    context.insert(feed)
                    baby.feedingLogs.append(feed)
                    insertedLogs += 1
                }

                let napHours: [(Double, Double, SleepType)] = [
                    (9.0, 1.2, .nap),
                    (12.8, 1.5, .nap),
                    (16.4, 0.9, .nap),
                    (20.5, 9.5, .night)
                ]
                for (startH, durH, sType) in napHours {
                    let st = dayStart.addingTimeInterval(startH * 3600.0)
                    let en = st.addingTimeInterval(durH * 3600.0)
                    let session = SleepSession(
                        babyID: baby.id,
                        startedAt: st,
                        endedAt: en,
                        sleepType: sType,
                        durationSeconds: Int(durH * 3600.0),
                        updatedAt: en,
                        baby: baby
                    )
                    context.insert(session)
                    baby.sleepSessions.append(session)
                    insertedLogs += 1
                }

                let diaperKinds: [(Double, DiaperKind)] = [
                    (7.5, .wet), (10.5, .mixed), (13.5, .wet), (16.5, .dirty), (19.5, .wet), (22.2, .wet)
                ]
                for (hr, kind) in diaperKinds {
                    let ts = dayStart.addingTimeInterval(hr * 3600.0)
                    let diaper = DiaperLog(babyID: baby.id, timestamp: ts, kind: kind, updatedAt: ts, baby: baby)
                    context.insert(diaper)
                    baby.diaperLogs.append(diaper)
                    insertedLogs += 1
                }

                let pumpTs = dayStart.addingTimeInterval(11.0 * 3600.0)
                let pump = PumpingLog(
                    babyID: baby.id,
                    timestamp: pumpTs,
                    durationSeconds: 900,
                    leftAmountML: 60,
                    rightAmountML: 60,
                    updatedAt: pumpTs,
                    baby: baby
                )
                context.insert(pump)
                baby.pumpingLogs.append(pump)
                insertedLogs += 1
            }
        }

        try? context.save()
        return insertedLogs
    }
}
