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
            let existing = (try? context.fetch(FetchDescriptor<CompressionJobRecord>())) ?? []
            for item in existing where item.isDemoSample {
                context.delete(item)
            }
        }

        let currentJobs = (try? context.fetch(FetchDescriptor<CompressionJobRecord>())) ?? []
        if !forceReset && currentJobs.contains(where: \.isDemoSample) {
            return 0
        }

        let now = Date()
        let calendar = Calendar.current

        let samples: [(daysAgo: Int, name: String, preset: CompressionPreset, codec: VideoCodecChoice, res: String, dur: Double, src: Int64, out: Int64)] = [
            (0, L10n.tr("Vacation_4K_Clip.mov", locale: locale), .balancedHEVC, .hevc, "3840×2160", 42.0, 264_500_000, 68_400_000),
            (1, L10n.tr("Gaming_Highlight_60fps.mp4", locale: locale), .discord10MB, .h264, "1280×720", 28.0, 74_200_000, 9_300_000),
            (2, L10n.tr("Family_Birthday.mov", locale: locale), .whatsapp16MB, .h264, "1280×720", 35.0, 96_800_000, 14_900_000),
            (3, L10n.tr("Product_Demo_Walkthrough.mov", locale: locale), .email25MB, .h264, "1920×1080", 54.0, 142_000_000, 22_800_000),
            (4, L10n.tr("Concert_Encore_4K.mov", locale: locale), .customTargetMB, .hevc, "1920×1080", 61.0, 318_000_000, 46_200_000),
            (6, L10n.tr("Beach_Sunset_Reel.mov", locale: locale), .balancedHEVC, .hevc, "1920×1080", 19.0, 88_400_000, 21_700_000)
        ]

        var inserted = 0
        for sample in samples {
            let timestamp = calendar.date(byAdding: .day, value: -sample.daysAgo, to: now) ?? now
            let record = CompressionJobRecord(
                fileName: sample.name,
                preset: sample.preset,
                codec: sample.codec,
                resolutionLabel: sample.res,
                durationSeconds: sample.dur,
                sourceBytes: sample.src,
                outputBytes: sample.out,
                savedToPhotos: true,
                preservedMetadata: true,
                isDemoSample: true,
                createdAt: timestamp
            )
            context.insert(record)
            inserted += 1
        }

        try? context.save()
        return inserted
    }
}
