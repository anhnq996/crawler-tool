import CryptoKit
import XCTest
@testable import PhotoVault

final class PinKeyDerivationTests: XCTestCase {
    private func hexString(_ data: Data) -> String {
        data.map { String(format: "%02x", $0) }.joined()
    }

    func testPBKDF2HMACSHA256MatchesStandardReferenceVectors() throws {
        let v1 = try PinKeyDerivation.pbkdf2HMACSHA256(
            passwordData: Data("password".utf8),
            salt: Data("salt".utf8),
            iterations: 1,
            keyByteCount: 32
        )
        XCTAssertEqual(hexString(v1), "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b")

        let v2 = try PinKeyDerivation.pbkdf2HMACSHA256(
            passwordData: Data("password".utf8),
            salt: Data("salt".utf8),
            iterations: 2,
            keyByteCount: 32
        )
        XCTAssertEqual(hexString(v2), "ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43")

        let v3 = try PinKeyDerivation.pbkdf2HMACSHA256(
            passwordData: Data("password".utf8),
            salt: Data("salt".utf8),
            iterations: 4096,
            keyByteCount: 32
        )
        XCTAssertEqual(hexString(v3), "c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a")

        let v4 = try PinKeyDerivation.pbkdf2HMACSHA256(
            passwordData: Data("258013".utf8),
            salt: Data("aegisvault-salt-01".utf8),
            iterations: 10_000,
            keyByteCount: 32
        )
        XCTAssertEqual(hexString(v4), "050ac1144aea18fa82be247f1de71225e41e4662bcea944f78a121d6b1855f09")
    }

    func testConstantTimeEqualAndKeyBundleUnwrapping() throws {
        let a = Data([0x01, 0x02, 0x03, 0x04])
        let b = Data([0x01, 0x02, 0x03, 0x04])
        let c = Data([0x01, 0x02, 0x03, 0x05])
        let d = Data([0x01, 0x02])

        XCTAssertTrue(PinKeyDerivation.constantTimeEqual(a, b))
        XCTAssertFalse(PinKeyDerivation.constantTimeEqual(a, c))
        XCTAssertFalse(PinKeyDerivation.constantTimeEqual(a, d))

        let masterKey = try PinKeyDerivation.generateMasterVaultKey()
        let bundle = try PinKeyDerivation.createKeyBundle(pin: "4829", masterKey: masterKey, iterations: 10_000)

        let unwrapped = try PinKeyDerivation.verifyAndUnwrapMasterKey(pin: "4829", bundle: bundle)
        XCTAssertEqual(
            unwrapped.withUnsafeBytes { Data($0) },
            masterKey.withUnsafeBytes { Data($0) }
        )

        XCTAssertThrowsError(try PinKeyDerivation.verifyAndUnwrapMasterKey(pin: "4828", bundle: bundle))
    }

    @MainActor
    func testPrimaryAndDecoyKeyIsolationAndCooldownLockout() throws {
        let keychain = InMemoryKeychainStore()
        let baseDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PinAuthTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: baseDir) }

        let crypto = VaultCryptoService(
            baseDirectory: baseDir.appendingPathComponent("Blobs"),
            playbackDirectory: baseDir.appendingPathComponent("Playback")
        )
        let auth = VaultAuthService(
            keychain: keychain,
            cryptoService: crypto,
            derivationIterations: 5_000
        )

        try auth.setupPrimaryPIN("1357", enableBiometricQuickUnlock: false)
        XCTAssertTrue(auth.isPinConfigured)
        XCTAssertTrue(auth.isUnlocked)
        XCTAssertEqual(auth.activeScope, .primary)

        let primaryKey = try XCTUnwrap(auth.activeEncryptionKey)
        let primaryKeyData = primaryKey.withUnsafeBytes { Data($0) }

        // Cannot set Decoy PIN equal to Primary PIN
        XCTAssertThrowsError(try auth.setupDecoyPIN("1357", verifyingPrimaryPIN: "1357")) { error in
            XCTAssertEqual(error as? VaultAuthError, .pinsMustDiffer)
        }

        // Configure distinct Decoy PIN
        let decoyKey = try auth.setupDecoyPIN("9090", verifyingPrimaryPIN: "1357")
        let decoyKeyData = decoyKey.withUnsafeBytes { Data($0) }
        XCTAssertNotEqual(primaryKeyData, decoyKeyData)
        XCTAssertTrue(auth.isDecoyPinConfigured)

        // Change Primary PIN preserves the same Primary Master Vault Key
        try auth.changePrimaryPIN(currentPIN: "1357", newPIN: "2468")
        auth.lockVault()
        XCTAssertFalse(auth.isUnlocked)
        XCTAssertNil(auth.activeEncryptionKey)

        // Old PIN no longer works
        XCTAssertEqual(auth.verifyPINAndUnlock("1357"), .failed)

        // Decoy PIN opens isolated Decoy scope with Decoy key only
        XCTAssertEqual(auth.verifyPINAndUnlock("9090"), .unlockedDecoy)
        XCTAssertEqual(auth.activeScope, .decoy)
        XCTAssertEqual(auth.activeEncryptionKey?.withUnsafeBytes { Data($0) }, decoyKeyData)

        // New Primary PIN opens Primary scope with original Primary key
        auth.lockVault()
        XCTAssertEqual(auth.verifyPINAndUnlock("2468"), .unlockedPrimary)
        XCTAssertEqual(auth.activeScope, .primary)
        XCTAssertEqual(auth.activeEncryptionKey?.withUnsafeBytes { Data($0) }, primaryKeyData)

        // Transient .inactive -> .active without .background must NOT auto-lock
        auth.applyAutoLockIfNeeded(timeout: .immediate)
        XCTAssertTrue(auth.isUnlocked)

        // Real .background -> .active with .immediate MUST lock
        auth.noteDidEnterBackground()
        auth.applyAutoLockIfNeeded(timeout: .immediate)
        XCTAssertFalse(auth.isUnlocked)
        XCTAssertNil(auth.activeEncryptionKey)

        // Verify 5 failed PIN attempts trigger lockout cooldown
        auth.lockVault()
        for attempt in 1...4 {
            XCTAssertEqual(auth.verifyPINAndUnlock("0000"), .failed, "Attempt \(attempt) should fail before cooldown")
        }
        if case .lockedOut(let remaining) = auth.verifyPINAndUnlock("0000") {
            XCTAssertGreaterThan(remaining, 0)
        } else {
            XCTFail("Expected cooldown lockout on 5th consecutive wrong PIN")
        }
    }
}
