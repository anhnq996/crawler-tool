import Foundation
import SwiftData

public struct CleaningHistoryBackupRecord: Codable, Hashable, Sendable {
    public let id: UUID
    public let cleanedAt: Date
    public let category: CleanerCategory
    public let itemsDeleted: Int
    public let bytesReclaimed: Int64
    public let isDemo: Bool
    public let notes: String
}

public struct ScanSessionBackupRecord: Codable, Hashable, Sendable {
    public let id: UUID
    public let scannedAt: Date
    public let totalAssetsScanned: Int
    public let duplicateCount: Int
    public let similarCount: Int
    public let blurryCount: Int
    public let screenshotCount: Int
    public let largeVideoCount: Int
    public let reclaimableBytes: Int64
    public let scanDurationSeconds: Double
    public let isDemo: Bool
}

public struct CleanerBackupArchive: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let historyEntries: [CleaningHistoryBackupRecord]
    public let scanSessions: [ScanSessionBackupRecord]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        historyEntries: [CleaningHistoryBackupRecord],
        scanSessions: [ScanSessionBackupRecord]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.historyEntries = historyEntries
        self.scanSessions = scanSessions
    }
}

public struct DecodedCleanerBackup: Sendable {
    public let historyEntries: [CleaningHistoryBackupRecord]
    public let scanSessions: [ScanSessionBackupRecord]
    public let exportedAt: Date
}

public enum CleanerReportService {
    public static func makeCSVString(
        historyEntries: [CleaningHistoryEntry],
        locale: Locale = L10n.activeLocale
    ) -> String {
        var rows: [String] = [
            "Cleaned At,Category,Items Deleted,Space Reclaimed (MB),Demo Mode,Notes"
        ]

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        for entry in historyEntries {
            let reclaimedMB = String(format: "%.2f", Double(max(0, entry.bytesReclaimed)) / (1024.0 * 1024.0))
            let cols = [
                csvEscape(formatter.string(from: entry.cleanedAt)),
                csvEscape(entry.category.localizedLongTitle(locale: locale)),
                String(max(0, entry.itemsDeleted)),
                reclaimedMB,
                entry.isDemo ? "true" : "false",
                csvEscape(entry.notes)
            ]
            rows.append(cols.joined(separator: ","))
        }

        return rows.joined(separator: "\n")
    }

    public static func makeJSONData(
        historyEntries: [CleaningHistoryEntry],
        scanSessions: [ScanSessionRecord]
    ) throws -> Data {
        let historyRecords = historyEntries.map { entry in
            CleaningHistoryBackupRecord(
                id: entry.id,
                cleanedAt: entry.cleanedAt,
                category: entry.category,
                itemsDeleted: max(0, entry.itemsDeleted),
                bytesReclaimed: max(0, entry.bytesReclaimed),
                isDemo: entry.isDemo,
                notes: entry.notes
            )
        }

        let sessionRecords = scanSessions.map { session in
            ScanSessionBackupRecord(
                id: session.id,
                scannedAt: session.scannedAt,
                totalAssetsScanned: max(0, session.totalAssetsScanned),
                duplicateCount: max(0, session.duplicateCount),
                similarCount: max(0, session.similarCount),
                blurryCount: max(0, session.blurryCount),
                screenshotCount: max(0, session.screenshotCount),
                largeVideoCount: max(0, session.largeVideoCount),
                reclaimableBytes: max(0, session.reclaimableBytes),
                scanDurationSeconds: max(0, session.scanDurationSeconds),
                isDemo: session.isDemo
            )
        }

        let archive = CleanerBackupArchive(
            historyEntries: historyRecords,
            scanSessions: sessionRecords
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    public static func decodeJSONBackup(_ data: Data) throws -> DecodedCleanerBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let archive = try decoder.decode(CleanerBackupArchive.self, from: data)

        var seenHistoryIDs = Set<UUID>()
        var cleanHistory: [CleaningHistoryBackupRecord] = []
        for record in archive.historyEntries {
            guard seenHistoryIDs.insert(record.id).inserted else { continue }
            cleanHistory.append(
                CleaningHistoryBackupRecord(
                    id: record.id,
                    cleanedAt: record.cleanedAt,
                    category: record.category,
                    itemsDeleted: max(0, record.itemsDeleted),
                    bytesReclaimed: max(0, record.bytesReclaimed),
                    isDemo: record.isDemo,
                    notes: CleaningHistoryEntry.sanitizeNotes(record.notes)
                )
            )
        }

        var seenSessionIDs = Set<UUID>()
        var cleanSessions: [ScanSessionBackupRecord] = []
        for record in archive.scanSessions {
            guard seenSessionIDs.insert(record.id).inserted else { continue }
            cleanSessions.append(
                ScanSessionBackupRecord(
                    id: record.id,
                    scannedAt: record.scannedAt,
                    totalAssetsScanned: max(0, record.totalAssetsScanned),
                    duplicateCount: max(0, record.duplicateCount),
                    similarCount: max(0, record.similarCount),
                    blurryCount: max(0, record.blurryCount),
                    screenshotCount: max(0, record.screenshotCount),
                    largeVideoCount: max(0, record.largeVideoCount),
                    reclaimableBytes: max(0, record.reclaimableBytes),
                    scanDurationSeconds: max(0, record.scanDurationSeconds),
                    isDemo: record.isDemo
                )
            )
        }

        return DecodedCleanerBackup(
            historyEntries: cleanHistory,
            scanSessions: cleanSessions,
            exportedAt: archive.exportedAt
        )
    }

    @MainActor
    @discardableResult
    public static func restore(
        _ backup: DecodedCleanerBackup,
        into context: ModelContext
    ) -> (historyInserted: Int, sessionsInserted: Int) {
        let existingHistory = (try? context.fetch(FetchDescriptor<CleaningHistoryEntry>())) ?? []
        let existingSessions = (try? context.fetch(FetchDescriptor<ScanSessionRecord>())) ?? []

        let existingHistoryIDs = Set(existingHistory.map(\.id))
        let existingSessionIDs = Set(existingSessions.map(\.id))

        var historyInserted = 0
        for record in backup.historyEntries where !existingHistoryIDs.contains(record.id) {
            let entry = CleaningHistoryEntry(
                id: record.id,
                cleanedAt: record.cleanedAt,
                category: record.category,
                itemsDeleted: record.itemsDeleted,
                bytesReclaimed: record.bytesReclaimed,
                isDemo: record.isDemo,
                notes: record.notes
            )
            context.insert(entry)
            historyInserted += 1
        }

        var sessionsInserted = 0
        for record in backup.scanSessions where !existingSessionIDs.contains(record.id) {
            let session = ScanSessionRecord(
                id: record.id,
                scannedAt: record.scannedAt,
                totalAssetsScanned: record.totalAssetsScanned,
                duplicateCount: record.duplicateCount,
                similarCount: record.similarCount,
                blurryCount: record.blurryCount,
                screenshotCount: record.screenshotCount,
                largeVideoCount: record.largeVideoCount,
                reclaimableBytes: record.reclaimableBytes,
                scanDurationSeconds: record.scanDurationSeconds,
                isDemo: record.isDemo
            )
            context.insert(session)
            sessionsInserted += 1
        }

        try? context.save()
        return (historyInserted, sessionsInserted)
    }

    public static func writeTemporaryCSV(
        historyEntries: [CleaningHistoryEntry],
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        let csv = makeCSVString(historyEntries: historyEntries, locale: locale)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("CleanRoll-Log-\(Int(Date().timeIntervalSince1970)).csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    public static func writeTemporaryJSON(
        historyEntries: [CleaningHistoryEntry],
        scanSessions: [ScanSessionRecord]
    ) throws -> URL {
        let data = try makeJSONData(historyEntries: historyEntries, scanSessions: scanSessions)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("CleanRoll-Backup-\(Int(Date().timeIntervalSince1970)).json")
        try data.write(to: url, atomically: true)
        return url
    }

    private static func csvEscape(_ raw: String) -> String {
        var sanitized = raw
        let triggers: Set<Character> = ["=", "+", "-", "@", "\t", "\r"]
        let firstNonWhitespace = sanitized.drop(while: { $0 == " " || $0 == "\n" }).first
        if let first = sanitized.first, triggers.contains(first) {
            sanitized = "'" + sanitized
        } else if let trigger = firstNonWhitespace, triggers.contains(trigger) {
            sanitized = "'" + sanitized
        }
        let escaped = sanitized.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }
}
