import Foundation
import SwiftData

public struct SavedSoundMixBackupDTO: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let title: String
    public let subtitle: String
    public let categoryRaw: String
    public let masterVolume: Double
    public let defaultTimerMinutes: Int
    public let fadeOutSeconds: Double
    public let layers: [SoundLayerConfig]
    public let isBuiltInPreset: Bool
    public let isFavorite: Bool
    public let isProOnly: Bool
    public let createdAt: Date
    public let updatedAt: Date
    public let lastPlayedAt: Date?

    public init(
        id: UUID,
        title: String,
        subtitle: String,
        categoryRaw: String,
        masterVolume: Double,
        defaultTimerMinutes: Int,
        fadeOutSeconds: Double,
        layers: [SoundLayerConfig],
        isBuiltInPreset: Bool,
        isFavorite: Bool,
        isProOnly: Bool,
        createdAt: Date,
        updatedAt: Date,
        lastPlayedAt: Date?
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.categoryRaw = categoryRaw
        self.masterVolume = masterVolume
        self.defaultTimerMinutes = defaultTimerMinutes
        self.fadeOutSeconds = fadeOutSeconds
        self.layers = layers
        self.isBuiltInPreset = isBuiltInPreset
        self.isFavorite = isFavorite
        self.isProOnly = isProOnly
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.lastPlayedAt = lastPlayedAt
    }

    public init(from mix: SavedSoundMix) {
        self.init(
            id: mix.id,
            title: mix.title,
            subtitle: mix.subtitle,
            categoryRaw: mix.categoryRaw,
            masterVolume: mix.masterVolume,
            defaultTimerMinutes: mix.defaultTimerMinutes,
            fadeOutSeconds: mix.fadeOutSeconds,
            layers: mix.layers,
            isBuiltInPreset: mix.isBuiltInPreset,
            isFavorite: mix.isFavorite,
            isProOnly: mix.isProOnly,
            createdAt: mix.createdAt,
            updatedAt: mix.updatedAt,
            lastPlayedAt: mix.lastPlayedAt
        )
    }
}

public struct SleepTimerSessionBackupDTO: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let mixID: UUID?
    public let mixTitle: String
    public let categoryRaw: String
    public let layerCount: Int
    public let layerSummary: String
    public let startedAt: Date
    public let endedAt: Date
    public let plannedDurationSeconds: Double
    public let actualDurationSeconds: Double
    public let fadeOutSeconds: Double
    public let completedNaturally: Bool
    public let isDemo: Bool
    public let notes: String

    public init(
        id: UUID,
        mixID: UUID?,
        mixTitle: String,
        categoryRaw: String,
        layerCount: Int,
        layerSummary: String,
        startedAt: Date,
        endedAt: Date,
        plannedDurationSeconds: Double,
        actualDurationSeconds: Double,
        fadeOutSeconds: Double,
        completedNaturally: Bool,
        isDemo: Bool,
        notes: String
    ) {
        self.id = id
        self.mixID = mixID
        self.mixTitle = mixTitle
        self.categoryRaw = categoryRaw
        self.layerCount = layerCount
        self.layerSummary = layerSummary
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.plannedDurationSeconds = plannedDurationSeconds
        self.actualDurationSeconds = actualDurationSeconds
        self.fadeOutSeconds = fadeOutSeconds
        self.completedNaturally = completedNaturally
        self.isDemo = isDemo
        self.notes = notes
    }

    public init(from session: SleepTimerSession) {
        self.init(
            id: session.id,
            mixID: session.mixID,
            mixTitle: session.mixTitle,
            categoryRaw: session.categoryRaw,
            layerCount: session.layerCount,
            layerSummary: session.layerSummary,
            startedAt: session.startedAt,
            endedAt: session.endedAt,
            plannedDurationSeconds: session.plannedDurationSeconds,
            actualDurationSeconds: session.actualDurationSeconds,
            fadeOutSeconds: session.fadeOutSeconds,
            completedNaturally: session.completedNaturally,
            isDemo: session.isDemo,
            notes: session.notes
        )
    }
}

public struct HushDriftBackupArchive: Codable, Hashable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let mixCount: Int
    public let sessionCount: Int
    public let mixes: [SavedSoundMixBackupDTO]
    public let sleepSessions: [SleepTimerSessionBackupDTO]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        mixes: [SavedSoundMixBackupDTO],
        sleepSessions: [SleepTimerSessionBackupDTO]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.mixCount = mixes.count
        self.sessionCount = sleepSessions.count
        self.mixes = mixes
        self.sleepSessions = sleepSessions
    }
}

public struct DecodedSoundBackup: Hashable, Sendable {
    public let exportedAt: Date
    public let mixes: [SavedSoundMixBackupDTO]
    public let sleepSessions: [SleepTimerSessionBackupDTO]

    public init(
        exportedAt: Date,
        mixes: [SavedSoundMixBackupDTO],
        sleepSessions: [SleepTimerSessionBackupDTO]
    ) {
        self.exportedAt = exportedAt
        self.mixes = mixes
        self.sleepSessions = sleepSessions
    }
}

public enum SoundBackupError: Error, LocalizedError {
    case invalidBackupFormat
    case nothingToExport

    public var errorDescription: String? {
        switch self {
        case .invalidBackupFormat:
            return L10n.tr("The selected file is not a valid HushDrift JSON backup.")
        case .nothingToExport:
            return L10n.tr("There are no saved mixes or sleep sessions available to export.")
        }
    }
}

public enum SoundBackupService {
    /// Always instantiate per call so zero mutable formatter state is shared across threads.
    private static func makeISOFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }

    // MARK: - CSV Export (RFC-4180 + Formula Injection Protection)

    public static func makeSleepLogCSVString(
        sessions: [SleepTimerSession],
        locale: Locale = L10n.activeLocale
    ) -> String {
        let formatter = makeISOFormatter()
        let sorted = sessions.sorted { $0.startedAt > $1.startedAt }

        let headers = [
            "ID",
            "Started At",
            "Ended At",
            "Mix Title",
            "Category",
            "Layers",
            "Layer Summary",
            "Planned (s)",
            "Actual (s)",
            "Fade Out (s)",
            "Completed Naturally",
            "Notes"
        ]

        var rows: [String] = [headers.joined(separator: ",")]
        rows.reserveCapacity(sorted.count + 1)

        for session in sorted {
            let fields: [(value: String, isText: Bool)] = [
                (session.id.uuidString, false),
                (formatter.string(from: session.startedAt), false),
                (formatter.string(from: session.endedAt), false),
                (session.mixTitle, true),
                (session.category.localizedTitle(locale: locale), true),
                ("\(session.layerCount)", false),
                (session.layerSummary, true),
                (String(format: "%.0f", session.plannedDurationSeconds), false),
                (String(format: "%.0f", session.actualDurationSeconds), false),
                (String(format: "%.0f", session.fadeOutSeconds), false),
                (session.completedNaturally ? "true" : "false", false),
                (session.notes, true)
            ]

            let row = fields
                .map { csvEscape($0.value, guardFormula: $0.isText) }
                .joined(separator: ",")
            rows.append(row)
        }

        return rows.joined(separator: "\n")
    }

    public static func writeSleepLogCSVFile(
        sessions: [SleepTimerSession],
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        guard !sessions.isEmpty else {
            throw SoundBackupError.nothingToExport
        }
        let csv = makeSleepLogCSVString(sessions: sessions, locale: locale)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("HushDrift-SleepLog-\(fileDateStamp()).csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: - Lossless JSON Backup & UUID-Deduplicated Restore

    public static func makeJSONData(
        mixes: [SavedSoundMix],
        sleepSessions: [SleepTimerSession]
    ) throws -> Data {
        let sortedMixes = mixes.sorted { $0.createdAt > $1.createdAt }
        let sortedSessions = sleepSessions.sorted { $0.startedAt > $1.startedAt }

        let archive = HushDriftBackupArchive(
            mixes: sortedMixes.map(SavedSoundMixBackupDTO.init(from:)),
            sleepSessions: sortedSessions.map(SleepTimerSessionBackupDTO.init(from:))
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    public static func writeJSONFile(
        mixes: [SavedSoundMix],
        sleepSessions: [SleepTimerSession]
    ) throws -> URL {
        guard !mixes.isEmpty || !sleepSessions.isEmpty else {
            throw SoundBackupError.nothingToExport
        }
        let data = try makeJSONData(mixes: mixes, sleepSessions: sleepSessions)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("HushDrift-Backup-\(fileDateStamp()).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    public static func decodeJSONBackup(_ data: Data) throws -> DecodedSoundBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        guard let archive = try? decoder.decode(HushDriftBackupArchive.self, from: data) else {
            throw SoundBackupError.invalidBackupFormat
        }

        var seenMixIDs = Set<UUID>()
        var cleanMixes: [SavedSoundMixBackupDTO] = []
        for raw in archive.mixes {
            guard seenMixIDs.insert(raw.id).inserted else { continue }
            guard raw.masterVolume.isFinite, raw.fadeOutSeconds.isFinite else { continue }

            let category = PresetCategory(rawValue: raw.categoryRaw) ?? .custom
            let cleanTitle = SavedSoundMix.sanitizeTitle(raw.title, fallbackCategory: category)
            let sanitizedLayers = Array(raw.layers.prefix(AppConstants.proMaxActiveLayers)).map { layer in
                SoundLayerConfig(
                    id: layer.id,
                    soundType: layer.soundType,
                    volume: layer.volume.isFinite ? layer.volume : layer.soundType.defaultVolume,
                    isMuted: layer.isMuted,
                    lowGainDB: layer.lowGainDB.isFinite ? layer.lowGainDB : 0.0,
                    midGainDB: layer.midGainDB.isFinite ? layer.midGainDB : 0.0,
                    highGainDB: layer.highGainDB.isFinite ? layer.highGainDB : 0.0
                )
            }
            let safeLayers = sanitizedLayers.isEmpty ? [SoundLayerConfig(soundType: .pinkNoise)] : sanitizedLayers

            cleanMixes.append(
                SavedSoundMixBackupDTO(
                    id: raw.id,
                    title: cleanTitle,
                    subtitle: raw.subtitle.trimmingCharacters(in: .whitespacesAndNewlines),
                    categoryRaw: category.rawValue,
                    masterVolume: min(1.0, max(0.0, raw.masterVolume)),
                    defaultTimerMinutes: max(0, min(AppConstants.maxCustomTimerMinutes, raw.defaultTimerMinutes)),
                    fadeOutSeconds: min(AppConstants.maxFadeOutSeconds, max(AppConstants.minFadeOutSeconds, raw.fadeOutSeconds)),
                    layers: safeLayers,
                    isBuiltInPreset: raw.isBuiltInPreset,
                    isFavorite: raw.isFavorite,
                    isProOnly: raw.isProOnly,
                    createdAt: raw.createdAt,
                    updatedAt: raw.updatedAt,
                    lastPlayedAt: raw.lastPlayedAt
                )
            )
        }

        var seenSessionIDs = Set<UUID>()
        var cleanSessions: [SleepTimerSessionBackupDTO] = []
        for raw in archive.sleepSessions {
            guard seenSessionIDs.insert(raw.id).inserted else { continue }
            guard raw.plannedDurationSeconds.isFinite,
                  raw.actualDurationSeconds.isFinite,
                  raw.fadeOutSeconds.isFinite else {
                continue
            }

            let category = PresetCategory(rawValue: raw.categoryRaw) ?? .sleep
            let cleanTitle = raw.mixTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            cleanSessions.append(
                SleepTimerSessionBackupDTO(
                    id: raw.id,
                    mixID: raw.mixID,
                    mixTitle: cleanTitle.isEmpty ? category.localizedTitle() : cleanTitle,
                    categoryRaw: category.rawValue,
                    layerCount: max(1, min(AppConstants.proMaxActiveLayers, raw.layerCount)),
                    layerSummary: raw.layerSummary.trimmingCharacters(in: .whitespacesAndNewlines),
                    startedAt: raw.startedAt,
                    endedAt: raw.endedAt >= raw.startedAt ? raw.endedAt : raw.startedAt,
                    plannedDurationSeconds: max(0, raw.plannedDurationSeconds),
                    actualDurationSeconds: max(0, raw.actualDurationSeconds),
                    fadeOutSeconds: min(AppConstants.maxFadeOutSeconds, max(0, raw.fadeOutSeconds)),
                    completedNaturally: raw.completedNaturally,
                    isDemo: raw.isDemo,
                    notes: raw.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            )
        }

        return DecodedSoundBackup(
            exportedAt: archive.exportedAt,
            mixes: cleanMixes,
            sleepSessions: cleanSessions
        )
    }

    @MainActor
    @discardableResult
    public static func restore(
        _ backup: DecodedSoundBackup,
        into context: ModelContext
    ) -> (mixesInserted: Int, sessionsInserted: Int) {
        let existingMixes = (try? context.fetch(FetchDescriptor<SavedSoundMix>())) ?? []
        let existingMixIDs = Set(existingMixes.map(\.id))

        let existingSessions = (try? context.fetch(FetchDescriptor<SleepTimerSession>())) ?? []
        let existingSessionIDs = Set(existingSessions.map(\.id))

        var mixesInserted = 0
        for dto in backup.mixes where !existingMixIDs.contains(dto.id) {
            let category = PresetCategory(rawValue: dto.categoryRaw) ?? .custom
            let mix = SavedSoundMix(
                id: dto.id,
                title: dto.title,
                subtitle: dto.subtitle,
                category: category,
                masterVolume: dto.masterVolume,
                defaultTimerMinutes: dto.defaultTimerMinutes,
                fadeOutSeconds: dto.fadeOutSeconds,
                layers: dto.layers,
                isBuiltInPreset: dto.isBuiltInPreset,
                isFavorite: dto.isFavorite,
                isProOnly: dto.isProOnly,
                createdAt: dto.createdAt,
                updatedAt: dto.updatedAt,
                lastPlayedAt: dto.lastPlayedAt
            )
            context.insert(mix)
            mixesInserted += 1
        }

        var sessionsInserted = 0
        for dto in backup.sleepSessions where !existingSessionIDs.contains(dto.id) {
            let category = PresetCategory(rawValue: dto.categoryRaw) ?? .sleep
            let session = SleepTimerSession(
                id: dto.id,
                mixID: dto.mixID,
                mixTitle: dto.mixTitle,
                category: category,
                layerCount: dto.layerCount,
                layerSummary: dto.layerSummary,
                startedAt: dto.startedAt,
                endedAt: dto.endedAt,
                plannedDurationSeconds: dto.plannedDurationSeconds,
                actualDurationSeconds: dto.actualDurationSeconds,
                fadeOutSeconds: dto.fadeOutSeconds,
                completedNaturally: dto.completedNaturally,
                isDemo: dto.isDemo,
                notes: dto.notes
            )
            context.insert(session)
            sessionsInserted += 1
        }

        if mixesInserted > 0 || sessionsInserted > 0 {
            try? context.save()
        }
        return (mixesInserted, sessionsInserted)
    }

    // MARK: - Helpers

    private static func csvEscape(_ raw: String, guardFormula: Bool) -> String {
        var sanitized = raw
        if guardFormula {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let dangerousPrefixes: Set<Character> = ["=", "+", "-", "@", "\t", "\r"]
            if let first = raw.first, dangerousPrefixes.contains(first) {
                sanitized = "'\(raw)"
            } else if let firstTrimmed = trimmed.first, dangerousPrefixes.contains(firstTrimmed) {
                sanitized = "'\(raw)"
            }
        }
        let needsQuotes = sanitized.contains(",") || sanitized.contains("\"") || sanitized.contains("\n") || sanitized.contains("\r")
        if needsQuotes {
            let escaped = sanitized.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return sanitized
    }

    private static func fileDateStamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }
}
