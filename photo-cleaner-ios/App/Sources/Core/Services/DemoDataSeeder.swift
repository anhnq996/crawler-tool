import Foundation
import SwiftData

public enum DemoDataSeeder {
    @MainActor
    @discardableResult
    public static func seedIfNeeded(
        into context: ModelContext,
        forceReset: Bool = false,
        locale: Locale = L10n.activeLocale
    ) -> Int {
        if forceReset {
            let existingHistory = (try? context.fetch(FetchDescriptor<CleaningHistoryEntry>())) ?? []
            for entry in existingHistory where entry.isDemo {
                context.delete(entry)
            }
            let existingSessions = (try? context.fetch(FetchDescriptor<ScanSessionRecord>())) ?? []
            for session in existingSessions where session.isDemo {
                context.delete(session)
            }
        }

        let currentHistory = (try? context.fetch(FetchDescriptor<CleaningHistoryEntry>())) ?? []
        var inserted = 0

        if currentHistory.isEmpty {
            let now = Date()
            let sampleEntries: [CleaningHistoryEntry] = [
                CleaningHistoryEntry(
                    cleanedAt: now.addingTimeInterval(-86_400 * 3),
                    category: .exactDuplicates,
                    itemsDeleted: 18,
                    bytesReclaimed: 74_500_000,
                    isDemo: true,
                    notes: L10n.tr("Demo Library cleanup", locale: locale)
                ),
                CleaningHistoryEntry(
                    cleanedAt: now.addingTimeInterval(-86_400 * 1),
                    category: .screenshots,
                    itemsDeleted: 11,
                    bytesReclaimed: 29_800_000,
                    isDemo: true,
                    notes: L10n.tr("Demo Library cleanup", locale: locale)
                )
            ]
            for entry in sampleEntries {
                context.insert(entry)
                inserted += 1
            }
        }

        try? context.save()
        return inserted
    }
}
