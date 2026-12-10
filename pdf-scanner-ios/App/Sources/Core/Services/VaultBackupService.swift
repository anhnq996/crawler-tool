import Foundation
import SwiftData

public struct ScanFolderBackupRecord: Codable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let iconName: String
    public let colorHex: String
    public let sortOrder: Int
    public let createdAt: Date
}

public struct ScannedPageBackupRecord: Codable, Hashable, Sendable {
    public let id: UUID
    public let pageIndex: Int
    public let imageFileName: String
    public let thumbnailFileName: String
    public let filterPreset: ScanFilterPreset
    public let rotationDegrees: Int
    public let ocrText: String
    public let ocrBlocks: [OCRTextBlock]
    public let ocrUpdatedAt: Date?
    public let createdAt: Date
}

public struct ScannedDocumentBackupRecord: Codable, Hashable, Sendable {
    public let id: UUID
    public let title: String
    public let notes: String
    public let tags: [String]
    public let defaultFilter: ScanFilterPreset
    public let isDemo: Bool
    public let isFavorite: Bool
    public let folderID: UUID?
    public let pages: [ScannedPageBackupRecord]
    public let createdAt: Date
    public let updatedAt: Date
}

public struct VaultBackupArchive: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let folders: [ScanFolderBackupRecord]
    public let documents: [ScannedDocumentBackupRecord]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        folders: [ScanFolderBackupRecord],
        documents: [ScannedDocumentBackupRecord]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.folders = folders
        self.documents = documents
    }
}

public struct DecodedVaultBackup: Sendable {
    public let folders: [ScanFolderBackupRecord]
    public let documents: [ScannedDocumentBackupRecord]
    public let exportedAt: Date
}

public enum VaultBackupService {
    public static func makeCSVString(documents: [ScannedDocument]) -> String {
        var rows: [String] = [
            "Title,Folder,Pages,OCR Indexed Pages,OCR Characters,Tags,Favorite,Demo,Created At,Updated At"
        ]

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        for doc in documents {
            let cols = [
                csvEscape(doc.title),
                csvEscape(doc.folder?.name ?? ""),
                String(doc.pages.count),
                String(doc.ocrIndexedPageCount),
                String(doc.totalOCRCharacterCount),
                csvEscape(doc.tags.joined(separator: "; ")),
                doc.isFavorite ? "true" : "false",
                doc.isDemo ? "true" : "false",
                csvEscape(formatter.string(from: doc.createdAt)),
                csvEscape(formatter.string(from: doc.updatedAt))
            ]
            rows.append(cols.joined(separator: ","))
        }

        return rows.joined(separator: "\n")
    }

    public static func makeJSONData(
        folders: [ScanFolder],
        documents: [ScannedDocument]
    ) throws -> Data {
        let folderRecords = folders.map { folder in
            ScanFolderBackupRecord(
                id: folder.id,
                name: folder.name,
                iconName: folder.iconName,
                colorHex: folder.colorHex,
                sortOrder: folder.sortOrder,
                createdAt: folder.createdAt
            )
        }

        let documentRecords = documents.map { doc in
            let pageRecords = doc.sortedPages.map { page in
                ScannedPageBackupRecord(
                    id: page.id,
                    pageIndex: page.pageIndex,
                    imageFileName: page.imageFileName,
                    thumbnailFileName: page.thumbnailFileName,
                    filterPreset: page.filterPreset,
                    rotationDegrees: page.rotationDegrees,
                    ocrText: page.ocrText,
                    ocrBlocks: page.ocrBlocks,
                    ocrUpdatedAt: page.ocrUpdatedAt,
                    createdAt: page.createdAt
                )
            }
            return ScannedDocumentBackupRecord(
                id: doc.id,
                title: doc.title,
                notes: doc.notes,
                tags: doc.tags,
                defaultFilter: doc.defaultFilter,
                isDemo: doc.isDemo,
                isFavorite: doc.isFavorite,
                folderID: doc.folder?.id,
                pages: pageRecords,
                createdAt: doc.createdAt,
                updatedAt: doc.updatedAt
            )
        }

        let archive = VaultBackupArchive(folders: folderRecords, documents: documentRecords)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    public static func decodeJSONBackup(_ data: Data) throws -> DecodedVaultBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let archive = try decoder.decode(VaultBackupArchive.self, from: data)

        var seenFolderIDs = Set<UUID>()
        var cleanFolders: [ScanFolderBackupRecord] = []
        for folder in archive.folders {
            guard seenFolderIDs.insert(folder.id).inserted else { continue }
            cleanFolders.append(
                ScanFolderBackupRecord(
                    id: folder.id,
                    name: ScanFolder.sanitizeName(folder.name),
                    iconName: folder.iconName.isEmpty ? "folder.fill" : folder.iconName,
                    colorHex: folder.colorHex.isEmpty ? "#1D4ED8" : folder.colorHex,
                    sortOrder: folder.sortOrder,
                    createdAt: folder.createdAt
                )
            )
        }

        var seenDocIDs = Set<UUID>()
        var cleanDocs: [ScannedDocumentBackupRecord] = []
        for doc in archive.documents {
            guard seenDocIDs.insert(doc.id).inserted else { continue }
            var seenPageIDs = Set<UUID>()
            var cleanPages: [ScannedPageBackupRecord] = []
            for page in doc.pages.sorted(by: { $0.pageIndex < $1.pageIndex }) {
                guard seenPageIDs.insert(page.id).inserted else { continue }
                let safeImage = URL(fileURLWithPath: page.imageFileName).lastPathComponent
                let safeThumb = URL(fileURLWithPath: page.thumbnailFileName).lastPathComponent
                cleanPages.append(
                    ScannedPageBackupRecord(
                        id: page.id,
                        pageIndex: cleanPages.count,
                        imageFileName: safeImage,
                        thumbnailFileName: safeThumb.isEmpty ? safeImage : safeThumb,
                        filterPreset: page.filterPreset,
                        rotationDegrees: ScannedPage.normalizedRotation(page.rotationDegrees),
                        ocrText: page.ocrText,
                        ocrBlocks: page.ocrBlocks,
                        ocrUpdatedAt: page.ocrUpdatedAt,
                        createdAt: page.createdAt
                    )
                )
            }

            cleanDocs.append(
                ScannedDocumentBackupRecord(
                    id: doc.id,
                    title: ScannedDocument.sanitizeTitle(doc.title),
                    notes: doc.notes,
                    tags: ScannedDocument.cleanTags(doc.tags),
                    defaultFilter: doc.defaultFilter,
                    isDemo: doc.isDemo,
                    isFavorite: doc.isFavorite,
                    folderID: doc.folderID,
                    pages: cleanPages,
                    createdAt: doc.createdAt,
                    updatedAt: doc.updatedAt
                )
            )
        }

        return DecodedVaultBackup(
            folders: cleanFolders,
            documents: cleanDocs,
            exportedAt: archive.exportedAt
        )
    }

    @MainActor
    @discardableResult
    public static func restore(
        _ backup: DecodedVaultBackup,
        into context: ModelContext
    ) -> (foldersInserted: Int, documentsInserted: Int) {
        let existingFolders = (try? context.fetch(FetchDescriptor<ScanFolder>())) ?? []
        let existingDocs = (try? context.fetch(FetchDescriptor<ScannedDocument>())) ?? []

        var folderByID: [UUID: ScanFolder] = [:]
        for folder in existingFolders {
            folderByID[folder.id] = folder
        }
        let existingDocIDs = Set(existingDocs.map(\.id))

        var insertedFolders = 0
        for record in backup.folders where folderByID[record.id] == nil {
            let folder = ScanFolder(
                id: record.id,
                name: record.name,
                iconName: record.iconName,
                colorHex: record.colorHex,
                sortOrder: record.sortOrder,
                createdAt: record.createdAt
            )
            context.insert(folder)
            folderByID[record.id] = folder
            insertedFolders += 1
        }

        var insertedDocs = 0
        for record in backup.documents where !existingDocIDs.contains(record.id) {
            let resolvedFolder = record.folderID.flatMap { folderByID[$0] }
            let doc = ScannedDocument(
                id: record.id,
                title: record.title,
                notes: record.notes,
                tags: record.tags,
                defaultFilter: record.defaultFilter,
                isDemo: record.isDemo,
                isFavorite: record.isFavorite,
                createdAt: record.createdAt,
                updatedAt: record.updatedAt,
                folder: resolvedFolder
            )
            context.insert(doc)

            for pageRec in record.pages {
                let page = ScannedPage(
                    id: pageRec.id,
                    pageIndex: pageRec.pageIndex,
                    imageFileName: pageRec.imageFileName,
                    thumbnailFileName: pageRec.thumbnailFileName,
                    filterPreset: pageRec.filterPreset,
                    rotationDegrees: pageRec.rotationDegrees,
                    ocrText: pageRec.ocrText,
                    ocrBlocks: pageRec.ocrBlocks,
                    ocrUpdatedAt: pageRec.ocrUpdatedAt,
                    createdAt: pageRec.createdAt,
                    document: doc
                )
                context.insert(page)
                doc.pages.append(page)
            }
            insertedDocs += 1
        }

        try? context.save()
        return (insertedFolders, insertedDocs)
    }

    public static func writeTemporaryCSV(documents: [ScannedDocument]) throws -> URL {
        let csv = makeCSVString(documents: documents)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("VaultScan-Index-\(Int(Date().timeIntervalSince1970)).csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    public static func writeTemporaryJSON(
        folders: [ScanFolder],
        documents: [ScannedDocument]
    ) throws -> URL {
        let data = try makeJSONData(folders: folders, documents: documents)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("VaultScan-Metadata-\(Int(Date().timeIntervalSince1970)).json")
        try data.write(to: url, atomically: true)
        return url
    }

    public static func csvEscape(_ raw: String) -> String {
        var sanitized = raw
        if let first = sanitized.first, ["=", "+", "-", "@", "\t", "\r"].contains(String(first)) {
            sanitized = "'" + sanitized
        }
        let escaped = sanitized.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }
}
