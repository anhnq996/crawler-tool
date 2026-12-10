import Foundation
import SwiftData

public struct TeleprompterScriptBackupDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let title: String
    public let bodyText: String
    public let categoryRaw: String
    public let targetWPM: Double
    public let fontSize: Double
    public let textOpacity: Double
    public let backgroundOpacity: Double
    public let horizontalMargin: Double
    public let focalGuideRatio: Double
    public let showFocalGuide: Bool
    public let mirrorHorizontal: Bool
    public let mirrorVertical: Bool
    public let voiceScrollPreferred: Bool
    public let countdownSeconds: Int
    public let isPinned: Bool
    public let isDemo: Bool
    public let createdAt: Date
    public let updatedAt: Date

    public init(from script: TeleprompterScript) {
        self.id = script.id
        self.title = script.title
        self.bodyText = script.bodyText
        self.categoryRaw = script.categoryRaw
        self.targetWPM = script.targetWPM
        self.fontSize = script.fontSize
        self.textOpacity = script.textOpacity
        self.backgroundOpacity = script.backgroundOpacity
        self.horizontalMargin = script.horizontalMargin
        self.focalGuideRatio = script.focalGuideRatio
        self.showFocalGuide = script.showFocalGuide
        self.mirrorHorizontal = script.mirrorHorizontal
        self.mirrorVertical = script.mirrorVertical
        self.voiceScrollPreferred = script.voiceScrollPreferred
        self.countdownSeconds = script.countdownSeconds
        self.isPinned = script.isPinned
        self.isDemo = script.isDemo
        self.createdAt = script.createdAt
        self.updatedAt = script.updatedAt
    }

    public init(
        id: UUID,
        title: String,
        bodyText: String,
        categoryRaw: String = ScriptCategory.youtubeVideo.rawValue,
        targetWPM: Double = AppConstants.defaultWPM,
        fontSize: Double = AppConstants.defaultFontSize,
        textOpacity: Double = AppConstants.defaultTextOpacity,
        backgroundOpacity: Double = AppConstants.defaultBackgroundOpacity,
        horizontalMargin: Double = AppConstants.defaultHorizontalMargin,
        focalGuideRatio: Double = AppConstants.defaultFocalGuideRatio,
        showFocalGuide: Bool = true,
        mirrorHorizontal: Bool = false,
        mirrorVertical: Bool = false,
        voiceScrollPreferred: Bool = false,
        countdownSeconds: Int = CountdownDurationOption.three.rawValue,
        isPinned: Bool = false,
        isDemo: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.bodyText = bodyText
        self.categoryRaw = categoryRaw
        self.targetWPM = targetWPM
        self.fontSize = fontSize
        self.textOpacity = textOpacity
        self.backgroundOpacity = backgroundOpacity
        self.horizontalMargin = horizontalMargin
        self.focalGuideRatio = focalGuideRatio
        self.showFocalGuide = showFocalGuide
        self.mirrorHorizontal = mirrorHorizontal
        self.mirrorVertical = mirrorVertical
        self.voiceScrollPreferred = voiceScrollPreferred
        self.countdownSeconds = countdownSeconds
        self.isPinned = isPinned
        self.isDemo = isDemo
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct CueLensBackupArchive: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let scriptCount: Int
    public let scripts: [TeleprompterScriptBackupDTO]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        scripts: [TeleprompterScriptBackupDTO]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.scriptCount = scripts.count
        self.scripts = scripts
    }
}

public struct DecodedScriptBackup: Hashable, Sendable {
    public let exportedAt: Date
    public let scripts: [TeleprompterScriptBackupDTO]

    public init(exportedAt: Date, scripts: [TeleprompterScriptBackupDTO]) {
        self.exportedAt = exportedAt
        self.scripts = scripts
    }
}

public enum ScriptBackupError: Error, LocalizedError, Equatable {
    case invalidBackupFormat
    case noScriptsToExport

    public var errorDescription: String? {
        switch self {
        case .invalidBackupFormat:
            return L10n.tr("The selected file is not a valid CueLens JSON script backup.")
        case .noScriptsToExport:
            return L10n.tr("There are no saved scripts available to export.")
        }
    }
}

public enum ScriptBackupService {
    public static func makeJSONData(scripts: [TeleprompterScript]) throws -> Data {
        let sorted = scripts.sorted { $0.updatedAt > $1.updatedAt }
        let dtos = sorted.map(TeleprompterScriptBackupDTO.init(from:))
        let archive = CueLensBackupArchive(scripts: dtos)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    public static func writeJSONFile(scripts: [TeleprompterScript]) throws -> URL {
        guard !scripts.isEmpty else {
            throw ScriptBackupError.noScriptsToExport
        }
        let data = try makeJSONData(scripts: scripts)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("CueLens-Scripts-\(fileDateStamp()).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    public static func writeMarkdownFile(script: TeleprompterScript) throws -> URL {
        let safeName = sanitizedFilename(script.title)
        let content = "# \(script.title)\n\n\(script.bodyText)\n"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(safeName).md")
        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    public static func decodeJSONBackup(_ data: Data) throws -> DecodedScriptBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let archive: CueLensBackupArchive
        if let decodedArchive = try? decoder.decode(CueLensBackupArchive.self, from: data) {
            archive = decodedArchive
        } else if let bareScripts = try? decoder.decode([TeleprompterScriptBackupDTO].self, from: data) {
            archive = CueLensBackupArchive(scripts: bareScripts)
        } else {
            throw ScriptBackupError.invalidBackupFormat
        }

        var seenIDs = Set<UUID>()
        var cleanScripts: [TeleprompterScriptBackupDTO] = []
        cleanScripts.reserveCapacity(archive.scripts.count)

        for raw in archive.scripts {
            guard seenIDs.insert(raw.id).inserted else { continue }
            let trimmedBody = raw.bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedBody.isEmpty else { continue }

            let category = ScriptCategory(rawValue: raw.categoryRaw) ?? .custom
            let cleanTitle = TeleprompterScript.sanitizeTitle(raw.title, fallbackCategory: category)
            let countdown = CountdownDurationOption(rawValue: raw.countdownSeconds)?.rawValue ?? CountdownDurationOption.three.rawValue

            cleanScripts.append(
                TeleprompterScriptBackupDTO(
                    id: raw.id,
                    title: cleanTitle,
                    bodyText: trimmedBody,
                    categoryRaw: category.rawValue,
                    targetWPM: TeleprompterScript.clampWPM(raw.targetWPM),
                    fontSize: TeleprompterScript.clampFontSize(raw.fontSize),
                    textOpacity: TeleprompterScript.clampTextOpacity(raw.textOpacity),
                    backgroundOpacity: TeleprompterScript.clampBackgroundOpacity(raw.backgroundOpacity),
                    horizontalMargin: TeleprompterScript.clampHorizontalMargin(raw.horizontalMargin),
                    focalGuideRatio: TeleprompterScript.clampFocalGuideRatio(raw.focalGuideRatio),
                    showFocalGuide: raw.showFocalGuide,
                    mirrorHorizontal: raw.mirrorHorizontal,
                    mirrorVertical: raw.mirrorVertical,
                    voiceScrollPreferred: raw.voiceScrollPreferred,
                    countdownSeconds: countdown,
                    isPinned: raw.isPinned,
                    isDemo: raw.isDemo,
                    createdAt: raw.createdAt,
                    updatedAt: raw.updatedAt >= raw.createdAt ? raw.updatedAt : raw.createdAt
                )
            )
        }

        return DecodedScriptBackup(exportedAt: archive.exportedAt, scripts: cleanScripts)
    }

    @MainActor
    @discardableResult
    public static func restore(
        _ backup: DecodedScriptBackup,
        into context: ModelContext
    ) -> (scriptsInserted: Int, scriptsSkipped: Int) {
        let existing = (try? context.fetch(FetchDescriptor<TeleprompterScript>())) ?? []
        let existingIDs = Set(existing.map(\.id))

        var inserted = 0
        var skipped = 0

        for dto in backup.scripts {
            if existingIDs.contains(dto.id) {
                skipped += 1
                continue
            }

            let category = ScriptCategory(rawValue: dto.categoryRaw) ?? .custom
            let script = TeleprompterScript(
                id: dto.id,
                title: dto.title,
                bodyText: dto.bodyText,
                category: category,
                targetWPM: dto.targetWPM,
                fontSize: dto.fontSize,
                textOpacity: dto.textOpacity,
                backgroundOpacity: dto.backgroundOpacity,
                horizontalMargin: dto.horizontalMargin,
                focalGuideRatio: dto.focalGuideRatio,
                showFocalGuide: dto.showFocalGuide,
                mirrorHorizontal: dto.mirrorHorizontal,
                mirrorVertical: dto.mirrorVertical,
                voiceScrollPreferred: dto.voiceScrollPreferred,
                countdownSeconds: dto.countdownSeconds,
                isPinned: dto.isPinned,
                isDemo: dto.isDemo,
                createdAt: dto.createdAt,
                updatedAt: dto.updatedAt
            )
            context.insert(script)
            inserted += 1
        }

        try? context.save()
        return (inserted, skipped)
    }

    private static func fileDateStamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter.string(from: Date())
    }

    private static func sanitizedFilename(_ raw: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\?%*|\"<>:")
        let cleaned = raw
            .components(separatedBy: invalid)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "CueLens-Script" : String(cleaned.prefix(48))
    }
}
