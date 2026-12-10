import CryptoKit
import SwiftData
import XCTest
@testable import PhotoVault

final class EncryptedBackupTests: XCTestCase {
    private var sourceDir: URL!
    private var destDir: URL!
    private var sourceCrypto: VaultCryptoService!
    private var destCrypto: VaultCryptoService!

    override func setUpWithError() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("EncryptedBackupTests-\(UUID().uuidString)", isDirectory: true)
        sourceDir = base.appendingPathComponent("Source", isDirectory: true)
        destDir = base.appendingPathComponent("Dest", isDirectory: true)
        sourceCrypto = VaultCryptoService(
            baseDirectory: sourceDir.appendingPathComponent("Blobs"),
            playbackDirectory: sourceDir.appendingPathComponent("Playback")
        )
        destCrypto = VaultCryptoService(
            baseDirectory: destDir.appendingPathComponent("Blobs"),
            playbackDirectory: destDir.appendingPathComponent("Playback")
        )
    }

    override func tearDownWithError() throws {
        if let parent = sourceDir?.deletingLastPathComponent() {
            try? FileManager.default.removeItem(at: parent)
        }
    }

    @MainActor
    func testEncryptedBackupRoundTripAcrossDistinctDevicesAndKeys() throws {
        let schema = Schema([VaultAlbum.self, VaultItem.self, FailedAccessAttempt.self])
        let sourceConfig = ModelConfiguration("backup-src-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let sourceContainer = try ModelContainer(for: schema, configurations: [sourceConfig])
        let sourceContext = sourceContainer.mainContext

        let sourceKey = try PinKeyDerivation.generateMasterVaultKey()
        let decoyKey = try PinKeyDerivation.generateMasterVaultKey()

        let primaryAlbum = VaultAlbum(name: "Tax Docs", iconName: "doc.text.fill", colorHex: "#0284C7", vaultScope: .primary)
        let decoyAlbum = VaultAlbum(name: "Decoy Vacation", vaultScope: .decoy)
        sourceContext.insert(primaryAlbum)
        sourceContext.insert(decoyAlbum)

        let secretBlob = Data("CONFIDENTIAL-PASSPORT-SCAN-BYTES".utf8)
        let secretThumb = Data("SECRET-THUMB".utf8)
        let primaryItemID = UUID()
        let primaryFiles = try sourceCrypto.saveEncryptedMedia(
            blobData: secretBlob,
            thumbnailData: secretThumb,
            itemID: primaryItemID,
            scope: .primary,
            key: sourceKey
        )
        let primaryItem = VaultItem(
            id: primaryItemID,
            title: "Passport 2026",
            notes: "Renewed in March",
            mediaKind: .pdf,
            vaultScope: .primary,
            encryptedBlobFileName: primaryFiles.blobFileName,
            encryptedThumbnailFileName: primaryFiles.thumbnailFileName,
            originalExtension: "pdf",
            byteSize: Int64(secretBlob.count),
            isFavorite: true,
            album: primaryAlbum
        )
        sourceContext.insert(primaryItem)

        // Add a decoy item that must NEVER leak into primary backup archive
        let decoyItemID = UUID()
        let decoyFiles = try sourceCrypto.saveEncryptedMedia(
            blobData: Data("DECOY-PHOTO".utf8),
            thumbnailData: Data("DECOY-THUMB".utf8),
            itemID: decoyItemID,
            scope: .decoy,
            key: decoyKey
        )
        let decoyItem = VaultItem(
            id: decoyItemID,
            title: "Coffee Cup",
            mediaKind: .photo,
            vaultScope: .decoy,
            encryptedBlobFileName: decoyFiles.blobFileName,
            encryptedThumbnailFileName: decoyFiles.thumbnailFileName,
            byteSize: 11,
            album: decoyAlbum
        )
        sourceContext.insert(decoyItem)
        try sourceContext.save()

        let archiveData = try EncryptedBackupService.createEncryptedArchiveData(
            albums: [primaryAlbum, decoyAlbum],
            items: [primaryItem, decoyItem],
            vaultKey: sourceKey,
            backupPassword: "StrongBackupPassword99",
            iterations: 5_000,
            cryptoService: sourceCrypto
        )

        XCTAssertEqual(archiveData.prefix(10), EncryptedBackupService.magicHeader)

        // Wrong password fails
        XCTAssertThrowsError(
            try EncryptedBackupService.decryptArchiveData(archiveData, backupPassword: "WrongPassword99")
        ) { error in
            XCTAssertEqual(error as? EncryptedBackupError, .invalidPasswordOrCorruptedArchive)
        }

        // Tampering with authenticated header (salt byte) fails AES-GCM AAD verification
        var tamperedArchive = archiveData
        tamperedArchive[20] ^= 0x01
        XCTAssertThrowsError(
            try EncryptedBackupService.decryptArchiveData(tamperedArchive, backupPassword: "StrongBackupPassword99")
        ) { error in
            XCTAssertEqual(error as? EncryptedBackupError, .invalidPasswordOrCorruptedArchive)
        }

        // Restore onto a completely separate device/key/container
        let destConfig = ModelConfiguration("backup-dst-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let destContainer = try ModelContainer(for: schema, configurations: [destConfig])
        let destContext = destContainer.mainContext
        let destKey = try PinKeyDerivation.generateMasterVaultKey()

        let restoreResult = try EncryptedBackupService.restoreArchive(
            archiveData,
            backupPassword: "StrongBackupPassword99",
            into: destContext,
            targetVaultKey: destKey,
            cryptoService: destCrypto
        )

        XCTAssertEqual(restoreResult.albumsInserted, 1)
        XCTAssertEqual(restoreResult.itemsInserted, 1)

        let restoredItems = try destContext.fetch(FetchDescriptor<VaultItem>())
        XCTAssertEqual(restoredItems.count, 1)
        let restored = try XCTUnwrap(restoredItems.first)
        XCTAssertEqual(restored.title, "Passport 2026")
        XCTAssertEqual(restored.album?.name, "Tax Docs")
        XCTAssertTrue(restored.isFavorite)

        // Verify media is now encrypted with destKey on destination sandbox
        let decryptedOnDest = try destCrypto.loadDecryptedData(
            fileName: restored.encryptedBlobFileName,
            scope: .primary,
            key: destKey
        )
        XCTAssertEqual(decryptedOnDest, secretBlob)
        XCTAssertThrowsError(
            try destCrypto.loadDecryptedData(
                fileName: restored.encryptedBlobFileName,
                scope: .primary,
                key: sourceKey
            )
        )

        // Idempotent repeat restore deduplicates existing UUIDs
        let repeatResult = try EncryptedBackupService.restoreArchive(
            archiveData,
            backupPassword: "StrongBackupPassword99",
            into: destContext,
            targetVaultKey: destKey,
            cryptoService: destCrypto
        )
        XCTAssertEqual(repeatResult.albumsInserted, 0)
        XCTAssertEqual(repeatResult.itemsInserted, 0)
    }

    func testWeakPasswordAndInvalidHeaderRejected() throws {
        let key = try PinKeyDerivation.generateMasterVaultKey()
        XCTAssertThrowsError(
            try EncryptedBackupService.createEncryptedArchiveData(
                albums: [],
                items: [],
                vaultKey: key,
                backupPassword: "short",
                iterations: 5_000,
                cryptoService: sourceCrypto
            )
        ) { error in
            XCTAssertEqual(error as? EncryptedBackupError, .weakPassword)
        }

        XCTAssertThrowsError(
            try EncryptedBackupService.createEncryptedArchiveData(
                albums: [],
                items: [],
                vaultKey: key,
                backupPassword: "        ",
                iterations: 5_000,
                cryptoService: sourceCrypto
            )
        ) { error in
            XCTAssertEqual(error as? EncryptedBackupError, .weakPassword)
        }

        XCTAssertThrowsError(
            try EncryptedBackupService.decryptArchiveData(
                Data("NOT_AN_AEGISVAULT_ARCHIVE_AT_ALL_0123456789_PAYLOAD".utf8),
                backupPassword: "StrongBackupPassword99"
            )
        ) { error in
            XCTAssertEqual(error as? EncryptedBackupError, .invalidArchiveHeader)
        }
    }

    func testUnalignedArchiveSliceParsesSafely() throws {
        let key = try PinKeyDerivation.generateMasterVaultKey()
        let archive = try EncryptedBackupService.createEncryptedArchiveData(
            albums: [],
            items: [],
            vaultKey: key,
            backupPassword: "StrongBackupPassword99",
            iterations: 5_000,
            cryptoService: sourceCrypto
        )

        // Prepend 3 bytes and slice so subData.startIndex == 3 (non-4-byte aligned)
        var padded = Data([0x01, 0x02, 0x03])
        padded.append(archive)
        let unalignedSlice = padded.dropFirst(3)

        let payload = try EncryptedBackupService.decryptArchiveData(
            unalignedSlice,
            backupPassword: "StrongBackupPassword99"
        )
        XCTAssertEqual(payload.schemaVersion, 1)
        XCTAssertTrue(payload.items.isEmpty)
    }
}
