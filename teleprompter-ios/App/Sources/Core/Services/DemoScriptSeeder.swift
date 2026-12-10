import Foundation
import SwiftData

public enum DemoScriptSeeder {
    @MainActor
    @discardableResult
    public static func seedIfNeeded(
        into context: ModelContext,
        locale: Locale = L10n.activeLocale,
        forceReset: Bool = false
    ) -> Int {
        if forceReset {
            let existing = (try? context.fetch(FetchDescriptor<TeleprompterScript>())) ?? []
            for script in existing where script.isDemo {
                context.delete(script)
            }
        }

        let current = (try? context.fetch(FetchDescriptor<TeleprompterScript>())) ?? []
        if !forceReset && current.contains(where: \.isDemo) {
            return 0
        }

        let now = Date()
        let specs: [(
            title: String,
            body: String,
            category: ScriptCategory,
            wpm: Double,
            pinned: Bool,
            hoursAgo: Double
        )] = [
            (
                L10n.tr("YouTube Product Launch Intro", locale: locale),
                L10n.tr("Welcome back to the studio. Today we are looking at three workflow upgrades that cut daily video production time in half.\n\n[PAUSE]\n\nFirst, place your script right below the front camera lens so your eye contact stays natural from the very first frame.\n\nSecond, dial your reading pace down to one hundred thirty-five words per minute, or switch on Voice Sync so the prompter waits whenever you pause to emphasize a point.\n\n[SMILE]\n\nLet's jump straight into the real-world test and check every detail on camera.", locale: locale),
                .youtubeVideo,
                135,
                true,
                1.5
            ),
            (
                L10n.tr("30-Second Vertical Reel Hook", locale: locale),
                L10n.tr("Stop memorizing paragraphs before you hit record.\n\nMost creators waste forty minutes on retakes just because their eyes drift down the screen.\n\nDock your text high near the lens, set your margins tight, and deliver every take in one confident shot.", locale: locale),
                .shortReel,
                155,
                false,
                6.0
            ),
            (
                L10n.tr("Founder Investor Update Pitch", locale: locale),
                L10n.tr("Thank you everyone for joining our Q4 milestone review.\n\nOver the past ninety days, we shipped our on-device speech engine, eliminated third-party cloud dependencies, and grew organic creator retention by thirty-eight percent.\n\n[PAUSE]\n\nHere is how those numbers break down across our core product roadmap.", locale: locale),
                .keynotePitch,
                125,
                false,
                22.0
            ),
            (
                L10n.tr("Course Lesson: Lighting & Framing", locale: locale),
                L10n.tr("In module two, we focus on framing your key light at forty-five degrees above your eye line.\n\nKeep background opacity around sixty percent so you can verify focus and headroom while reading smoothly.\n\nWhen you finish your take, export straight to your Photo Library in one tap.", locale: locale),
                .courseLesson,
                130,
                false,
                48.0
            )
        ]

        var inserted = 0
        for spec in specs {
            let timestamp = now.addingTimeInterval(-spec.hoursAgo * 3600.0)
            let script = TeleprompterScript(
                title: spec.title,
                bodyText: spec.body,
                category: spec.category,
                targetWPM: spec.wpm,
                isPinned: spec.pinned,
                isDemo: true,
                createdAt: timestamp,
                updatedAt: timestamp
            )
            context.insert(script)
            inserted += 1
        }

        try? context.save()
        return inserted
    }
}
