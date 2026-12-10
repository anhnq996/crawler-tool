import CryptoKit
import SwiftData
import XCTest
@testable import PhotoVault

final class VaultCryptoTests: XCTestCase {
    private var tempRoot: URL!
    private var tempPlayback: URL!
    private var tempExports: URL!
    private var cryptoService: VaultCryptoService!

    override func setUpWithError() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("VaultCryptoTests-\(UUID().uuidString)", isDirectory: true)
        tempRoot = base.appendingPathComponent("Blobs", isDirectory: true)
        tempPlayback = base.appendingPathComponent("Playback", isDirectory: true)
        tempExports = base.appendingPathComponent("Exports", isDirectory: true)
        cryptoService = VaultCryptoService(
            baseDirectory: tempRoot,
            playbackDirectory: tempPlayback,
            exportDirectory: tempExports
        )
    }

    override func tearDownWithError() throws {
        if let parent = tempRoot?.deletingLastPathComponent() {
            try? FileManager.default.removeItem(at: parent)
        }
    }

    func testAESGCMBlobAndThumbnailRoundTripAndWrongKeyRejection() throws {
        let keyA = try PinKeyDerivation.generateMasterVaultKey()
        let keyB = try PinKeyDerivation.generateMasterVaultKey()

        let blobPlain = Data("sensitive-full-resolution-photo-bytes-0123456789".utf8)
        let thumbPlain = Data("sensitive-thumbnail-bytes".utf8)
        let itemID = UUID()

        let saved = try cryptoService.saveEncryptedMedia(
            blobData: blobPlain,
            thumbnailData: thumbPlain,
            itemID: itemID,
            scope: .primary,
            key: keyA
        )

        XCTAssertTrue(cryptoService.fileExists(fileName: saved.blobFileName, scope: .primary))
        XCTAssertTrue(cryptoService.fileExists(fileName: saved.thumbnailFileName, scope: .primary))
        XCTAssertFalse(cryptoService.fileExists(fileName: saved.blobFileName, scope: .decoy))

        // Verify stored ciphertext on disk is NOT plaintext
        let diskURL = try cryptoService.encryptedFileURL(fileName: saved.blobFileName, scope: .primary)
        let rawCiphertext = try Data(contentsOf: diskURL)
        XCTAssertNotEqual(rawCiphertext, blobPlain)
        XCTAssertNil(String(data: rawCiphertext, encoding: .utf8)?.range(of: "sensitive-full-resolution"))

        // Decrypt with correct key succeeds
        let decryptedBlob = try cryptoService.loadDecryptedData(
            fileName: saved.blobFileName,
            scope: .primary,
            key: keyA
        )
        let decryptedThumb = try cryptoService.loadDecryptedData(
            fileName: saved.thumbnailFileName,
            scope: .primary,
            key: keyA
        )
        XCTAssertEqual(decryptedBlob, blobPlain)
        XCTAssertEqual(decryptedThumb, thumbPlain)

        // Decrypt with wrong key fails
        XCTAssertThrowsError(
            try cryptoService.loadDecryptedData(fileName: saved.blobFileName, scope: .primary, key: keyB)
        )

        // Tampering with ciphertext fails AES-GCM authentication tag
        var tampered = rawCiphertext
        tampered[tampered.count - 1] ^= 0xFF
        try tampered.write(to: diskURL, options: [.atomic])
        XCTAssertThrowsError(
            try cryptoService.loadDecryptedData(fileName: saved.blobFileName, scope: .primary, key: keyA)
        )
    }

    func testSanitizedFileNameRejectsPathTraversal() {
        XCTAssertThrowsError(try cryptoService.sanitizedFileName("../secret.enc"))
        XCTAssertThrowsError(try cryptoService.sanitizedFileName("dir/file.enc"))
        XCTAssertThrowsError(try cryptoService.sanitizedFileName("dir\\file.enc"))
        XCTAssertThrowsError(try cryptoService.sanitizedFileName("."))
        XCTAssertThrowsError(try cryptoService.sanitizedFileName(".."))
        XCTAssertThrowsError(try cryptoService.sanitizedFileName("   "))
        XCTAssertNoThrow(try cryptoService.sanitizedFileName("A1B2C3D4-thumb.enc"))
    }

    @MainActor
    func testCascadeDeletionRemovesBothEncryptedBlobAndThumbnail() throws {
        let schema = Schema([VaultAlbum.self, VaultItem.self, FailedAccessAttempt.self])
        let config = ModelConfiguration("crypto-cascade-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let key = try PinKeyDerivation.generateMasterVaultKey()
        let album = VaultAlbum(name: "Passports", vaultScope: .primary)
        context.insert(album)

        let itemID = UUID()
        let files = try cryptoService.saveEncryptedMedia(
            blobData: Data("passport-image".utf8),
            thumbnailData: Data("passport-thumb".utf8),
            itemID: itemID,
            scope: .primary,
            key: key
        )
        let item = VaultItem(
            id: itemID,
            title: "Passport",
            mediaKind: .photo,
            vaultScope: .primary,
            encryptedBlobFileName: files.blobFileName,
            encryptedThumbnailFileName: files.thumbnailFileName,
            byteSize: 14,
            album: album
        )
        context.insert(item)
        try context.save()

        XCTAssertTrue(cryptoService.fileExists(fileName: files.blobFileName, scope: .primary))
        XCTAssertTrue(cryptoService.fileExists(fileName: files.thumbnailFileName, scope: .primary))

        VaultDeletionHelper.deleteAlbum(
            album,
            deleteContainedItems: true,
            in: context,
            cryptoService: cryptoService
        )

        XCTAssertFalse(cryptoService.fileExists(fileName: files.blobFileName, scope: .primary))
        XCTAssertFalse(cryptoService.fileExists(fileName: files.thumbnailFileName, scope: .primary))
        XCTAssertEqual(try context.fetch(FetchDescriptor<VaultItem>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<VaultAlbum>()).count, 0)
    }

    func testTemporaryVideoPlaybackFileCleanup() throws {
        let key = try PinKeyDerivation.generateMasterVaultKey()
        let videoBytes = Data([0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70])
        let files = try cryptoService.saveEncryptedMedia(
            blobData: videoBytes,
            thumbnailData: Data("thumb".utf8),
            scope: .primary,
            key: key
        )

        let item = VaultItem(
            title: "Private Clip",
            mediaKind: .video,
            vaultScope: .primary,
            encryptedBlobFileName: files.blobFileName,
            encryptedThumbnailFileName: files.thumbnailFileName,
            originalExtension: "mp4",
            byteSize: Int64(videoBytes.count)
        )

        let tempURL = try cryptoService.createTemporaryPlaybackFile(for: item, key: key)
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempURL.path))
        XCTAssertEqual(try Data(contentsOf: tempURL), videoBytes)

        cryptoService.deleteAllTemporaryPlaybackFiles()
        XCTAssertFalse(FileManager.default.fileExists(atPath: tempURL.path))
    }

    func testTemporaryExportFileSanitizationAndCleanup() throws {
        let key = try PinKeyDerivation.generateMasterVaultKey()
        let photoBytes = Data("exported-photo-payload".utf8)
        let files = try cryptoService.saveEncryptedMedia(
            blobData: photoBytes,
            thumbnailData: Data("thumb".utf8),
            scope: .primary,
            key: key
        )

        let item = VaultItem(
            title: "../Passport..2026:Scan",
            mediaKind: .photo,
            vaultScope: .primary,
            encryptedBlobFileName: files.blobFileName,
            encryptedThumbnailFileName: files.thumbnailFileName,
            originalExtension: "jpg",
            byteSize: Int64(photoBytes.count)
        )

        let exportURL = try cryptoService.createTemporaryExportFile(
            for: item,
            key: key,
            includeShortIDSuffix: true
        )
        XCTAssertTrue(FileManager.default.fileExists(atPath: exportURL.path))
        XCTAssertEqual(exportURL.deletingLastPathComponent(), tempExports)
        XCTAssertEqual(try Data(contentsOf: exportURL), photoBytes)

        cryptoService.deleteAllTemporaryExportFiles()
        XCTAssertFalse(FileManager.default.fileExists(atPath: exportURL.path))
    }
}
