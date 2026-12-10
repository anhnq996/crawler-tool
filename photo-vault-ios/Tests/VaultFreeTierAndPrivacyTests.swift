import CryptoKit
import SwiftData
import XCTest
@testable import PhotoVault

final class VaultFreeTierAndPrivacyTests: XCTestCase {
    @MainActor
    func testFreeTierLimitsAndProFeatureGating() {
        let suiteName = "aegisvault.tests.store.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = PVStoreManager(defaults: defaults)
        store.applyUITestProOverride(false)

        XCTAssertFalse(store.isPro)
        XCTAssertTrue(store.canAddItem(currentNonDemoCount: 0))
        XCTAssertTrue(store.canAddItem(currentNonDemoCount: 49))
        XCTAssertFalse(store.canAddItem(currentNonDemoCount: 50))
        XCTAssertTrue(store.canCreateAlbum(currentNonDemoAlbumCount: 1))
        XCTAssertFalse(store.canCreateAlbum(currentNonDemoAlbumCount: 2))

        XCTAssertFalse(store.canUseVideoVault())
        XCTAssertFalse(store.canUseDecoyVault())
        XCTAssertFalse(store.canUseEncryptedBackup())
        XCTAssertFalse(store.canUseBreakInLog())
        XCTAssertFalse(store.canUseWidgets())

        store.applyUITestProOverride(true)
        XCTAssertTrue(store.canAddItem(currentNonDemoCount: 5_000))
        XCTAssertTrue(store.canCreateAlbum(currentNonDemoAlbumCount: 50))
        XCTAssertTrue(store.canUseVideoVault())
        XCTAssertTrue(store.canUseDecoyVault())
        XCTAssertTrue(store.canUseEncryptedBackup())
        XCTAssertTrue(store.canUseBreakInLog())
        XCTAssertTrue(store.canUseWidgets())
    }

    @MainActor
    func testDecoyResetNeverTouchesPrimaryVaultOrBreakInLogs() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("ScopeIsolationTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: base) }

        let crypto = VaultCryptoService(
            baseDirectory: base.appendingPathComponent("Blobs"),
            playbackDirectory: base.appendingPathComponent("Playback")
        )

        let schema = Schema([VaultAlbum.self, VaultItem.self, FailedAccessAttempt.self])
        let config = ModelConfiguration("scope-iso-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let primaryKey = try PinKeyDerivation.generateMasterVaultKey()
        let decoyKey = try PinKeyDerivation.generateMasterVaultKey()

        let pFiles = try crypto.saveEncryptedMedia(
            blobData: Data("primary".utf8),
            thumbnailData: Data("p-thumb".utf8),
            scope: .primary,
            key: primaryKey
        )
        let dFiles = try crypto.saveEncryptedMedia(
            blobData: Data("decoy".utf8),
            thumbnailData: Data("d-thumb".utf8),
            scope: .decoy,
            key: decoyKey
        )

        let pItem = VaultItem(
            title: "Primary Secret",
            mediaKind: .photo,
            vaultScope: .primary,
            encryptedBlobFileName: pFiles.blobFileName,
            encryptedThumbnailFileName: pFiles.thumbnailFileName
        )
        let dItem = VaultItem(
            title: "Decoy Photo",
            mediaKind: .photo,
            vaultScope: .decoy,
            encryptedBlobFileName: dFiles.blobFileName,
            encryptedThumbnailFileName: dFiles.thumbnailFileName
        )
        let breakIn = FailedAccessAttempt(eventKind: .failedPin, enteredDigitCount: 4, maskedDetail: "••••", vaultScope: .primary)

        context.insert(pItem)
        context.insert(dItem)
        context.insert(breakIn)
        try context.save()

        VaultDeletionHelper.deleteAllInScope(.decoy, in: context, cryptoService: crypto)

        let remainingItems = try context.fetch(FetchDescriptor<VaultItem>())
        XCTAssertEqual(remainingItems.count, 1)
        XCTAssertEqual(remainingItems.first?.vaultScope, .primary)
        XCTAssertTrue(crypto.fileExists(fileName: pFiles.blobFileName, scope: .primary))
        XCTAssertFalse(crypto.fileExists(fileName: dFiles.blobFileName, scope: .decoy))
        XCTAssertEqual(try context.fetch(FetchDescriptor<FailedAccessAttempt>()).count, 1)
    }

    func testDiscreetWidgetSnapshotOmitsPrivateMetadata() throws {
        let snapshot = WidgetSnapshot(
            isPro: true,
            isVaultLocked: true,
            isPinConfigured: true,
            privacyCurtainEnabled: true,
            lastBackupDate: Date(timeIntervalSince1970: 1_796_900_000)
        )
        let encoded = try JSONEncoder().encode(snapshot)
        let jsonObject = try XCTUnwrap(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])

        XCTAssertEqual(Set(jsonObject.keys), [
            "isPro",
            "isVaultLocked",
            "isPinConfigured",
            "privacyCurtainEnabled",
            "lastBackupDate",
            "updatedAt"
        ])
    }
}
