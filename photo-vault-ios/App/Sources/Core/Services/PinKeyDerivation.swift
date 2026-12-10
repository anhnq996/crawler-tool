import CryptoKit
import Foundation
import Security

public enum PinKeyDerivationError: LocalizedError, Equatable {
    case emptySecret
    case invalidSaltLength
    case invalidIterationCount
    case invalidKeyLength
    case randomGenerationFailed
    case invalidPINOrCorruptedKey
    case invalidKeyBundle

    public var errorDescription: String? {
        switch self {
        case .emptySecret:
            return L10n.tr("PIN or password cannot be empty.")
        case .invalidSaltLength:
            return L10n.tr("Cryptographic salt length is invalid.")
        case .invalidIterationCount:
            return L10n.tr("Key derivation iteration count is invalid.")
        case .invalidKeyLength:
            return L10n.tr("Derived key length must be positive.")
        case .randomGenerationFailed:
            return L10n.tr("Unable to generate secure random bytes.")
        case .invalidPINOrCorruptedKey:
            return L10n.tr("Incorrect PIN or password.")
        case .invalidKeyBundle:
            return L10n.tr("Stored vault key bundle is invalid or damaged.")
        }
    }
}

public struct PinKeyBundle: Codable, Equatable, Sendable {
    public let version: Int
    public let salt: Data
    public let iterations: Int
    public let wrappedMasterKey: Data
    public let verifierTag: Data

    public init(
        version: Int = 1,
        salt: Data,
        iterations: Int,
        wrappedMasterKey: Data,
        verifierTag: Data
    ) {
        self.version = version
        self.salt = salt
        self.iterations = iterations
        self.wrappedMasterKey = wrappedMasterKey
        self.verifierTag = verifierTag
    }
}

public enum PinKeyDerivation {
    private static let verifierContext = Data("aegisvault.pin.verifier.v1".utf8)

    public static func generateRandomBytes(count: Int) throws -> Data {
        guard count > 0 else { throw PinKeyDerivationError.invalidKeyLength }
        var bytes = [UInt8](repeating: 0, count: count)
        defer { bytes.resetBytes(in: bytes.startIndex..<bytes.endIndex) }
        let status = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        guard status == errSecSuccess else {
            throw PinKeyDerivationError.randomGenerationFailed
        }
        return Data(bytes)
    }

    public static func generateMasterVaultKey() throws -> SymmetricKey {
        let bytes = try generateRandomBytes(count: AppConstants.masterKeyByteCount)
        return SymmetricKey(data: bytes)
    }

    /// Standard RFC 8018 PBKDF2 using CryptoKit `HMAC<SHA256>`.
    public static func pbkdf2HMACSHA256(
        passwordData: Data,
        salt: Data,
        iterations: Int,
        keyByteCount: Int = 32
    ) throws -> Data {
        guard !passwordData.isEmpty else { throw PinKeyDerivationError.emptySecret }
        guard !salt.isEmpty else { throw PinKeyDerivationError.invalidSaltLength }
        guard iterations >= 1 else { throw PinKeyDerivationError.invalidIterationCount }
        guard keyByteCount > 0 else { throw PinKeyDerivationError.invalidKeyLength }

        let prfKey = SymmetricKey(data: passwordData)
        let hashLength = 32
        let blockCount = (keyByteCount + hashLength - 1) / hashLength
        var derived = Data()
        derived.reserveCapacity(blockCount * hashLength)

        for blockIndex in 1...blockCount {
            var blockSeed = Data()
            blockSeed.reserveCapacity(salt.count + 4)
            blockSeed.append(salt)
            var bigEndianIndex = UInt32(blockIndex).bigEndian
            withUnsafeBytes(of: &bigEndianIndex) { blockSeed.append(contentsOf: $0) }

            var u = Data(HMAC<SHA256>.authenticationCode(for: blockSeed, using: prfKey))
            var t = u

            if iterations > 1 {
                for _ in 2...iterations {
                    u = Data(HMAC<SHA256>.authenticationCode(for: u, using: prfKey))
                    t.withUnsafeMutableBytes { tBuf in
                        u.withUnsafeBytes { uBuf in
                            guard let tPtr = tBuf.bindMemory(to: UInt8.self).baseAddress,
                                  let uPtr = uBuf.bindMemory(to: UInt8.self).baseAddress else {
                                return
                            }
                            for idx in 0..<hashLength {
                                tPtr[idx] ^= uPtr[idx]
                            }
                        }
                    }
                }
            }

            derived.append(t)
        }

        return derived.prefix(keyByteCount)
    }

    public static func deriveKey(
        secret: String,
        salt: Data,
        iterations: Int = AppConstants.pinDerivationIterations,
        keyByteCount: Int = 32
    ) throws -> SymmetricKey {
        guard var secretData = secret.data(using: .utf8), !secretData.isEmpty else {
            throw PinKeyDerivationError.emptySecret
        }
        defer { secretData.resetBytes(in: secretData.startIndex..<secretData.endIndex) }
        guard salt.count >= 16 else {
            throw PinKeyDerivationError.invalidSaltLength
        }
        guard iterations >= 1_000 else {
            throw PinKeyDerivationError.invalidIterationCount
        }
        var rawKey = try pbkdf2HMACSHA256(
            passwordData: secretData,
            salt: salt,
            iterations: iterations,
            keyByteCount: keyByteCount
        )
        defer { rawKey.resetBytes(in: rawKey.startIndex..<rawKey.endIndex) }
        return SymmetricKey(data: rawKey)
    }

    public static func computeVerifierTag(using kek: SymmetricKey) -> Data {
        Data(HMAC<SHA256>.authenticationCode(for: verifierContext, using: kek))
    }

    public static func constantTimeEqual(_ lhs: Data, _ rhs: Data) -> Bool {
        guard lhs.count == rhs.count else { return false }
        var diff: UInt8 = 0
        lhs.withUnsafeBytes { lBuf in
            rhs.withUnsafeBytes { rBuf in
                let lPtr = lBuf.bindMemory(to: UInt8.self)
                let rPtr = rBuf.bindMemory(to: UInt8.self)
                for index in 0..<lhs.count {
                    diff |= lPtr[index] ^ rPtr[index]
                }
            }
        }
        return diff == 0
    }

    public static func createKeyBundle(
        pin: String,
        masterKey: SymmetricKey,
        iterations: Int = AppConstants.pinDerivationIterations
    ) throws -> PinKeyBundle {
        let salt = try generateRandomBytes(count: AppConstants.saltByteCount)
        let kek = try deriveKey(secret: pin, salt: salt, iterations: iterations)
        var masterData = masterKey.withUnsafeBytes { Data($0) }
        defer { masterData.resetBytes(in: masterData.startIndex..<masterData.endIndex) }
        let sealed = try AES.GCM.seal(masterData, using: kek)
        guard let wrapped = sealed.combined else {
            throw PinKeyDerivationError.invalidKeyBundle
        }
        let tag = computeVerifierTag(using: kek)
        return PinKeyBundle(
            version: 1,
            salt: salt,
            iterations: iterations,
            wrappedMasterKey: wrapped,
            verifierTag: tag
        )
    }

    public static func verifyAndUnwrapMasterKey(
        pin: String,
        bundle: PinKeyBundle
    ) throws -> SymmetricKey {
        guard bundle.version == 1 else {
            throw PinKeyDerivationError.invalidKeyBundle
        }
        let kek = try deriveKey(
            secret: pin,
            salt: bundle.salt,
            iterations: bundle.iterations
        )
        let candidateTag = computeVerifierTag(using: kek)
        guard constantTimeEqual(candidateTag, bundle.verifierTag) else {
            throw PinKeyDerivationError.invalidPINOrCorruptedKey
        }
        do {
            let box = try AES.GCM.SealedBox(combined: bundle.wrappedMasterKey)
            var unwrapped = try AES.GCM.open(box, using: kek)
            defer { unwrapped.resetBytes(in: unwrapped.startIndex..<unwrapped.endIndex) }
            guard unwrapped.count == AppConstants.masterKeyByteCount else {
                throw PinKeyDerivationError.invalidKeyBundle
            }
            return SymmetricKey(data: unwrapped)
        } catch {
            throw PinKeyDerivationError.invalidPINOrCorruptedKey
        }
    }

    public static func matchesPin(_ pin: String, bundle: PinKeyBundle) -> Bool {
        (try? verifyAndUnwrapMasterKey(pin: pin, bundle: bundle)) != nil
    }
}
