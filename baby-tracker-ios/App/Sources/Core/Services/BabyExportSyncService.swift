import Foundation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Partner Sync Pack (.cribnote) & Backup DTOs

public struct FeedingSyncDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let babyID: UUID
    public let timestamp: Date
    public let endedAt: Date?
    public let feedingTypeRaw: String
    public let bottleContentRaw: String
    public let leftDurationSeconds: Int
    public let rightDurationSeconds: Int
    public let lastSideRaw: String
    public let amountML: Double
    public let solidFoodName: String
    public let notes: String
    public let updatedAt: Date

    public init(from log: FeedingLog) {
        self.id = log.id
        self.babyID = log.babyID
        self.timestamp = log.timestamp
        self.endedAt = log.endedAt
        self.feedingTypeRaw = log.feedingTypeRaw
        self.bottleContentRaw = log.bottleContentRaw
        self.leftDurationSeconds = log.leftDurationSeconds
        self.rightDurationSeconds = log.rightDurationSeconds
        self.lastSideRaw = log.lastSideRaw
        self.amountML = log.amountML
        self.solidFoodName = log.solidFoodName
        self.notes = log.notes
        self.updatedAt = log.updatedAt
    }

    public init(
        id: UUID,
        babyID: UUID,
        timestamp: Date,
        endedAt: Date? = nil,
        feedingTypeRaw: String,
        bottleContentRaw: String = BottleContentType.breastMilk.rawValue,
        leftDurationSeconds: Int = 0,
        rightDurationSeconds: Int = 0,
        lastSideRaw: String = BreastSide.left.rawValue,
        amountML: Double = 0,
        solidFoodName: String = "",
        notes: String = "",
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.babyID = babyID
        self.timestamp = timestamp
        self.endedAt = endedAt
        self.feedingTypeRaw = feedingTypeRaw
        self.bottleContentRaw = bottleContentRaw
        self.leftDurationSeconds = leftDurationSeconds
        self.rightDurationSeconds = rightDurationSeconds
        self.lastSideRaw = lastSideRaw
        self.amountML = amountML
        self.solidFoodName = solidFoodName
        self.notes = notes
        self.updatedAt = updatedAt
    }
}

public struct SleepSyncDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let babyID: UUID
    public let startedAt: Date
    public let endedAt: Date
    public let sleepTypeRaw: String
    public let durationSeconds: Int
    public let notes: String
    public let updatedAt: Date

    public init(from session: SleepSession) {
        self.id = session.id
        self.babyID = session.babyID
        self.startedAt = session.startedAt
        self.endedAt = session.endedAt
        self.sleepTypeRaw = session.sleepTypeRaw
        self.durationSeconds = session.durationSeconds
        self.notes = session.notes
        self.updatedAt = session.updatedAt
    }

    public init(
        id: UUID,
        babyID: UUID,
        startedAt: Date,
        endedAt: Date,
        sleepTypeRaw: String,
        durationSeconds: Int,
        notes: String = "",
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.babyID = babyID
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.sleepTypeRaw = sleepTypeRaw
        self.durationSeconds = durationSeconds
        self.notes = notes
        self.updatedAt = updatedAt
    }
}

public struct DiaperSyncDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let babyID: UUID
    public let timestamp: Date
    public let kindRaw: String
    public let notes: String
    public let updatedAt: Date

    public init(from log: DiaperLog) {
        self.id = log.id
        self.babyID = log.babyID
        self.timestamp = log.timestamp
        self.kindRaw = log.kindRaw
        self.notes = log.notes
        self.updatedAt = log.updatedAt
    }

    public init(
        id: UUID,
        babyID: UUID,
        timestamp: Date,
        kindRaw: String,
        notes: String = "",
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.babyID = babyID
        self.timestamp = timestamp
        self.kindRaw = kindRaw
        self.notes = notes
        self.updatedAt = updatedAt
    }
}

public struct PumpingSyncDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let babyID: UUID
    public let timestamp: Date
    public let durationSeconds: Int
    public let leftAmountML: Double
    public let rightAmountML: Double
    public let notes: String
    public let updatedAt: Date

    public init(from log: PumpingLog) {
        self.id = log.id
        self.babyID = log.babyID
        self.timestamp = log.timestamp
        self.durationSeconds = log.durationSeconds
        self.leftAmountML = log.leftAmountML
        self.rightAmountML = log.rightAmountML
        self.notes = log.notes
        self.updatedAt = log.updatedAt
    }

    public init(
        id: UUID,
        babyID: UUID,
        timestamp: Date,
        durationSeconds: Int,
        leftAmountML: Double,
        rightAmountML: Double,
        notes: String = "",
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.babyID = babyID
        self.timestamp = timestamp
        self.durationSeconds = durationSeconds
        self.leftAmountML = leftAmountML
        self.rightAmountML = rightAmountML
        self.notes = notes
        self.updatedAt = updatedAt
    }
}

public struct GrowthSyncDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let babyID: UUID
    public let measuredAt: Date
    public let weightKg: Double?
    public let lengthCm: Double?
    public let headCircumferenceCm: Double?
    public let notes: String
    public let updatedAt: Date

    public init(from item: GrowthMeasurement) {
        self.id = item.id
        self.babyID = item.babyID
        self.measuredAt = item.measuredAt
        self.weightKg = item.weightKg
        self.lengthCm = item.lengthCm
        self.headCircumferenceCm = item.headCircumferenceCm
        self.notes = item.notes
        self.updatedAt = item.updatedAt
    }

    public init(
        id: UUID,
        babyID: UUID,
        measuredAt: Date,
        weightKg: Double? = nil,
        lengthCm: Double? = nil,
        headCircumferenceCm: Double? = nil,
        notes: String = "",
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.babyID = babyID
        self.measuredAt = measuredAt
        self.weightKg = weightKg
        self.lengthCm = lengthCm
        self.headCircumferenceCm = headCircumferenceCm
        self.notes = notes
        self.updatedAt = updatedAt
    }
}

public struct BabyProfileSyncDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let birthDate: Date
    public let sexRaw: String
    public let avatarThemeRaw: String
    public let isPrimary: Bool
    public let notes: String
    public let createdAt: Date
    public let updatedAt: Date
    public let feedings: [FeedingSyncDTO]
    public let sleeps: [SleepSyncDTO]
    public let diapers: [DiaperSyncDTO]
    public let pumpings: [PumpingSyncDTO]
    public let growths: [GrowthSyncDTO]

    public init(from baby: BabyProfile) {
        self.id = baby.id
        self.name = baby.name
        self.birthDate = baby.birthDate
        self.sexRaw = baby.sexRaw
        self.avatarThemeRaw = baby.avatarThemeRaw
        self.isPrimary = baby.isPrimary
        self.notes = baby.notes
        self.createdAt = baby.createdAt
        self.updatedAt = baby.updatedAt
        self.feedings = baby.feedingLogs.sorted { $0.timestamp > $1.timestamp }.map(FeedingSyncDTO.init(from:))
        self.sleeps = baby.sleepSessions.sorted { $0.startedAt > $1.startedAt }.map(SleepSyncDTO.init(from:))
        self.diapers = baby.diaperLogs.sorted { $0.timestamp > $1.timestamp }.map(DiaperSyncDTO.init(from:))
        self.pumpings = baby.pumpingLogs.sorted { $0.timestamp > $1.timestamp }.map(PumpingSyncDTO.init(from:))
        self.growths = baby.growthMeasurements.sorted { $0.measuredAt > $1.measuredAt }.map(GrowthSyncDTO.init(from:))
    }

    public init(
        id: UUID,
        name: String,
        birthDate: Date,
        sexRaw: String = BabySex.unspecified.rawValue,
        avatarThemeRaw: String = BabyAvatarTheme.sage.rawValue,
        isPrimary: Bool = false,
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        feedings: [FeedingSyncDTO] = [],
        sleeps: [SleepSyncDTO] = [],
        diapers: [DiaperSyncDTO] = [],
        pumpings: [PumpingSyncDTO] = [],
        growths: [GrowthSyncDTO] = []
    ) {
        self.id = id
        self.name = name
        self.birthDate = birthDate
        self.sexRaw = sexRaw
        self.avatarThemeRaw = avatarThemeRaw
        self.isPrimary = isPrimary
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.feedings = feedings
        self.sleeps = sleeps
        self.diapers = diapers
        self.pumpings = pumpings
        self.growths = growths
    }
}

public struct CribNoteSyncArchive: Codable, Sendable {
    public let schemaVersion: Int
    public let format: String
    public let exportedAt: Date
    public let senderLabel: String
    public let babies: [BabyProfileSyncDTO]

    public init(
        schemaVersion: Int = 1,
        format: String = "cribnote-sync-v1",
        exportedAt: Date = Date(),
        senderLabel: String = "Caregiver",
        babies: [BabyProfileSyncDTO]
    ) {
        self.schemaVersion = schemaVersion
        self.format = format
        self.exportedAt = exportedAt
        self.senderLabel = senderLabel
        self.babies = babies
    }
}

public struct PartnerSyncMergeResult: Equatable, Sendable {
    public let babiesInserted: Int
    public let babiesUpdated: Int
    public let logsInserted: Int
    public let logsUpdated: Int
    public let logsSkipped: Int

    public init(
        babiesInserted: Int = 0,
        babiesUpdated: Int = 0,
        logsInserted: Int = 0,
        logsUpdated: Int = 0,
        logsSkipped: Int = 0
    ) {
        self.babiesInserted = babiesInserted
        self.babiesUpdated = babiesUpdated
        self.logsInserted = logsInserted
        self.logsUpdated = logsUpdated
        self.logsSkipped = logsSkipped
    }
}

public enum BabyExportError: Error, LocalizedError {
    case invalidSyncFile
    case noDataToExport

    public var errorDescription: String? {
        switch self {
        case .invalidSyncFile:
            return L10n.tr("The selected file is not a valid CribNote .cribnote sync pack or JSON backup.")
        case .noDataToExport:
            return L10n.tr("There are no baby logs available to export yet.")
        }
    }
}

public enum BabyExportSyncService {
    private static func makeISOFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }

    // MARK: - Partner Sync Pack (.cribnote) & Full JSON Backup

    public static func makeSyncArchiveData(
        babies: [BabyProfile],
        senderLabel: String = "Caregiver"
    ) throws -> Data {
        guard !babies.isEmpty else {
            throw BabyExportError.noDataToExport
        }
        let sortedBabies = babies.sorted { $0.createdAt < $1.createdAt }
        let dtos = sortedBabies.map(BabyProfileSyncDTO.init(from:))
        let archive = CribNoteSyncArchive(
            senderLabel: senderLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Caregiver" : senderLabel,
            babies: dtos
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    public static func writePartnerSyncFile(
        baby: BabyProfile,
        senderLabel: String = "Caregiver"
    ) throws -> URL {
        let data = try makeSyncArchiveData(babies: [baby], senderLabel: senderLabel)
        let slug = sanitizeFilenamePart(baby.displayName)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("CribNote-PartnerSync-\(slug)-\(fileDateStamp()).\(AppConstants.syncFileExtension)")
        try data.write(to: url, options: .atomic)
        return url
    }

    public static func writeJSONBackupFile(babies: [BabyProfile]) throws -> URL {
        let data = try makeSyncArchiveData(babies: babies, senderLabel: "Backup")
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("CribNote-Backup-\(fileDateStamp()).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    public static func decodeSyncArchive(_ data: Data) throws -> CribNoteSyncArchive {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let rawArchive: CribNoteSyncArchive
        if let decoded = try? decoder.decode(CribNoteSyncArchive.self, from: data) {
            rawArchive = decoded
        } else if let bareBabies = try? decoder.decode([BabyProfileSyncDTO].self, from: data) {
            rawArchive = CribNoteSyncArchive(babies: bareBabies)
        } else {
            throw BabyExportError.invalidSyncFile
        }

        var seenBabyIDs = Set<UUID>()
        var cleanBabies: [BabyProfileSyncDTO] = []

        for rawBaby in rawArchive.babies {
            guard seenBabyIDs.insert(rawBaby.id).inserted else { continue }

            var seenFeedingIDs = Set<UUID>()
            let cleanFeedings = rawBaby.feedings.filter { seenFeedingIDs.insert($0.id).inserted }

            var seenSleepIDs = Set<UUID>()
            let cleanSleeps = rawBaby.sleeps.filter {
                seenSleepIDs.insert($0.id).inserted && $0.endedAt >= $0.startedAt
            }

            var seenDiaperIDs = Set<UUID>()
            let cleanDiapers = rawBaby.diapers.filter { seenDiaperIDs.insert($0.id).inserted }

            var seenPumpingIDs = Set<UUID>()
            let cleanPumpings = rawBaby.pumpings.filter { seenPumpingIDs.insert($0.id).inserted }

            var seenGrowthIDs = Set<UUID>()
            let cleanGrowths = rawBaby.growths.filter { seenGrowthIDs.insert($0.id).inserted }

            cleanBabies.append(
                BabyProfileSyncDTO(
                    id: rawBaby.id,
                    name: BabyProfile.sanitizeName(rawBaby.name),
                    birthDate: rawBaby.birthDate,
                    sexRaw: (BabySex(rawValue: rawBaby.sexRaw) ?? .unspecified).rawValue,
                    avatarThemeRaw: (BabyAvatarTheme(rawValue: rawBaby.avatarThemeRaw) ?? .sage).rawValue,
                    isPrimary: rawBaby.isPrimary,
                    notes: rawBaby.notes.trimmingCharacters(in: .whitespacesAndNewlines),
                    createdAt: rawBaby.createdAt,
                    updatedAt: rawBaby.updatedAt,
                    feedings: cleanFeedings,
                    sleeps: cleanSleeps,
                    diapers: cleanDiapers,
                    pumpings: cleanPumpings,
                    growths: cleanGrowths
                )
            )
        }

        return CribNoteSyncArchive(
            schemaVersion: rawArchive.schemaVersion,
            format: rawArchive.format,
            exportedAt: rawArchive.exportedAt,
            senderLabel: rawArchive.senderLabel,
            babies: cleanBabies
        )
    }

    @MainActor
    @discardableResult
    public static func mergeArchive(
        _ archive: CribNoteSyncArchive,
        into context: ModelContext
    ) -> PartnerSyncMergeResult {
        let existingBabies = (try? context.fetch(FetchDescriptor<BabyProfile>())) ?? []
        var babiesByID: [UUID: BabyProfile] = [:]
        for baby in existingBabies {
            babiesByID[baby.id] = baby
        }

        let existingFeedings = (try? context.fetch(FetchDescriptor<FeedingLog>())) ?? []
        var feedingsByID: [UUID: FeedingLog] = [:]
        for item in existingFeedings {
            feedingsByID[item.id] = item
        }

        let existingSleeps = (try? context.fetch(FetchDescriptor<SleepSession>())) ?? []
        var sleepsByID: [UUID: SleepSession] = [:]
        for item in existingSleeps {
            sleepsByID[item.id] = item
        }

        let existingDiapers = (try? context.fetch(FetchDescriptor<DiaperLog>())) ?? []
        var diapersByID: [UUID: DiaperLog] = [:]
        for item in existingDiapers {
            diapersByID[item.id] = item
        }

        let existingPumpings = (try? context.fetch(FetchDescriptor<PumpingLog>())) ?? []
        var pumpingsByID: [UUID: PumpingLog] = [:]
        for item in existingPumpings {
            pumpingsByID[item.id] = item
        }

        let existingGrowths = (try? context.fetch(FetchDescriptor<GrowthMeasurement>())) ?? []
        var growthsByID: [UUID: GrowthMeasurement] = [:]
        for item in existingGrowths {
            growthsByID[item.id] = item
        }

        var babiesInserted = 0
        var babiesUpdated = 0
        var logsInserted = 0
        var logsUpdated = 0
        var logsSkipped = 0

        for dto in archive.babies {
            let targetBaby: BabyProfile
            if let existing = babiesByID[dto.id] {
                targetBaby = existing
                if dto.updatedAt > existing.updatedAt {
                    existing.name = BabyProfile.sanitizeName(dto.name)
                    existing.birthDate = min(dto.birthDate, Date())
                    existing.sexRaw = (BabySex(rawValue: dto.sexRaw) ?? .unspecified).rawValue
                    existing.avatarThemeRaw = (BabyAvatarTheme(rawValue: dto.avatarThemeRaw) ?? .sage).rawValue
                    existing.notes = dto.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                    existing.updatedAt = dto.updatedAt
                    babiesUpdated += 1
                }
            } else {
                let inserted = BabyProfile(
                    id: dto.id,
                    name: dto.name,
                    birthDate: dto.birthDate,
                    sex: BabySex(rawValue: dto.sexRaw) ?? .unspecified,
                    avatarTheme: BabyAvatarTheme(rawValue: dto.avatarThemeRaw) ?? .sage,
                    isPrimary: existingBabies.isEmpty && babiesInserted == 0 ? true : dto.isPrimary,
                    notes: dto.notes,
                    createdAt: dto.createdAt,
                    updatedAt: dto.updatedAt
                )
                context.insert(inserted)
                babiesByID[inserted.id] = inserted
                targetBaby = inserted
                babiesInserted += 1
            }

            // Merge Feedings
            for f in dto.feedings {
                let fType = FeedingType(rawValue: f.feedingTypeRaw) ?? .nursing
                let bContent = BottleContentType(rawValue: f.bottleContentRaw) ?? .breastMilk
                let side = BreastSide(rawValue: f.lastSideRaw) ?? .left
                if let existing = feedingsByID[f.id] {
                    if f.updatedAt > existing.updatedAt {
                        existing.timestamp = f.timestamp
                        if let endedAt = f.endedAt {
                            existing.endedAt = endedAt >= f.timestamp ? endedAt : f.timestamp
                        } else {
                            existing.endedAt = nil
                        }
                        existing.feedingTypeRaw = fType.rawValue
                        existing.bottleContentRaw = bContent.rawValue
                        existing.leftDurationSeconds = max(0, f.leftDurationSeconds)
                        existing.rightDurationSeconds = max(0, f.rightDurationSeconds)
                        existing.lastSideRaw = side.rawValue
                        existing.amountML = max(0, f.amountML)
                        existing.solidFoodName = f.solidFoodName.trimmingCharacters(in: .whitespacesAndNewlines)
                        existing.notes = f.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                        existing.updatedAt = f.updatedAt
                        logsUpdated += 1
                    } else {
                        logsSkipped += 1
                    }
                } else {
                    let log = FeedingLog(
                        id: f.id,
                        babyID: targetBaby.id,
                        timestamp: f.timestamp,
                        endedAt: f.endedAt,
                        feedingType: fType,
                        bottleContent: bContent,
                        leftDurationSeconds: f.leftDurationSeconds,
                        rightDurationSeconds: f.rightDurationSeconds,
                        lastSide: side,
                        amountML: f.amountML,
                        solidFoodName: f.solidFoodName,
                        notes: f.notes,
                        updatedAt: f.updatedAt,
                        baby: targetBaby
                    )
                    context.insert(log)
                    targetBaby.feedingLogs.append(log)
                    feedingsByID[log.id] = log
                    logsInserted += 1
                }
            }

            // Merge Sleeps
            for s in dto.sleeps {
                let sType = SleepType(rawValue: s.sleepTypeRaw) ?? .nap
                if let existing = sleepsByID[s.id] {
                    if s.updatedAt > existing.updatedAt {
                        existing.startedAt = s.startedAt
                        existing.endedAt = s.endedAt >= s.startedAt ? s.endedAt : s.startedAt
                        existing.sleepTypeRaw = sType.rawValue
                        existing.durationSeconds = max(0, s.durationSeconds)
                        existing.notes = s.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                        existing.updatedAt = s.updatedAt
                        logsUpdated += 1
                    } else {
                        logsSkipped += 1
                    }
                } else {
                    let session = SleepSession(
                        id: s.id,
                        babyID: targetBaby.id,
                        startedAt: s.startedAt,
                        endedAt: s.endedAt,
                        sleepType: sType,
                        durationSeconds: s.durationSeconds,
                        notes: s.notes,
                        updatedAt: s.updatedAt,
                        baby: targetBaby
                    )
                    context.insert(session)
                    targetBaby.sleepSessions.append(session)
                    sleepsByID[session.id] = session
                    logsInserted += 1
                }
            }

            // Merge Diapers
            for d in dto.diapers {
                let kind = DiaperKind(rawValue: d.kindRaw) ?? .wet
                if let existing = diapersByID[d.id] {
                    if d.updatedAt > existing.updatedAt {
                        existing.timestamp = d.timestamp
                        existing.kindRaw = kind.rawValue
                        existing.notes = d.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                        existing.updatedAt = d.updatedAt
                        logsUpdated += 1
                    } else {
                        logsSkipped += 1
                    }
                } else {
                    let diaper = DiaperLog(
                        id: d.id,
                        babyID: targetBaby.id,
                        timestamp: d.timestamp,
                        kind: kind,
                        notes: d.notes,
                        updatedAt: d.updatedAt,
                        baby: targetBaby
                    )
                    context.insert(diaper)
                    targetBaby.diaperLogs.append(diaper)
                    diapersByID[diaper.id] = diaper
                    logsInserted += 1
                }
            }

            // Merge Pumpings
            for p in dto.pumpings {
                if let existing = pumpingsByID[p.id] {
                    if p.updatedAt > existing.updatedAt {
                        existing.timestamp = p.timestamp
                        existing.durationSeconds = max(0, p.durationSeconds)
                        existing.leftAmountML = max(0, p.leftAmountML)
                        existing.rightAmountML = max(0, p.rightAmountML)
                        existing.notes = p.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                        existing.updatedAt = p.updatedAt
                        logsUpdated += 1
                    } else {
                        logsSkipped += 1
                    }
                } else {
                    let pump = PumpingLog(
                        id: p.id,
                        babyID: targetBaby.id,
                        timestamp: p.timestamp,
                        durationSeconds: p.durationSeconds,
                        leftAmountML: p.leftAmountML,
                        rightAmountML: p.rightAmountML,
                        notes: p.notes,
                        updatedAt: p.updatedAt,
                        baby: targetBaby
                    )
                    context.insert(pump)
                    targetBaby.pumpingLogs.append(pump)
                    pumpingsByID[pump.id] = pump
                    logsInserted += 1
                }
            }

            // Merge Growth Measurements
            for g in dto.growths {
                let safeWeight = g.weightKg.map { min(40.0, max(0.3, $0)) }
                let safeLength = g.lengthCm.map { min(130.0, max(20.0, $0)) }
                let safeHead = g.headCircumferenceCm.map { min(65.0, max(18.0, $0)) }
                if let existing = growthsByID[g.id] {
                    if g.updatedAt > existing.updatedAt {
                        existing.measuredAt = g.measuredAt
                        existing.weightKg = safeWeight
                        existing.lengthCm = safeLength
                        existing.headCircumferenceCm = safeHead
                        existing.notes = g.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                        existing.updatedAt = g.updatedAt
                        logsUpdated += 1
                    } else {
                        logsSkipped += 1
                    }
                } else {
                    let growth = GrowthMeasurement(
                        id: g.id,
                        babyID: targetBaby.id,
                        measuredAt: g.measuredAt,
                        weightKg: safeWeight,
                        lengthCm: safeLength,
                        headCircumferenceCm: safeHead,
                        notes: g.notes,
                        updatedAt: g.updatedAt,
                        baby: targetBaby
                    )
                    context.insert(growth)
                    targetBaby.growthMeasurements.append(growth)
                    growthsByID[growth.id] = growth
                    logsInserted += 1
                }
            }
        }

        try? context.save()
        return PartnerSyncMergeResult(
            babiesInserted: babiesInserted,
            babiesUpdated: babiesUpdated,
            logsInserted: logsInserted,
            logsUpdated: logsUpdated,
            logsSkipped: logsSkipped
        )
    }

    // MARK: - RFC-4180 CSV Export (Formula-Injection Protected)

    public static func makeCSVString(
        baby: BabyProfile,
        volumeUnit: VolumeUnit = .oz,
        locale: Locale = L10n.activeLocale
    ) -> String {
        let formatter = makeISOFormatter()
        let headers = [
            "ID",
            "Baby Name",
            "Category",
            "Timestamp",
            "End Timestamp",
            "Duration (s)",
            "Details",
            "Amount (mL)",
            "Weight (kg)",
            "Length (cm)",
            "Head Circ (cm)",
            "Notes"
        ]

        struct CSVEntry {
            let timestamp: Date
            let row: String
        }

        var entries: [CSVEntry] = []

        for item in baby.feedingLogs {
            let fields: [(value: String, isText: Bool)] = [
                (item.id.uuidString, false),
                (baby.displayName, true),
                (item.feedingType.localizedTitle(locale: locale), true),
                (formatter.string(from: item.timestamp), false),
                (item.endedAt.map { formatter.string(from: $0) } ?? "", false),
                ("\(item.totalNursingSeconds)", false),
                (item.summaryText(volumeUnit: volumeUnit, locale: locale), true),
                (String(format: "%.1f", item.amountML), false),
                ("", false),
                ("", false),
                ("", false),
                (item.notes, true)
            ]
            entries.append(CSVEntry(
                timestamp: item.timestamp,
                row: fields.map { csvEscape($0.value, guardFormula: $0.isText) }.joined(separator: ",")
            ))
        }

        for item in baby.sleepSessions {
            let fields: [(value: String, isText: Bool)] = [
                (item.id.uuidString, false),
                (baby.displayName, true),
                (item.sleepType.localizedTitle(locale: locale), true),
                (formatter.string(from: item.startedAt), false),
                (formatter.string(from: item.endedAt), false),
                ("\(item.effectiveDurationSeconds)", false),
                (item.formattedDuration(locale: locale), true),
                ("", false),
                ("", false),
                ("", false),
                ("", false),
                (item.notes, true)
            ]
            entries.append(CSVEntry(
                timestamp: item.startedAt,
                row: fields.map { csvEscape($0.value, guardFormula: $0.isText) }.joined(separator: ",")
            ))
        }

        for item in baby.diaperLogs {
            let fields: [(value: String, isText: Bool)] = [
                (item.id.uuidString, false),
                (baby.displayName, true),
                (L10n.tr("Diaper", locale: locale), true),
                (formatter.string(from: item.timestamp), false),
                ("", false),
                ("0", false),
                (item.kind.localizedTitle(locale: locale), true),
                ("", false),
                ("", false),
                ("", false),
                ("", false),
                (item.notes, true)
            ]
            entries.append(CSVEntry(
                timestamp: item.timestamp,
                row: fields.map { csvEscape($0.value, guardFormula: $0.isText) }.joined(separator: ",")
            ))
        }

        for item in baby.pumpingLogs {
            let fields: [(value: String, isText: Bool)] = [
                (item.id.uuidString, false),
                (baby.displayName, true),
                (L10n.tr("Pumping", locale: locale), true),
                (formatter.string(from: item.timestamp), false),
                ("", false),
                ("\(item.durationSeconds)", false),
                (item.summaryText(volumeUnit: volumeUnit, locale: locale), true),
                (String(format: "%.1f", item.totalAmountML), false),
                ("", false),
                ("", false),
                ("", false),
                (item.notes, true)
            ]
            entries.append(CSVEntry(
                timestamp: item.timestamp,
                row: fields.map { csvEscape($0.value, guardFormula: $0.isText) }.joined(separator: ",")
            ))
        }

        for item in baby.growthMeasurements {
            let fields: [(value: String, isText: Bool)] = [
                (item.id.uuidString, false),
                (baby.displayName, true),
                (L10n.tr("Growth", locale: locale), true),
                (formatter.string(from: item.measuredAt), false),
                ("", false),
                ("0", false),
                (L10n.tr("Measurement", locale: locale), true),
                ("", false),
                (item.weightKg.map { String(format: "%.3f", $0) } ?? "", false),
                (item.lengthCm.map { String(format: "%.1f", $0) } ?? "", false),
                (item.headCircumferenceCm.map { String(format: "%.1f", $0) } ?? "", false),
                (item.notes, true)
            ]
            entries.append(CSVEntry(
                timestamp: item.measuredAt,
                row: fields.map { csvEscape($0.value, guardFormula: $0.isText) }.joined(separator: ",")
            ))
        }

        entries.sort { $0.timestamp > $1.timestamp }
        var rows = [headers.joined(separator: ",")]
        rows.append(contentsOf: entries.map(\.row))
        return rows.joined(separator: "\n")
    }

    public static func writeCSVFile(
        baby: BabyProfile,
        volumeUnit: VolumeUnit = .oz,
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        let totalCount = baby.feedingLogs.count + baby.sleepSessions.count + baby.diaperLogs.count + baby.pumpingLogs.count + baby.growthMeasurements.count
        guard totalCount > 0 else {
            throw BabyExportError.noDataToExport
        }
        let csv = makeCSVString(baby: baby, volumeUnit: volumeUnit, locale: locale)
        let slug = sanitizeFilenamePart(baby.displayName)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("CribNote-\(slug)-\(fileDateStamp()).csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: - Pediatrician Visit Summary PDF (UIGraphicsPDFRenderer)

    public static func makePediatricianPDFData(
        baby: BabyProfile,
        reportDays: Int = 14,
        volumeUnit: VolumeUnit = .oz,
        growthSystem: GrowthUnitSystem = .imperial,
        locale: Locale = L10n.activeLocale
    ) -> Data {
        #if canImport(UIKit)
        let clampedDays = max(1, min(90, reportDays))
        let now = Date()
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: now)
        let cutoffDate = calendar.date(byAdding: .day, value: -(clampedDays - 1), to: todayStart) ?? now.addingTimeInterval(-Double(clampedDays) * 86_400)

        let recentFeedings = baby.feedingLogs.filter { $0.timestamp >= cutoffDate }.sorted { $0.timestamp > $1.timestamp }
        let recentSleeps = baby.sleepSessions.filter { $0.endedAt >= cutoffDate }.sorted { $0.startedAt > $1.startedAt }
        let recentDiapers = baby.diaperLogs.filter { $0.timestamp >= cutoffDate }.sorted { $0.timestamp > $1.timestamp }
        let recentPumpings = baby.pumpingLogs.filter { $0.timestamp >= cutoffDate }.sorted { $0.timestamp > $1.timestamp }
        let sortedGrowth = baby.growthMeasurements.sorted { $0.measuredAt > $1.measuredAt }

        let daySpan = Double(clampedDays)
        let avgFeedsPerDay = Double(recentFeedings.count) / daySpan
        let nursingMinsAvg = Double(recentFeedings.reduce(0) { $0 + $1.totalNursingSeconds }) / (60.0 * daySpan)
        let bottleMLAvg = recentFeedings.reduce(0.0) { $0 + $1.amountML } / daySpan
        let avgSleepHoursPerDay = Double(recentSleeps.reduce(0) { $0 + $1.effectiveDurationSeconds }) / (3600.0 * daySpan)
        let avgWetPerDay = Double(recentDiapers.filter { $0.kind == .wet || $0.kind == .mixed }.count) / daySpan
        let avgDirtyPerDay = Double(recentDiapers.filter { $0.kind == .dirty || $0.kind == .mixed }.count) / daySpan

        let latestGrowth = sortedGrowth.first
        let latestWeightText: String
        let latestGrowthSubtitle: String
        if let latest = latestGrowth, let weightKg = latest.weightKg {
            latestWeightText = growthSystem.formatWeight(kg: weightKg, locale: locale)
            let months = baby.ageInMonthsWHO(at: latest.measuredAt)
            let pWeight = WHOGrowthCalculator.percentile(value: weightKg, metric: .weightKg, sex: baby.sex, ageMonths: months)
            if let len = latest.lengthCm {
                let pLen = WHOGrowthCalculator.percentile(value: len, metric: .lengthCm, sex: baby.sex, ageMonths: months)
                latestGrowthSubtitle = "WHO P\(Int(pWeight.rounded())) · \(growthSystem.formatLength(cm: len, locale: locale)) (P\(Int(pLen.rounded())))"
            } else {
                latestGrowthSubtitle = "WHO P\(Int(pWeight.rounded()))"
            }
        } else {
            latestWeightText = "—"
            latestGrowthSubtitle = L10n.tr("No measurement yet", locale: locale)
        }

        let generatedText = formatDateTime(now, locale: locale)
        let birthDateText = formatDateOnly(baby.birthDate, locale: locale)

        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 36
        let contentWidth = pageRect.width - margin * 2
        let footerTopY = pageRect.height - 48
        let maxContentY = footerTopY - 12

        let brandTeal = UIColor(red: 13 / 255, green: 118 / 255, blue: 110 / 255, alpha: 1)
        let softTeal = UIColor(red: 240 / 255, green: 253 / 255, blue: 250 / 255, alpha: 1)
        let slatePrimary = UIColor(red: 15 / 255, green: 23 / 255, blue: 42 / 255, alpha: 1)
        let slateSecondary = UIColor(red: 71 / 255, green: 85 / 255, blue: 105 / 255, alpha: 1)
        let slateTertiary = UIColor(red: 100 / 255, green: 116 / 255, blue: 139 / 255, alpha: 1)
        let cardSurface = UIColor(red: 248 / 255, green: 250 / 255, blue: 252 / 255, alpha: 1)
        let borderGray = UIColor(red: 226 / 255, green: 232 / 255, blue: 240 / 255, alpha: 1)
        let sleepIndigo = UIColor(red: 99 / 255, green: 102 / 255, blue: 241 / 255, alpha: 1)
        let warmAmber = UIColor(red: 217 / 255, green: 119 / 255, blue: 6 / 255, alpha: 1)

        let leftStyle = NSMutableParagraphStyle()
        leftStyle.alignment = .left
        leftStyle.lineBreakMode = .byTruncatingTail

        let rightStyle = NSMutableParagraphStyle()
        rightStyle.alignment = .right
        rightStyle.lineBreakMode = .byTruncatingTail

        let leftWrapStyle = NSMutableParagraphStyle()
        leftWrapStyle.alignment = .left
        leftWrapStyle.lineBreakMode = .byWordWrapping

        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextCreator as String: AppConstants.appName,
            kCGPDFContextTitle as String: "\(AppConstants.appName) — \(baby.displayName)"
        ]

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)

        return renderer.pdfData { context in
            var pageNumber = 0
            var cursorY: CGFloat = margin

            func drawFooter(on cgContext: CGContext) {
                cgContext.saveGState()
                cgContext.setStrokeColor(borderGray.cgColor)
                cgContext.setLineWidth(0.75)
                cgContext.move(to: CGPoint(x: margin, y: footerTopY))
                cgContext.addLine(to: CGPoint(x: margin + contentWidth, y: footerTopY))
                cgContext.strokePath()
                cgContext.restoreGState()

                let notice = L10n.tr(
                    "Generated on-device by CribNote · Informational pediatric tracking log; consult your pediatrician for clinical guidance.",
                    locale: locale
                )
                let noticeAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 7.8, weight: .regular),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                notice.draw(in: CGRect(x: margin, y: footerTopY + 9, width: contentWidth - 84, height: 14), withAttributes: noticeAttrs)

                let pageLabel = L10n.tr("Page %lld", locale: locale, arguments: [pageNumber])
                let pageAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .medium),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: rightStyle
                ]
                pageLabel.draw(in: CGRect(x: margin + contentWidth - 84, y: footerTopY + 9, width: 84, height: 14), withAttributes: pageAttrs)
            }

            func beginPage(isContinuation: Bool) {
                if pageNumber > 0 {
                    drawFooter(on: context.cgContext)
                }
                context.beginPage()
                pageNumber += 1

                if isContinuation {
                    let barRect = CGRect(x: margin, y: margin, width: contentWidth, height: 28)
                    let path = UIBezierPath(roundedRect: barRect, cornerRadius: 8)
                    brandTeal.setFill()
                    path.fill()

                    let titleAttrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 10.2, weight: .bold),
                        .foregroundColor: UIColor.white,
                        .paragraphStyle: leftStyle
                    ]
                    "\(AppConstants.appName) · \(baby.displayName)".draw(
                        in: CGRect(x: margin + 12, y: margin + 7, width: contentWidth - 150, height: 15),
                        withAttributes: titleAttrs
                    )

                    let dateAttrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 9.0, weight: .medium),
                        .foregroundColor: UIColor.white.withAlphaComponent(0.9),
                        .paragraphStyle: rightStyle
                    ]
                    generatedText.draw(
                        in: CGRect(x: margin + contentWidth - 138, y: margin + 8, width: 126, height: 14),
                        withAttributes: dateAttrs
                    )
                    cursorY = barRect.maxY + 14
                } else {
                    cursorY = margin
                }
            }

            func ensureSpace(_ heightNeeded: CGFloat, onPageBreak: (() -> Void)? = nil) {
                if cursorY + heightNeeded > maxContentY {
                    beginPage(isContinuation: true)
                    onPageBreak?()
                }
            }

            func drawKPICard(
                rect: CGRect,
                title: String,
                value: String,
                subtitle: String,
                fillColor: UIColor = cardSurface,
                valueColor: UIColor = slatePrimary
            ) {
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 10)
                fillColor.setFill()
                path.fill()
                borderGray.setStroke()
                path.lineWidth = 0.8
                path.stroke()

                let titleAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.4, weight: .semibold),
                    .foregroundColor: slateSecondary,
                    .paragraphStyle: leftStyle
                ]
                title.draw(in: CGRect(x: rect.minX + 10, y: rect.minY + 9, width: rect.width - 20, height: 12), withAttributes: titleAttrs)

                let valueAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 15.0, weight: .bold),
                    .foregroundColor: valueColor,
                    .paragraphStyle: leftStyle
                ]
                value.draw(in: CGRect(x: rect.minX + 10, y: rect.minY + 24, width: rect.width - 20, height: 21), withAttributes: valueAttrs)

                let subAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.0, weight: .medium),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                subtitle.draw(in: CGRect(x: rect.minX + 10, y: rect.minY + 47, width: rect.width - 20, height: 13), withAttributes: subAttrs)
            }

            beginPage(isContinuation: false)

            // 1. Header Banner
            let headerRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 86)
            let headerPath = UIBezierPath(roundedRect: headerRect, cornerRadius: 12)
            brandTeal.setFill()
            headerPath.fill()

            let brandAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 19, weight: .bold),
                .foregroundColor: UIColor.white,
                .paragraphStyle: leftStyle
            ]
            "\(AppConstants.appName) · \(L10n.tr("Pediatrician Visit Summary", locale: locale))".draw(
                in: CGRect(x: margin + 16, y: cursorY + 12, width: 340, height: 24),
                withAttributes: brandAttrs
            )

            let babyLine = "\(baby.displayName) · \(baby.formattedAge(at: now, locale: locale)) · \(baby.sex.localizedTitle(locale: locale))"
            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 10.8, weight: .semibold),
                .foregroundColor: UIColor.white.withAlphaComponent(0.95),
                .paragraphStyle: leftStyle
            ]
            babyLine.draw(in: CGRect(x: margin + 16, y: cursorY + 40, width: 320, height: 15), withAttributes: subAttrs)

            let dobLine = L10n.tr("DOB: %@ · Window: Last %lld days", locale: locale, arguments: [birthDateText, clampedDays])
            let dobAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 9.2, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.9),
                .paragraphStyle: leftStyle
            ]
            dobLine.draw(in: CGRect(x: margin + 16, y: cursorY + 59, width: 320, height: 14), withAttributes: dobAttrs)

            let metaAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 9.0, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92),
                .paragraphStyle: rightStyle
            ]
            L10n.tr("Generated %@", locale: locale, arguments: [generatedText]).draw(
                in: CGRect(x: margin + contentWidth - 190, y: cursorY + 18, width: 174, height: 15),
                withAttributes: metaAttrs
            )

            cursorY = headerRect.maxY + 14

            // 2. 4 Clinical KPI Cards
            let cardGap: CGFloat = 10
            let kpiWidth = (contentWidth - cardGap * 3) / 4
            let kpiHeight: CGFloat = 68

            drawKPICard(
                rect: CGRect(x: margin, y: cursorY, width: kpiWidth, height: kpiHeight),
                title: L10n.tr("Feeds / Day", locale: locale),
                value: String(format: "%.1f", locale: locale, avgFeedsPerDay),
                subtitle: L10n.tr("%.0fm + %@", locale: locale, arguments: [nursingMinsAvg, volumeUnit.format(milliliters: bottleMLAvg, locale: locale)]),
                fillColor: softTeal,
                valueColor: warmAmber
            )
            drawKPICard(
                rect: CGRect(x: margin + (kpiWidth + cardGap), y: cursorY, width: kpiWidth, height: kpiHeight),
                title: L10n.tr("Sleep / 24h", locale: locale),
                value: L10n.tr("%.1fh", locale: locale, arguments: [avgSleepHoursPerDay]),
                subtitle: L10n.tr("%lld sessions", locale: locale, arguments: [recentSleeps.count]),
                valueColor: sleepIndigo
            )
            drawKPICard(
                rect: CGRect(x: margin + (kpiWidth + cardGap) * 2, y: cursorY, width: kpiWidth, height: kpiHeight),
                title: L10n.tr("Diapers / Day", locale: locale),
                value: L10n.tr("%.1f W · %.1f D", locale: locale, arguments: [avgWetPerDay, avgDirtyPerDay]),
                subtitle: L10n.tr("%lld total", locale: locale, arguments: [recentDiapers.count])
            )
            drawKPICard(
                rect: CGRect(x: margin + (kpiWidth + cardGap) * 3, y: cursorY, width: kpiWidth, height: kpiHeight),
                title: L10n.tr("Latest Growth", locale: locale),
                value: latestWeightText,
                subtitle: latestGrowthSubtitle
            )

            cursorY += kpiHeight + 16

            // 3. Daily Sleep & Pumping Bar Chart (last min(14, clampedDays) days)
            let sectionTitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11.5, weight: .bold),
                .foregroundColor: slatePrimary,
                .paragraphStyle: leftStyle
            ]
            L10n.tr("Daily Sleep Hours Overview", locale: locale).draw(
                in: CGRect(x: margin, y: cursorY, width: contentWidth, height: 16),
                withAttributes: sectionTitleAttrs
            )
            cursorY += 20

            let chartRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 120)
            drawDailySleepChart(
                in: context.cgContext,
                rect: chartRect,
                sleeps: recentSleeps,
                daysCount: min(14, clampedDays),
                todayStart: todayStart,
                calendar: calendar,
                locale: locale,
                barColor: sleepIndigo,
                borderGray: borderGray,
                labelColor: slateTertiary
            )
            cursorY = chartRect.maxY + 18

            // 4. Growth Measurements Table
            if !sortedGrowth.isEmpty {
                ensureSpace(84)
                L10n.tr("WHO Growth Measurements", locale: locale).draw(
                    in: CGRect(x: margin, y: cursorY, width: contentWidth, height: 16),
                    withAttributes: sectionTitleAttrs
                )
                cursorY += 16
                let growthDisclaimerAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 7.8, weight: .regular),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                L10n.tr("Informational WHO 0–24 month reference percentiles only; not medical advice or diagnosis.", locale: locale).draw(
                    in: CGRect(x: margin, y: cursorY, width: contentWidth, height: 13),
                    withAttributes: growthDisclaimerAttrs
                )
                cursorY += 15

                let gHeaderRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 22)
                let gHeaderPath = UIBezierPath(roundedRect: gHeaderRect, cornerRadius: 5)
                softTeal.setFill()
                gHeaderPath.fill()

                let gColumns: [(String, CGFloat, Bool)] = [
                    (L10n.tr("Date", locale: locale), 108, false),
                    (L10n.tr("Age", locale: locale), 76, false),
                    (L10n.tr("Weight", locale: locale), 120, false),
                    (L10n.tr("Length", locale: locale), 118, false),
                    (L10n.tr("Head Circ", locale: locale), contentWidth - 422, false)
                ]
                var gx = margin + 6
                for col in gColumns {
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 8.3, weight: .bold),
                        .foregroundColor: brandTeal,
                        .paragraphStyle: col.2 ? rightStyle : leftStyle
                    ]
                    col.0.draw(in: CGRect(x: gx, y: cursorY + 5, width: max(20, col.1 - 8), height: 13), withAttributes: attrs)
                    gx += col.1
                }
                cursorY += 24

                for (idx, item) in sortedGrowth.prefix(12).enumerated() {
                    ensureSpace(22)
                    let rowRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 21)
                    if idx % 2 == 1 {
                        cardSurface.setFill()
                        UIRectFill(rowRect)
                    }
                    let months = baby.ageInMonthsWHO(at: item.measuredAt)
                    let wStr = item.weightKg.map {
                        let p = WHOGrowthCalculator.percentile(value: $0, metric: .weightKg, sex: baby.sex, ageMonths: months)
                        return "\(growthSystem.formatWeight(kg: $0, locale: locale)) (P\(Int(p.rounded())))"
                    } ?? "—"
                    let lStr = item.lengthCm.map {
                        let p = WHOGrowthCalculator.percentile(value: $0, metric: .lengthCm, sex: baby.sex, ageMonths: months)
                        return "\(growthSystem.formatLength(cm: $0, locale: locale)) (P\(Int(p.rounded())))"
                    } ?? "—"
                    let hStr = item.headCircumferenceCm.map {
                        let p = WHOGrowthCalculator.percentile(value: $0, metric: .headCircumferenceCm, sex: baby.sex, ageMonths: months)
                        return "\(growthSystem.formatLength(cm: $0, locale: locale)) (P\(Int(p.rounded())))"
                    } ?? "—"

                    let rowVals = [
                        formatDateOnly(item.measuredAt, locale: locale),
                        baby.formattedAge(at: item.measuredAt, locale: locale),
                        wStr,
                        lStr,
                        hStr
                    ]
                    var rx = margin + 6
                    for (cIdx, col) in gColumns.enumerated() {
                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: UIFont.systemFont(ofSize: 8.4, weight: .regular),
                            .foregroundColor: slateSecondary,
                            .paragraphStyle: leftStyle
                        ]
                        rowVals[cIdx].draw(in: CGRect(x: rx, y: cursorY + 4, width: max(20, col.1 - 8), height: 13), withAttributes: attrs)
                        rx += col.1
                    }
                    cursorY += 21
                }
                cursorY += 14
            }

            // 5. Recent Activity Log Table (Paginated)
            struct ActivityRow {
                let date: Date
                let category: String
                let summary: String
                let note: String
            }
            var activityRows: [ActivityRow] = []
            for f in recentFeedings {
                activityRows.append(ActivityRow(
                    date: f.timestamp,
                    category: f.feedingType.localizedTitle(locale: locale),
                    summary: f.summaryText(volumeUnit: volumeUnit, locale: locale),
                    note: f.notes
                ))
            }
            for s in recentSleeps {
                activityRows.append(ActivityRow(
                    date: s.startedAt,
                    category: s.sleepType.localizedTitle(locale: locale),
                    summary: s.formattedDuration(locale: locale),
                    note: s.notes
                ))
            }
            for d in recentDiapers {
                activityRows.append(ActivityRow(
                    date: d.timestamp,
                    category: L10n.tr("Diaper", locale: locale),
                    summary: d.kind.localizedTitle(locale: locale),
                    note: d.notes
                ))
            }
            for p in recentPumpings {
                activityRows.append(ActivityRow(
                    date: p.timestamp,
                    category: L10n.tr("Pumping", locale: locale),
                    summary: p.summaryText(volumeUnit: volumeUnit, locale: locale),
                    note: p.notes
                ))
            }
            activityRows.sort { $0.date > $1.date }

            let logCols: [(String, CGFloat)] = [
                (L10n.tr("Time", locale: locale), 124),
                (L10n.tr("Type", locale: locale), 96),
                (L10n.tr("Details", locale: locale), 178),
                (L10n.tr("Notes", locale: locale), contentWidth - 398)
            ]

            func drawLogHeader() {
                let rect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 22)
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 5)
                softTeal.setFill()
                path.fill()
                var x = margin + 6
                for col in logCols {
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 8.3, weight: .bold),
                        .foregroundColor: brandTeal,
                        .paragraphStyle: leftStyle
                    ]
                    col.0.draw(in: CGRect(x: x, y: cursorY + 5, width: max(20, col.1 - 8), height: 13), withAttributes: attrs)
                    x += col.1
                }
                cursorY += 24
            }

            ensureSpace(58)
            L10n.tr("Recent Care Log", locale: locale).draw(
                in: CGRect(x: margin, y: cursorY, width: contentWidth, height: 16),
                withAttributes: sectionTitleAttrs
            )
            cursorY += 20
            drawLogHeader()

            if activityRows.isEmpty {
                let emptyAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 9.0, weight: .regular),
                    .foregroundColor: slateSecondary,
                    .paragraphStyle: leftWrapStyle
                ]
                L10n.tr("No care logs recorded within the selected period.", locale: locale).draw(
                    in: CGRect(x: margin + 6, y: cursorY + 5, width: contentWidth - 12, height: 15),
                    withAttributes: emptyAttrs
                )
            } else {
                for (index, item) in activityRows.prefix(120).enumerated() {
                    let rowH: CGFloat = 20
                    ensureSpace(rowH) {
                        drawLogHeader()
                    }
                    let rowRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: rowH)
                    if index % 2 == 1 {
                        cardSurface.setFill()
                        UIRectFill(rowRect)
                    }
                    let vals = [
                        formatDateTime(item.date, locale: locale),
                        item.category,
                        item.summary,
                        item.note.isEmpty ? "—" : item.note
                    ]
                    var x = margin + 6
                    for (colIdx, col) in logCols.enumerated() {
                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: UIFont.systemFont(ofSize: 8.3, weight: colIdx == 1 ? .semibold : .regular),
                            .foregroundColor: colIdx == 1 ? slatePrimary : slateSecondary,
                            .paragraphStyle: leftStyle
                        ]
                        vals[colIdx].draw(in: CGRect(x: x, y: cursorY + 4, width: max(20, col.1 - 8), height: 13), withAttributes: attrs)
                        x += col.1
                    }
                    cursorY += rowH
                }
            }

            drawFooter(on: context.cgContext)
        }
        #else
        return Data()
        #endif
    }

    public static func writePediatricianPDFFile(
        baby: BabyProfile,
        reportDays: Int = 14,
        volumeUnit: VolumeUnit = .oz,
        growthSystem: GrowthUnitSystem = .imperial,
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        let data = makePediatricianPDFData(
            baby: baby,
            reportDays: reportDays,
            volumeUnit: volumeUnit,
            growthSystem: growthSystem,
            locale: locale
        )
        let slug = sanitizeFilenamePart(baby.displayName)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("CribNote-PediatricianReport-\(slug)-\(fileDateStamp()).pdf")
        try data.write(to: url, options: .atomic)
        return url
    }

    // MARK: - Private Drawing & Escaping Helpers

    #if canImport(UIKit)
    private static func drawDailySleepChart(
        in cgContext: CGContext,
        rect: CGRect,
        sleeps: [SleepSession],
        daysCount: Int,
        todayStart: Date,
        calendar: Calendar,
        locale: Locale,
        barColor: UIColor,
        borderGray: UIColor,
        labelColor: UIColor
    ) {
        let cardSurface = UIColor(red: 248 / 255, green: 250 / 255, blue: 252 / 255, alpha: 1)
        let bgPath = UIBezierPath(roundedRect: rect, cornerRadius: 10)
        cardSurface.setFill()
        bgPath.fill()
        borderGray.setStroke()
        bgPath.lineWidth = 0.8
        bgPath.stroke()

        let plotRect = rect.insetBy(dx: 32, dy: 18)
        let maxHours = 18.0
        let days = max(1, daysCount)

        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 7.4, weight: .medium),
            .foregroundColor: labelColor
        ]

        for h in [0.0, 6.0, 12.0, 18.0] {
            let y = plotRect.maxY - CGFloat(h / maxHours) * plotRect.height
            cgContext.saveGState()
            cgContext.setStrokeColor(borderGray.cgColor)
            cgContext.setLineWidth(0.5)
            cgContext.move(to: CGPoint(x: plotRect.minX, y: y))
            cgContext.addLine(to: CGPoint(x: plotRect.maxX, y: y))
            cgContext.strokePath()
            cgContext.restoreGState()

            L10n.tr("%.0fh", locale: locale, arguments: [h]).draw(
                in: CGRect(x: rect.minX + 6, y: y - 5, width: 24, height: 11),
                withAttributes: labelAttrs
            )
        }

        let slotWidth = plotRect.width / CGFloat(days)
        let barWidth = max(6, min(22, slotWidth * 0.56))

        let dayFmt = DateFormatter()
        dayFmt.locale = locale
        dayFmt.dateFormat = "d"

        for i in 0..<days {
            let dayOffset = -(days - 1 - i)
            guard let dayStart = calendar.date(byAdding: .day, value: dayOffset, to: todayStart),
                  let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { continue }

            var daySeconds = 0
            for s in sleeps {
                let start = max(s.startedAt, dayStart)
                let end = min(s.endedAt, dayEnd)
                let overlapWall = max(0.0, end.timeIntervalSince(start))
                guard overlapWall > 0 else { continue }
                let totalWall = s.endedAt.timeIntervalSince(s.startedAt)
                if totalWall > 0 {
                    let ratio = min(1.0, overlapWall / totalWall)
                    daySeconds += Int((Double(s.effectiveDurationSeconds) * ratio).rounded())
                } else {
                    daySeconds += s.effectiveDurationSeconds
                }
            }
            let hours = min(maxHours, Double(daySeconds) / 3600.0)
            let barHeight = max(2.0, CGFloat(hours / maxHours) * plotRect.height)
            let x = plotRect.minX + CGFloat(i) * slotWidth + (slotWidth - barWidth) * 0.5
            let barRect = CGRect(x: x, y: plotRect.maxY - barHeight, width: barWidth, height: barHeight)
            let path = UIBezierPath(roundedRect: barRect, cornerRadius: 3)
            barColor.withAlphaComponent(hours > 0 ? 0.85 : 0.18).setFill()
            path.fill()

            let dayLabel = dayFmt.string(from: dayStart)
            dayLabel.draw(
                in: CGRect(x: x - 2, y: plotRect.maxY + 3, width: barWidth + 4, height: 11),
                withAttributes: labelAttrs
            )
        }
    }
    #endif

    private static func csvEscape(_ raw: String, guardFormula: Bool) -> String {
        var value = raw
        if guardFormula {
            let dangerousPrefixes: Set<Character> = ["=", "+", "-", "@", "\t", "\r"]
            let rawStartsDangerous = value.first.map { dangerousPrefixes.contains($0) } ?? false
            let trimmedStartsDangerous = value.trimmingCharacters(in: .whitespacesAndNewlines).first.map { dangerousPrefixes.contains($0) } ?? false
            if rawStartsDangerous || trimmedStartsDangerous {
                value = "'" + value
            }
        }
        let doubled = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(doubled)\""
    }

    private static func sanitizeFilenamePart(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = raw
            .components(separatedBy: allowed.inverted)
            .joined()
        return cleaned.isEmpty ? "Baby" : cleaned
    }

    private static func formatDateTime(_ date: Date, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private static func formatDateOnly(_ date: Date, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    private static func fileDateStamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        return formatter.string(from: Date())
    }
}
