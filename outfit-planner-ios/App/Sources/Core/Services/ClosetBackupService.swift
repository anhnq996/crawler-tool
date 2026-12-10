import Foundation

public struct ClothingItemDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let categoryRaw: String
    public let accessoryTypeRaw: String?
    public let colorName: String
    public let colorHex: String
    public let seasons: [String]
    public let occasions: [String]
    public let customTags: [String]
    public let brand: String
    public let purchasePriceDecimalString: String
    public let currencyCode: String
    public let wearCount: Int
    public let lastWornDate: Date?
    public let isInLaundry: Bool
    public let isFavorite: Bool
    public let imageFilename: String?
    public let originalImageFilename: String?
    public let thumbnailFilename: String?
    public let notes: String
    public let createdAt: Date
    public let updatedAt: Date

    public init(from item: ClothingItem) {
        self.id = item.id
        self.name = item.name
        self.categoryRaw = item.categoryRaw
        self.accessoryTypeRaw = item.accessoryTypeRaw
        self.colorName = item.colorName
        self.colorHex = item.colorHex
        self.seasons = item.seasons.map(\.rawValue)
        self.occasions = item.occasions.map(\.rawValue)
        self.customTags = item.customTags
        self.brand = item.brand
        self.purchasePriceDecimalString = item.purchasePriceDecimalString
        self.currencyCode = item.currencyCode
        self.wearCount = max(0, item.wearCount)
        self.lastWornDate = item.lastWornDate
        self.isInLaundry = item.isInLaundry
        self.isFavorite = item.isFavorite
        self.imageFilename = item.imageFilename
        self.originalImageFilename = item.originalImageFilename
        self.thumbnailFilename = item.thumbnailFilename
        self.notes = item.notes
        self.createdAt = item.createdAt
        self.updatedAt = item.updatedAt
    }

    public func toClothingItem() -> ClothingItem {
        let parsedPrice = Decimal(string: purchasePriceDecimalString, locale: Locale(identifier: "en_US_POSIX")) ?? 0
        let safePrice = parsedPrice < 0 ? Decimal(0) : parsedPrice
        let cat = ClothingCategory(rawValue: categoryRaw) ?? .tops
        let acc = accessoryTypeRaw.flatMap(AccessoryType.init(rawValue:))
        let parsedSeasons = seasons.compactMap(Season.init(rawValue:))
        let parsedOccasions = occasions.compactMap(Occasion.init(rawValue:))

        return ClothingItem(
            id: id,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            category: cat,
            accessoryType: cat == .accessories ? (acc ?? .other) : nil,
            colorName: colorName,
            colorHex: colorHex,
            seasons: parsedSeasons.isEmpty ? [.allSeason] : parsedSeasons,
            occasions: parsedOccasions,
            customTags: ClothingItem.sanitizedTags(customTags),
            brand: brand,
            purchasePrice: safePrice,
            currencyCode: currencyCode.isEmpty ? "USD" : currencyCode.uppercased(),
            wearCount: max(0, wearCount),
            lastWornDate: lastWornDate,
            isInLaundry: isInLaundry,
            isFavorite: isFavorite,
            imageFilename: imageFilename,
            originalImageFilename: originalImageFilename,
            thumbnailFilename: thumbnailFilename,
            notes: notes,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

public struct OutfitCombinationDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let occasionRaw: String
    public let seasonRaw: String
    public let itemIDs: [UUID]
    public let placements: [CanvasLayerPlacement]
    public let isFavorite: Bool
    public let notes: String
    public let createdAt: Date
    public let updatedAt: Date

    public init(from outfit: OutfitCombination) {
        self.id = outfit.id
        self.name = outfit.name
        self.occasionRaw = outfit.occasionRaw
        self.seasonRaw = outfit.seasonRaw
        self.itemIDs = outfit.itemIDs
        self.placements = outfit.placements
        self.isFavorite = outfit.isFavorite
        self.notes = outfit.notes
        self.createdAt = outfit.createdAt
        self.updatedAt = outfit.updatedAt
    }

    public func toOutfitCombination() -> OutfitCombination {
        OutfitCombination(
            id: id,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            occasion: Occasion(rawValue: occasionRaw) ?? .casual,
            season: Season(rawValue: seasonRaw) ?? .allSeason,
            itemIDs: itemIDs,
            placements: placements.map { $0.clamped() },
            isFavorite: isFavorite,
            notes: notes,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

public struct OutfitLogEntryDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let date: Date
    public let timeSlotRaw: String
    public let outfitID: UUID?
    public let outfitNameSnapshot: String
    public let itemIDs: [UUID]
    public let notes: String
    public let createdAt: Date

    public init(from entry: OutfitLogEntry) {
        self.id = entry.id
        self.date = entry.date
        self.timeSlotRaw = entry.timeSlotRaw
        self.outfitID = entry.outfitID
        self.outfitNameSnapshot = entry.outfitNameSnapshot
        self.itemIDs = entry.itemIDs
        self.notes = entry.notes
        self.createdAt = entry.createdAt
    }

    public func toOutfitLogEntry() -> OutfitLogEntry {
        OutfitLogEntry(
            id: id,
            date: date,
            timeSlot: OutfitTimeSlot(rawValue: timeSlotRaw) ?? .day,
            outfitID: outfitID,
            outfitNameSnapshot: outfitNameSnapshot,
            itemIDs: itemIDs,
            notes: notes,
            createdAt: createdAt
        )
    }
}

public struct PackingListDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let tripName: String
    public let destination: String
    public let startDate: Date
    public let endDate: Date
    public let outfitIDs: [UUID]
    public let extraChecklistItems: [PackingExtraItem]
    public let packedItemIDs: [UUID]
    public let notes: String
    public let createdAt: Date
    public let updatedAt: Date

    public init(from list: PackingList) {
        self.id = list.id
        self.tripName = list.tripName
        self.destination = list.destination
        self.startDate = list.startDate
        self.endDate = list.endDate
        self.outfitIDs = list.outfitIDs
        self.extraChecklistItems = list.extraChecklistItems
        self.packedItemIDs = Array(list.packedItemIDs)
        self.notes = list.notes
        self.createdAt = list.createdAt
        self.updatedAt = list.updatedAt
    }

    public func toPackingList() -> PackingList {
        PackingList(
            id: id,
            tripName: tripName.trimmingCharacters(in: .whitespacesAndNewlines),
            destination: destination,
            startDate: startDate,
            endDate: max(startDate, endDate),
            outfitIDs: outfitIDs,
            extraChecklistItems: extraChecklistItems,
            packedItemIDs: Set(packedItemIDs),
            notes: notes,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

public struct ClosetBackupEnvelope: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let currencyCode: String
    public let items: [ClothingItemDTO]
    public let outfits: [OutfitCombinationDTO]
    public let logs: [OutfitLogEntryDTO]
    public let packingLists: [PackingListDTO]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        currencyCode: String,
        items: [ClothingItemDTO],
        outfits: [OutfitCombinationDTO],
        logs: [OutfitLogEntryDTO],
        packingLists: [PackingListDTO]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.currencyCode = currencyCode
        self.items = items
        self.outfits = outfits
        self.logs = logs
        self.packingLists = packingLists
    }
}

public struct DecodedClosetBackup: Sendable {
    public let exportedAt: Date
    public let currencyCode: String
    public let items: [ClothingItemDTO]
    public let outfits: [OutfitCombinationDTO]
    public let logs: [OutfitLogEntryDTO]
    public let packingLists: [PackingListDTO]

    public init(
        exportedAt: Date,
        currencyCode: String,
        items: [ClothingItemDTO],
        outfits: [OutfitCombinationDTO],
        logs: [OutfitLogEntryDTO],
        packingLists: [PackingListDTO]
    ) {
        self.exportedAt = exportedAt
        self.currencyCode = currencyCode
        self.items = items
        self.outfits = outfits
        self.logs = logs
        self.packingLists = packingLists
    }
}

public enum ClosetBackupError: Error, LocalizedError {
    case invalidBackupFormat
    case writeFailed

    public var errorDescription: String? {
        switch self {
        case .invalidBackupFormat:
            return L10n.tr("The selected file is not a valid ClosetCraft JSON backup.")
        case .writeFailed:
            return L10n.tr("Could not export your wardrobe file.")
        }
    }
}

/// Lossless JSON backup/restore, formula-safe CSV export, and automatic local snapshot protection.
public enum ClosetBackupService {
    private static let latestSnapshotFilename = "latest_snapshot.json"
    private static let previousSnapshotFilename = "previous_snapshot.json"

    /// Always instantiate a fresh `ISO8601DateFormatter` per call (never share a mutable static formatter).
    private static func makeISOFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }

    // MARK: - CSV Export (Formula Injection Safe)

    public static func makeCSVString(
        items: [ClothingItem],
        currencyCode: String
    ) -> String {
        let iso = makeISOFormatter()
        let headers = [
            "ID",
            "Name",
            "Category",
            "AccessoryType",
            "Color",
            "ColorHex",
            "Brand",
            "PurchasePrice",
            "Currency",
            "WearCount",
            "CostPerWear",
            "LastWorn",
            "InLaundry",
            "Seasons",
            "Occasions",
            "CustomTags",
            "Notes"
        ]

        var rows: [String] = [headers.joined(separator: ",")]
        for item in items {
            let cpwString: String
            if let cpw = item.costPerWear {
                cpwString = NSDecimalNumber(decimal: CurrencyFormatting.rounded(cpw, scale: 2)).stringValue
            } else {
                cpwString = ""
            }

            let fields: [String] = [
                item.id.uuidString,
                item.name,
                item.categoryRaw,
                item.accessoryTypeRaw ?? "",
                item.colorName,
                item.colorHex,
                item.brand,
                item.purchasePriceDecimalString,
                item.currencyCode.isEmpty ? currencyCode.uppercased() : item.currencyCode,
                String(max(0, item.wearCount)),
                cpwString,
                item.lastWornDate.map { iso.string(from: $0) } ?? "",
                item.isInLaundry ? "true" : "false",
                item.seasons.map(\.rawValue).joined(separator: "; "),
                item.occasions.map(\.rawValue).joined(separator: "; "),
                item.customTags.joined(separator: "; "),
                item.notes
            ]

            rows.append(fields.map(escapeCSVField).joined(separator: ","))
        }

        return rows.joined(separator: "\r\n")
    }

    public static func writeCSVFile(
        items: [ClothingItem],
        currencyCode: String,
        directory: URL = FileManager.default.temporaryDirectory
    ) throws -> URL {
        let csv = makeCSVString(items: items, currencyCode: currencyCode)
        let stamp = fileTimestamp()
        let url = directory.appendingPathComponent("ClosetCraft-Wardrobe-\(stamp).csv")
        do {
            try csv.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            throw ClosetBackupError.writeFailed
        }
    }

    /// Escapes RFC 4180 CSV delimiters and guards spreadsheet formula injection (`=`, `+`, `-`, `@`, `\t`, `\r`).
    public static func escapeCSVField(_ raw: String) -> String {
        var value = raw
        if let first = value.first,
           first == "=" || first == "+" || first == "-" || first == "@" || first == "\t" || first == "\r" {
            value = "'" + value
        }
        let needsQuotes = value.contains(",")
            || value.contains("\"")
            || value.contains("\n")
            || value.contains("\r")
            || value.hasPrefix("'")
        if needsQuotes {
            let doubled = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(doubled)\""
        }
        return value
    }

    // MARK: - Lossless JSON Backup & Restore

    public static func makeJSONData(
        items: [ClothingItem],
        outfits: [OutfitCombination],
        logs: [OutfitLogEntry],
        packingLists: [PackingList],
        currencyCode: String
    ) throws -> Data {
        let envelope = ClosetBackupEnvelope(
            schemaVersion: 1,
            exportedAt: Date(),
            currencyCode: currencyCode.uppercased(),
            items: items.map(ClothingItemDTO.init(from:)),
            outfits: outfits.map(OutfitCombinationDTO.init(from:)),
            logs: logs.map(OutfitLogEntryDTO.init(from:)),
            packingLists: packingLists.map(PackingListDTO.init(from:))
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(envelope)
    }

    public static func writeJSONFile(
        items: [ClothingItem],
        outfits: [OutfitCombination],
        logs: [OutfitLogEntry],
        packingLists: [PackingList],
        currencyCode: String,
        directory: URL = FileManager.default.temporaryDirectory
    ) throws -> URL {
        let data = try makeJSONData(
            items: items,
            outfits: outfits,
            logs: logs,
            packingLists: packingLists,
            currencyCode: currencyCode
        )
        let stamp = fileTimestamp()
        let url = directory.appendingPathComponent("ClosetCraft-Backup-\(stamp).json")
        do {
            try data.write(to: url, options: [.atomic])
            return url
        } catch {
            throw ClosetBackupError.writeFailed
        }
    }

    /// Decodes a ClosetCraft JSON backup, deduplicating repeated IDs and sanitizing corrupt entries.
    public static func decodeJSONBackup(_ data: Data) throws -> DecodedClosetBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let envelope: ClosetBackupEnvelope
        do {
            envelope = try decoder.decode(ClosetBackupEnvelope.self, from: data)
        } catch {
            throw ClosetBackupError.invalidBackupFormat
        }

        // Deduplicate & sanitize clothing items (drop blank names, clamp negative price & wear count)
        var seenItemIDs = Set<UUID>()
        var cleanItems: [ClothingItemDTO] = []
        for dto in envelope.items {
            let trimmedName = dto.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedName.isEmpty, seenItemIDs.insert(dto.id).inserted else { continue }
            let sanitized = ClothingItemDTO(from: dto.toClothingItem())
            cleanItems.append(sanitized)
        }

        // Deduplicate & sanitize outfits (drop blank names, clamp placements)
        var seenOutfitIDs = Set<UUID>()
        var cleanOutfits: [OutfitCombinationDTO] = []
        for dto in envelope.outfits {
            let trimmedName = dto.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedName.isEmpty, seenOutfitIDs.insert(dto.id).inserted else { continue }
            cleanOutfits.append(OutfitCombinationDTO(from: dto.toOutfitCombination()))
        }

        // Deduplicate logs
        var seenLogIDs = Set<UUID>()
        var cleanLogs: [OutfitLogEntryDTO] = []
        for dto in envelope.logs where seenLogIDs.insert(dto.id).inserted {
            cleanLogs.append(OutfitLogEntryDTO(from: dto.toOutfitLogEntry()))
        }

        // Deduplicate & sanitize packing lists (drop blank trip names)
        var seenPackingIDs = Set<UUID>()
        var cleanPacking: [PackingListDTO] = []
        for dto in envelope.packingLists {
            let trimmedTrip = dto.tripName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedTrip.isEmpty, seenPackingIDs.insert(dto.id).inserted else { continue }
            cleanPacking.append(PackingListDTO(from: dto.toPackingList()))
        }

        return DecodedClosetBackup(
            exportedAt: envelope.exportedAt,
            currencyCode: envelope.currencyCode.isEmpty ? "USD" : envelope.currencyCode.uppercased(),
            items: cleanItems,
            outfits: cleanOutfits,
            logs: cleanLogs,
            packingLists: cleanPacking
        )
    }

    // MARK: - Automatic Local Snapshot Recovery (Protects Against Data Loss on Updates)

    public static func defaultSnapshotsDirectory(fileManager: FileManager = .default) -> URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        return base.appendingPathComponent(AppConstants.snapshotsDirectoryName, isDirectory: true)
    }

    @discardableResult
    public static func saveAutomaticLocalSnapshot(
        items: [ClothingItem],
        outfits: [OutfitCombination],
        logs: [OutfitLogEntry],
        packingLists: [PackingList],
        currencyCode: String,
        directory: URL? = nil,
        fileManager: FileManager = .default
    ) -> Bool {
        // Avoid overwriting a healthy snapshot with an empty closet during accidental wipe
        guard !items.isEmpty || !outfits.isEmpty else { return false }

        let targetDir = directory ?? defaultSnapshotsDirectory(fileManager: fileManager)
        do {
            if !fileManager.fileExists(atPath: targetDir.path) {
                try fileManager.createDirectory(at: targetDir, withIntermediateDirectories: true)
            }

            let data = try makeJSONData(
                items: items,
                outfits: outfits,
                logs: logs,
                packingLists: packingLists,
                currencyCode: currencyCode
            )

            let latestURL = targetDir.appendingPathComponent(latestSnapshotFilename)
            let previousURL = targetDir.appendingPathComponent(previousSnapshotFilename)

            if fileManager.fileExists(atPath: latestURL.path) {
                if fileManager.fileExists(atPath: previousURL.path) {
                    try? fileManager.removeItem(at: previousURL)
                }
                try? fileManager.copyItem(at: latestURL, to: previousURL)
            }

            try data.write(to: latestURL, options: [.atomic])
            return true
        } catch {
            return false
        }
    }

    public static func hasAutomaticLocalSnapshot(
        directory: URL? = nil,
        fileManager: FileManager = .default
    ) -> Bool {
        let targetDir = directory ?? defaultSnapshotsDirectory(fileManager: fileManager)
        let latestURL = targetDir.appendingPathComponent(latestSnapshotFilename)
        let previousURL = targetDir.appendingPathComponent(previousSnapshotFilename)
        return fileManager.fileExists(atPath: latestURL.path) || fileManager.fileExists(atPath: previousURL.path)
    }

    public static func loadLatestAutomaticSnapshot(
        directory: URL? = nil,
        fileManager: FileManager = .default
    ) -> DecodedClosetBackup? {
        let targetDir = directory ?? defaultSnapshotsDirectory(fileManager: fileManager)
        let candidates = [
            targetDir.appendingPathComponent(latestSnapshotFilename),
            targetDir.appendingPathComponent(previousSnapshotFilename)
        ]

        for url in candidates {
            if let data = try? Data(contentsOf: url),
               let decoded = try? decodeJSONBackup(data) {
                return decoded
            }
        }
        return nil
    }

    private static func fileTimestamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }
}
