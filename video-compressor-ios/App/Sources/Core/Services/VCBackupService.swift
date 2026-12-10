import Foundation
import SwiftData

public struct CompressionJobBackupRecord: Codable, Hashable, Sendable {
    public let id: UUID
    public let fileName: String
    public let preset: CompressionPreset
    public let codec: VideoCodecChoice
    public let resolutionLabel: String
    public let durationSeconds: Double
    public let sourceBytes: Int64
    public let outputBytes: Int64
    public let savedToPhotos: Bool
    public let preservedMetadata: Bool
    public let isDemoSample: Bool
    public let createdAt: Date

    public init(
        id: UUID,
        fileName: String,
        preset: CompressionPreset,
        codec: VideoCodecChoice,
        resolutionLabel: String,
        durationSeconds: Double,
        sourceBytes: Int64,
        outputBytes: Int64,
        savedToPhotos: Bool,
        preservedMetadata: Bool,
        isDemoSample: Bool,
        createdAt: Date
    ) {
        self.id = id
        self.fileName = fileName
        self.preset = preset
        self.codec = codec
        self.resolutionLabel = resolutionLabel
        self.durationSeconds = durationSeconds
        self.sourceBytes = sourceBytes
        self.outputBytes = outputBytes
        self.savedToPhotos = savedToPhotos
        self.preservedMetadata = preservedMetadata
        self.isDemoSample = isDemoSample
        self.createdAt = createdAt
    }
}

public struct VCBackupArchive: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let jobs: [CompressionJobBackupRecord]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        jobs: [CompressionJobBackupRecord]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.jobs = jobs
    }
}

public struct DecodedVCBackup: Sendable {
    public let jobs: [CompressionJobBackupRecord]
    public let exportedAt: Date
}

public enum VCBackupService {
    public static func makeCSVString(jobs: [CompressionJobRecord], locale: Locale = L10n.activeLocale) -> String {
        var rows: [String] = [
            "File Name,Preset,Codec,Resolution,Duration (s),Source Bytes,Output Bytes,Saved Bytes,Savings %,Metadata Preserved,Saved To Photos,Demo Sample,Created At"
        ]

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        for job in jobs {
            let cols = [
                csvEscape(job.fileName),
                csvEscape(job.preset.localizedTitle(locale: locale)),
                csvEscape(job.codec.shortName),
                csvEscape(job.resolutionLabel),
                String(format: "%.1f", job.durationSeconds),
                String(job.sourceBytes),
                String(job.outputBytes),
                String(job.savedBytes),
                String(format: "%.1f", job.savingsPercent),
                job.preservedMetadata ? "true" : "false",
                job.savedToPhotos ? "true" : "false",
                job.isDemoSample ? "true" : "false",
                csvEscape(formatter.string(from: job.createdAt))
            ]
            rows.append(cols.joined(separator: ","))
        }

        return rows.joined(separator: "\n")
    }

    public static func makeJSONData(jobs: [CompressionJobRecord]) throws -> Data {
        let records = jobs.map { job in
            CompressionJobBackupRecord(
                id: job.id,
                fileName: job.fileName,
                preset: job.preset,
                codec: job.codec,
                resolutionLabel: job.resolutionLabel,
                durationSeconds: job.durationSeconds,
                sourceBytes: job.sourceBytes,
                outputBytes: job.outputBytes,
                savedToPhotos: job.savedToPhotos,
                preservedMetadata: job.preservedMetadata,
                isDemoSample: job.isDemoSample,
                createdAt: job.createdAt
            )
        }

        let archive = VCBackupArchive(jobs: records)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    public static func decodeJSONBackup(_ data: Data) throws -> DecodedVCBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let archive = try decoder.decode(VCBackupArchive.self, from: data)

        var seenIDs = Set<UUID>()
        var cleanJobs: [CompressionJobBackupRecord] = []
        for record in archive.jobs {
            guard seenIDs.insert(record.id).inserted else { continue }
            cleanJobs.append(
                CompressionJobBackupRecord(
                    id: record.id,
                    fileName: CompressionJobRecord.sanitizeFileName(record.fileName),
                    preset: record.preset,
                    codec: record.codec,
                    resolutionLabel: record.resolutionLabel.trimmingCharacters(in: .whitespacesAndNewlines),
                    durationSeconds: max(0, record.durationSeconds),
                    sourceBytes: max(0, record.sourceBytes),
                    outputBytes: max(0, record.outputBytes),
                    savedToPhotos: record.savedToPhotos,
                    preservedMetadata: record.preservedMetadata,
                    isDemoSample: record.isDemoSample,
                    createdAt: record.createdAt
                )
            )
        }

        return DecodedVCBackup(jobs: cleanJobs, exportedAt: archive.exportedAt)
    }

    @MainActor
    @discardableResult
    public static func restore(
        _ backup: DecodedVCBackup,
        into context: ModelContext
    ) -> Int {
        let existingJobs = (try? context.fetch(FetchDescriptor<CompressionJobRecord>())) ?? []
        let existingIDs = Set(existingJobs.map(\.id))

        var inserted = 0
        for record in backup.jobs where !existingIDs.contains(record.id) {
            let job = CompressionJobRecord(
                id: record.id,
                fileName: record.fileName,
                preset: record.preset,
                codec: record.codec,
                resolutionLabel: record.resolutionLabel,
                durationSeconds: record.durationSeconds,
                sourceBytes: record.sourceBytes,
                outputBytes: record.outputBytes,
                savedToPhotos: record.savedToPhotos,
                preservedMetadata: record.preservedMetadata,
                isDemoSample: record.isDemoSample,
                createdAt: record.createdAt
            )
            context.insert(job)
            inserted += 1
        }

        try? context.save()
        return inserted
    }

    public static func writeTemporaryCSV(jobs: [CompressionJobRecord], locale: Locale = L10n.activeLocale) throws -> URL {
        let csv = makeCSVString(jobs: jobs, locale: locale)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClipSlim-History-\(UUID().uuidString.prefix(8)).csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    public static func writeTemporaryJSON(jobs: [CompressionJobRecord]) throws -> URL {
        let data = try makeJSONData(jobs: jobs)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ClipSlim-Backup-\(UUID().uuidString.prefix(8)).json")
        try data.write(to: url, atomically: true)
        return url
    }

    static func csvEscape(_ raw: String) -> String {
        var sanitized = raw
        if let first = sanitized.first, ["=", "+", "-", "@", "\t", "\r"].contains(String(first)) {
            sanitized = "'" + sanitized
        }
        let escaped = sanitized.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }
}
