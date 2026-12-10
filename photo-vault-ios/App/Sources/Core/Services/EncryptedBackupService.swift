import CryptoKit
import Foundation
import SwiftData

public enum EncryptedBackupError: LocalizedError, Equatable {
    case weakPassword
    case invalidArchiveHeader
    case unsupportedVersion
    case invalidIterationCount
    case invalidPasswordOrCorruptedArchive
    case missingVaultKey

    public var errorDescription: String? {
        switch self {
        case .weakPassword:
            return L10n.tr("Backup password must be at least %lld characters.", AppConstants.minBackupPasswordLength)
        case .invalidArchiveHeader:
            return L10n.tr("The selected file is not a valid .aegisvault encrypted backup.")
        case .unsupportedVersion:
            return L10n.tr("This .aegisvault archive version is not supported.")
        case .invalidIterationCount:
            return L10n.tr("Archive derivation parameters are outside safe limits.")
        case .invalidPasswordOrCorruptedArchive:
            return L10n.tr("Incorrect backup password or corrupted .aegisvault archive.")
        case .missingVaultKey:
            return L10n.tr("Unlock your primary vault before exporting or restoring backups.")
        }
    }
}

public struct BackupAlbumPayload: Codable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let iconName: String
    public let colorHex: String
    public let sortOrder: Int
    public let createdAt: Date
}

public struct BackupItemPayload: Codable, Hashable, Sendable {
    public let id: UUID
    public let title: String
    public let notes: String
    public let mediaKind: VaultMediaKind
    public let originalExtension: String
    public let byteSize: Int64
    public let durationSeconds: Double
    public let pixelWidth: Int
    public let pixelHeight: Int
    public let isFavorite: Bool
    public let isDemo: Bool
    public let albumID: UUID?
    public let createdAt: Date
    public let updatedAt: Date
    public let blobData: Data
    public let thumbnailData: Data
}

public struct AegisBackupPlaintextArchive: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let albums: [BackupAlbumPayload]
    public let items: [BackupItemPayload]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        albums: [BackupAlbumPayload],
        items: [BackupItemPayload]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.albums = albums
        self.items = items
    }
}

public struct BackupRestoreResult: Equatable, Sendable {
    public let albumsInserted: Int
    public let itemsInserted: Int
    public let exportedAt: Date
}

/// Password-protected `.aegisvault` encrypted archive service:
/// Binary Header (`"AEGISVLT01"` + UInt32 BE iterations + 32-byte salt)
/// authenticated via AES-GCM AAD with a PBKDF2-HMAC-SHA256 derived 256-bit key.
public enum EncryptedBackupService {
    public static let magicHeader = Data("AEGISVLT01".utf8) // 10 bytes
    private static let headerByteCount = 10 + 4 + AppConstants.saltByteCount // 46 bytes

    public static func createEncryptedArchiveData(
        albums: [VaultAlbum],
        items: [VaultItem],
        vaultKey: SymmetricKey,
        backupPassword: String,
        iterations: Int = AppConstants.backupDerivationIterations,
        cryptoService: VaultCryptoService = .shared
    ) throws -> Data {
        guard !backupPassword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              backupPassword.count >= AppConstants.minBackupPasswordLength else {
            throw EncryptedBackupError.weakPassword
        }
        guard iterations >= 1_000 && iterations <= 5_000_000 else {
            throw EncryptedBackupError.invalidIterationCount
        }

        let primaryAlbums = albums.filter { $0.vaultScope == .primary }
        let albumPayloads = primaryAlbums.map { album in
            BackupAlbumPayload(
                id: album.id,
                name: album.name,
                iconName: album.iconName,
                colorHex: album.colorHex,
                sortOrder: album.sortOrder,
                createdAt: album.createdAt
            )
        }

        var itemPayloads: [BackupItemPayload] = []
        for item in items where item.vaultScope == .primary {
            let decryptedBlob = try cryptoService.loadDecryptedData(
                fileName: item.encryptedBlobFileName,
                scope: .primary,
                key: vaultKey
            )
            let decryptedThumb = (try? cryptoService.loadDecryptedData(
                fileName: item.encryptedThumbnailFileName,
                scope: .primary,
                key: vaultKey
            )) ?? Data()

            itemPayloads.append(
                BackupItemPayload(
                    id: item.id,
                    title: item.title,
                    notes: item.notes,
                    mediaKind: item.mediaKind,
                    originalExtension: item.originalExtension,
                    byteSize: Int64(decryptedBlob.count),
                    durationSeconds: item.durationSeconds,
                    pixelWidth: item.pixelWidth,
                    pixelHeight: item.pixelHeight,
                    isFavorite: item.isFavorite,
                    isDemo: item.isDemo,
                    albumID: item.album?.id,
                    createdAt: item.createdAt,
                    updatedAt: item.updatedAt,
                    blobData: decryptedBlob,
                    thumbnailData: decryptedThumb
                )
            )
        }

        let plaintextArchive = AegisBackupPlaintextArchive(
            albums: albumPayloads,
            items: itemPayloads
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let plaintextJSON = try encoder.encode(plaintextArchive)

        let salt = try PinKeyDerivation.generateRandomBytes(count: AppConstants.saltByteCount)
        let derivedKey = try PinKeyDerivation.deriveKey(
            secret: backupPassword,
            salt: salt,
            iterations: iterations
        )

        var header = Data()
        header.reserveCapacity(headerByteCount)
        header.append(magicHeader)
        var beIterations = UInt32(iterations).bigEndian
        withUnsafeBytes(of: &beIterations) { header.append(contentsOf: $0) }
        header.append(salt)

        let sealed = try AES.GCM.seal(plaintextJSON, using: derivedKey, authenticating: header)
        guard let combinedCiphertext = sealed.combined else {
            throw VaultCryptoError.encryptionFailed
        }

        var output = Data()
        output.reserveCapacity(header.count + combinedCiphertext.count)
        output.append(header)
        output.append(combinedCiphertext)
        return output
    }

    public static func decryptArchiveData(
        _ archiveData: Data,
        backupPassword: String
    ) throws -> AegisBackupPlaintextArchive {
        guard !backupPassword.isEmpty else {
            throw EncryptedBackupError.invalidPasswordOrCorruptedArchive
        }
        guard archiveData.count > headerByteCount else {
            throw EncryptedBackupError.invalidArchiveHeader
        }

        let base = archiveData.startIndex
        let magicSlice = Data(archiveData[base..<(base + magicHeader.count)])
        guard magicSlice == magicHeader else {
            throw EncryptedBackupError.invalidArchiveHeader
        }

        let iterOffset = base + 10
        let rawIterations =
            (UInt32(archiveData[iterOffset]) << 24)
            | (UInt32(archiveData[iterOffset + 1]) << 16)
            | (UInt32(archiveData[iterOffset + 2]) << 8)
            | UInt32(archiveData[iterOffset + 3])
        let iterations = Int(rawIterations)
        guard iterations >= 1_000 && iterations <= 5_000_000 else {
            throw EncryptedBackupError.invalidIterationCount
        }

        let salt = Data(archiveData[(base + 14)..<(base + headerByteCount)])
        let header = Data(archiveData[base..<(base + headerByteCount)])
        let ciphertextPayload = Data(archiveData[(base + headerByteCount)..<archiveData.endIndex])

        let derivedKey = try PinKeyDerivation.deriveKey(
            secret: backupPassword,
            salt: salt,
            iterations: iterations
        )

        let plaintextJSON: Data
        do {
            let sealedBox = try AES.GCM.SealedBox(combined: ciphertextPayload)
            plaintextJSON = try AES.GCM.open(sealedBox, using: derivedKey, authenticating: header)
        } catch {
            throw EncryptedBackupError.invalidPasswordOrCorruptedArchive
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded: AegisBackupPlaintextArchive
        do {
            decoded = try decoder.decode(AegisBackupPlaintextArchive.self, from: plaintextJSON)
        } catch {
            throw EncryptedBackupError.invalidPasswordOrCorruptedArchive
        }
        guard decoded.schemaVersion == 1 else {
            throw EncryptedBackupError.unsupportedVersion
        }
        return decoded
    }

    @MainActor
    public static func restoreArchive(
        _ archiveData: Data,
        backupPassword: String,
        into context: ModelContext,
        targetVaultKey: SymmetricKey,
        cryptoService: VaultCryptoService = .shared
    ) throws -> BackupRestoreResult {
        let decoded = try decryptArchiveData(archiveData, backupPassword: backupPassword)

        let existingAlbums = (try? context.fetch(FetchDescriptor<VaultAlbum>())) ?? []
        let existingItems = (try? context.fetch(FetchDescriptor<VaultItem>())) ?? []

        var albumByID: [UUID: VaultAlbum] = [:]
        for album in existingAlbums where album.vaultScope == .primary {
            albumByID[album.id] = album
        }
        let existingItemIDs = Set(existingItems.filter { $0.vaultScope == .primary }.map(\.id))

        var insertedAlbums = 0
        var insertedModels: [VaultAlbum] = []
        var insertedItemModels: [VaultItem] = []
        var writtenFiles: [(blobFileName: String, thumbnailFileName: String)] = []

        do {
            var seenAlbumIDs = Set<UUID>()
            for payload in decoded.albums {
                guard seenAlbumIDs.insert(payload.id).inserted else { continue }
                guard albumByID[payload.id] == nil else { continue }

                let album = VaultAlbum(
                    id: payload.id,
                    name: VaultAlbum.sanitizeName(payload.name),
                    iconName: payload.iconName,
                    colorHex: payload.colorHex,
                    vaultScope: .primary,
                    sortOrder: payload.sortOrder,
                    isDemo: false,
                    createdAt: payload.createdAt
                )
                context.insert(album)
                insertedModels.append(album)
                albumByID[payload.id] = album
                insertedAlbums += 1
            }

            var insertedItems = 0
            var seenItemIDs = Set<UUID>()
            for payload in decoded.items {
                guard seenItemIDs.insert(payload.id).inserted else { continue }
                guard !existingItemIDs.contains(payload.id) else { continue }

                let thumbBytes = payload.thumbnailData.isEmpty ? payload.blobData : payload.thumbnailData
                let files = try cryptoService.saveEncryptedMedia(
                    blobData: payload.blobData,
                    thumbnailData: thumbBytes,
                    itemID: payload.id,
                    scope: .primary,
                    key: targetVaultKey
                )
                writtenFiles.append(files)

                let resolvedAlbum = payload.albumID.flatMap { albumByID[$0] }
                let item = VaultItem(
                    id: payload.id,
                    title: VaultItem.sanitizeTitle(payload.title),
                    notes: payload.notes,
                    mediaKind: payload.mediaKind,
                    vaultScope: .primary,
                    encryptedBlobFileName: files.blobFileName,
                    encryptedThumbnailFileName: files.thumbnailFileName,
                    originalExtension: payload.originalExtension,
                    byteSize: Int64(payload.blobData.count),
                    durationSeconds: payload.durationSeconds,
                    pixelWidth: payload.pixelWidth,
                    pixelHeight: payload.pixelHeight,
                    isFavorite: payload.isFavorite,
                    isDemo: payload.isDemo,
                    createdAt: payload.createdAt,
                    updatedAt: payload.updatedAt,
                    album: resolvedAlbum
                )
                context.insert(item)
                insertedItemModels.append(item)
                insertedItems += 1
            }

            try context.save()
            return BackupRestoreResult(
                albumsInserted: insertedAlbums,
                itemsInserted: insertedItems,
                exportedAt: decoded.exportedAt
            )
        } catch {
            for files in writtenFiles {
                cryptoService.deleteFiles(
                    blobFileName: files.blobFileName,
                    thumbnailFileName: files.thumbnailFileName,
                    scope: .primary
                )
            }
            for item in insertedItemModels {
                context.delete(item)
            }
            for album in insertedModels {
                context.delete(album)
            }
            throw error
        }
    }

    public static func writeTemporaryBackupFile(
        albums: [VaultAlbum],
        items: [VaultItem],
        vaultKey: SymmetricKey,
        backupPassword: String,
        cryptoService: VaultCryptoService = .shared
    ) throws -> URL {
        let data = try createEncryptedArchiveData(
            albums: albums,
            items: items,
            vaultKey: vaultKey,
            backupPassword: backupPassword,
            cryptoService: cryptoService
        )
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        let stamp = formatter.string(from: Date())
        let fileName = "AegisVault-Backup-\(stamp).\(AppConstants.backupFileExtension)"
        return try cryptoService.writeProtectedTemporaryArchive(data, fileName: fileName)
    }
}
