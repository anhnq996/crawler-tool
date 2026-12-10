import CryptoKit
import Foundation
import LocalAuthentication
import Observation

public enum VaultUnlockResult: Equatable, Sendable {
    case unlockedPrimary
    case unlockedDecoy
    case failed
    case lockedOut(remainingSeconds: Int)
}

public enum VaultAuthError: LocalizedError, Equatable {
    case invalidPinFormat
    case pinsMustDiffer
    case primaryPinRequired
    case incorrectCurrentPin
    case pinNotConfigured

    public var errorDescription: String? {
        switch self {
        case .invalidPinFormat:
            return L10n.tr("PIN must be 4 to 6 numeric digits.")
        case .pinsMustDiffer:
            return L10n.tr("Decoy PIN must be different from your Primary PIN.")
        case .primaryPinRequired:
            return L10n.tr("Set up a Primary PIN before configuring a Decoy PIN.")
        case .incorrectCurrentPin:
            return L10n.tr("Current Primary PIN is incorrect.")
        case .pinNotConfigured:
            return L10n.tr("No vault PIN has been configured yet.")
        }
    }
}

@MainActor
@Observable
public final class VaultAuthService {
    public static let shared = VaultAuthService()

    public var isPinConfigured: Bool = false
    public var isDecoyPinConfigured: Bool = false
    public var isUnlocked: Bool = false
    public var activeScope: VaultScope = .primary
    public var failedPinCount: Int = 0
    public var cooldownUntil: Date? = nil
    public var isAuthenticatingBiometrics: Bool = false
    public var biometricErrorMessage: String? = nil

    private let keychain: KeychainStoring
    private let cryptoService: VaultCryptoService
    private let derivationIterations: Int

    private var activeMasterKey: SymmetricKey? = nil
    private var backgroundedAt: Date? = nil

    private enum KeychainAccounts {
        static let primaryBundle = "aegisvault.bundle.primary.v1"
        static let decoyBundle = "aegisvault.bundle.decoy.v1"
        static let primaryBiometricKey = "aegisvault.biokey.primary.v1"
    }

    public init(
        keychain: KeychainStoring = SystemKeychainStore.shared,
        cryptoService: VaultCryptoService = .shared,
        derivationIterations: Int = AppConstants.pinDerivationIterations
    ) {
        self.keychain = keychain
        self.cryptoService = cryptoService
        self.derivationIterations = derivationIterations
        reloadConfigurationState()
    }

    public func reloadConfigurationState() {
        let primaryExists = (try? keychain.getData(forAccount: KeychainAccounts.primaryBundle)) != nil
        let decoyExists = (try? keychain.getData(forAccount: KeychainAccounts.decoyBundle)) != nil
        isPinConfigured = primaryExists
        isDecoyPinConfigured = decoyExists
        if !primaryExists {
            isUnlocked = false
            activeScope = .primary
            activeMasterKey = nil
        }
    }

    public var activeEncryptionKey: SymmetricKey? {
        guard isUnlocked else { return nil }
        return activeMasterKey
    }

    public var isDecoyActive: Bool {
        isUnlocked && activeScope == .decoy
    }

    public var remainingCooldownSeconds: Int {
        guard let cooldownUntil else { return 0 }
        let remaining = Int(ceil(cooldownUntil.timeIntervalSinceNow))
        return max(0, remaining)
    }

    public func isValidPinFormat(_ pin: String) -> Bool {
        let digitsOnly = pin.allSatisfy(\.isNumber)
        return digitsOnly && pin.count >= AppConstants.minPinLength && pin.count <= AppConstants.maxPinLength
    }

    // MARK: - Biometrics (LocalAuthentication)

    public var availableBiometryType: LABiometryType {
        let context = LAContext()
        var error: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        return context.biometryType
    }

    public var biometryDisplayName: String {
        switch availableBiometryType {
        case .faceID:
            return L10n.tr("Face ID")
        case .touchID:
            return L10n.tr("Touch ID")
        case .opticID:
            return L10n.tr("Optic ID")
        case .none:
            return L10n.tr("Biometrics")
        @unknown default:
            return L10n.tr("Biometrics")
        }
    }

    public var biometrySymbolName: String {
        switch availableBiometryType {
        case .faceID:
            return "faceid"
        case .touchID:
            return "touchid"
        case .opticID:
            return "opticid"
        case .none:
            return "lock.shield.fill"
        @unknown default:
            return "lock.fill"
        }
    }

    public func canUseBiometrics() -> Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }

    public func hasBiometricKeyStored() -> Bool {
        (try? keychain.getData(forAccount: KeychainAccounts.primaryBiometricKey)) != nil
    }

    // MARK: - PIN Setup & Lifecycle

    public func setupPrimaryPIN(
        _ pin: String,
        enableBiometricQuickUnlock: Bool = false
    ) throws {
        guard isValidPinFormat(pin) else {
            throw VaultAuthError.invalidPinFormat
        }
        if let decoyBundle = loadBundle(account: KeychainAccounts.decoyBundle),
           PinKeyDerivation.matchesPin(pin, bundle: decoyBundle) {
            throw VaultAuthError.pinsMustDiffer
        }

        let masterKey = try PinKeyDerivation.generateMasterVaultKey()
        let bundle = try PinKeyDerivation.createKeyBundle(
            pin: pin,
            masterKey: masterKey,
            iterations: derivationIterations
        )
        try saveBundle(bundle, account: KeychainAccounts.primaryBundle)

        if enableBiometricQuickUnlock {
            try storeBiometricMasterKey(masterKey)
        } else {
            try? keychain.deleteData(forAccount: KeychainAccounts.primaryBiometricKey)
        }

        isPinConfigured = true
        activeScope = .primary
        activeMasterKey = masterKey
        isUnlocked = true
        failedPinCount = 0
        cooldownUntil = nil
    }

    public func changePrimaryPIN(currentPIN: String, newPIN: String) throws {
        guard isValidPinFormat(newPIN) else {
            throw VaultAuthError.invalidPinFormat
        }
        guard let currentBundle = loadBundle(account: KeychainAccounts.primaryBundle) else {
            throw VaultAuthError.pinNotConfigured
        }
        guard let masterKey = try? PinKeyDerivation.verifyAndUnwrapMasterKey(pin: currentPIN, bundle: currentBundle) else {
            throw VaultAuthError.incorrectCurrentPin
        }
        if let decoyBundle = loadBundle(account: KeychainAccounts.decoyBundle),
           PinKeyDerivation.matchesPin(newPIN, bundle: decoyBundle) {
            throw VaultAuthError.pinsMustDiffer
        }

        let updatedBundle = try PinKeyDerivation.createKeyBundle(
            pin: newPIN,
            masterKey: masterKey,
            iterations: derivationIterations
        )
        try saveBundle(updatedBundle, account: KeychainAccounts.primaryBundle)
    }

    @discardableResult
    public func setupDecoyPIN(_ decoyPIN: String, verifyingPrimaryPIN primaryPIN: String) throws -> SymmetricKey {
        guard isValidPinFormat(decoyPIN) else {
            throw VaultAuthError.invalidPinFormat
        }
        guard let primaryBundle = loadBundle(account: KeychainAccounts.primaryBundle) else {
            throw VaultAuthError.primaryPinRequired
        }
        guard PinKeyDerivation.matchesPin(primaryPIN, bundle: primaryBundle) else {
            throw VaultAuthError.incorrectCurrentPin
        }
        guard decoyPIN != primaryPIN else {
            throw VaultAuthError.pinsMustDiffer
        }

        let decoyMasterKey = try PinKeyDerivation.generateMasterVaultKey()
        let decoyBundle = try PinKeyDerivation.createKeyBundle(
            pin: decoyPIN,
            masterKey: decoyMasterKey,
            iterations: derivationIterations
        )
        try saveBundle(decoyBundle, account: KeychainAccounts.decoyBundle)
        isDecoyPinConfigured = true
        return decoyMasterKey
    }

    public func removeDecoyPIN() throws {
        try keychain.deleteData(forAccount: KeychainAccounts.decoyBundle)
        isDecoyPinConfigured = false
        if activeScope == .decoy {
            lockVault()
        }
    }

    public func setBiometricQuickUnlock(enabled: Bool) throws {
        if enabled {
            guard isUnlocked, activeScope == .primary, let masterKey = activeMasterKey else {
                throw VaultCryptoError.missingEncryptionKey
            }
            try storeBiometricMasterKey(masterKey)
        } else {
            try keychain.deleteData(forAccount: KeychainAccounts.primaryBiometricKey)
        }
    }

    public func verifyPINAndUnlock(_ pin: String) -> VaultUnlockResult {
        if remainingCooldownSeconds > 0 {
            return .lockedOut(remainingSeconds: remainingCooldownSeconds)
        }
        cooldownUntil = nil

        if let primaryBundle = loadBundle(account: KeychainAccounts.primaryBundle),
           let primaryKey = try? PinKeyDerivation.verifyAndUnwrapMasterKey(pin: pin, bundle: primaryBundle) {
            activeScope = .primary
            activeMasterKey = primaryKey
            isUnlocked = true
            failedPinCount = 0
            cooldownUntil = nil
            biometricErrorMessage = nil
            return .unlockedPrimary
        }

        if let decoyBundle = loadBundle(account: KeychainAccounts.decoyBundle),
           let decoyKey = try? PinKeyDerivation.verifyAndUnwrapMasterKey(pin: pin, bundle: decoyBundle) {
            // Strictly drop any primary key reference and enter isolated Decoy scope.
            activeScope = .decoy
            activeMasterKey = decoyKey
            isUnlocked = true
            failedPinCount = 0
            cooldownUntil = nil
            biometricErrorMessage = nil
            return .unlockedDecoy
        }

        failedPinCount += 1
        if failedPinCount >= AppConstants.maxFailedAttemptsBeforeCooldown {
            cooldownUntil = Date().addingTimeInterval(AppConstants.cooldownDurationSeconds)
            return .lockedOut(remainingSeconds: Int(AppConstants.cooldownDurationSeconds))
        }
        return .failed
    }

    @discardableResult
    public func authenticateWithBiometrics(reason: String? = nil) async -> Bool {
        guard !isAuthenticatingBiometrics else { return false }
        guard remainingCooldownSeconds == 0 else { return false }
        guard var bioKeyData = try? keychain.getData(forAccount: KeychainAccounts.primaryBiometricKey),
              bioKeyData.count == AppConstants.masterKeyByteCount else {
            return false
        }
        defer { bioKeyData.resetBytes(in: bioKeyData.startIndex..<bioKeyData.endIndex) }

        isAuthenticatingBiometrics = true
        biometricErrorMessage = nil
        defer { isAuthenticatingBiometrics = false }

        let context = LAContext()
        context.localizedCancelTitle = L10n.tr("Use PIN")
        var authError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &authError) else {
            biometricErrorMessage = authError?.localizedDescription
                ?? L10n.tr("Face ID or Touch ID is currently unavailable on this device.")
            return false
        }

        let promptReason = reason ?? L10n.tr("Unlock your encrypted AegisVault media vault.")
        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: promptReason
            )
            if success {
                activeScope = .primary
                activeMasterKey = SymmetricKey(data: bioKeyData)
                isUnlocked = true
                failedPinCount = 0
                cooldownUntil = nil
                biometricErrorMessage = nil
                return true
            }
            return false
        } catch let laError as LAError {
            if laError.code != .userCancel && laError.code != .systemCancel && laError.code != .appCancel && laError.code != .userFallback {
                biometricErrorMessage = laError.localizedDescription
            }
            return false
        } catch {
            biometricErrorMessage = error.localizedDescription
            return false
        }
    }

    public func evaluateSimpleBiometricConfirmation(reason: String) async -> Bool {
        let context = LAContext()
        context.localizedCancelTitle = L10n.tr("Cancel")
        var authError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &authError) else {
            biometricErrorMessage = authError?.localizedDescription
                ?? L10n.tr("Face ID or Touch ID must be enrolled in iOS Settings.")
            return false
        }

        do {
            return try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: reason
            )
        } catch let laError as LAError {
            if laError.code != .userCancel && laError.code != .systemCancel && laError.code != .appCancel {
                biometricErrorMessage = laError.localizedDescription
            }
            return false
        } catch {
            biometricErrorMessage = error.localizedDescription
            return false
        }
    }

    public func lockVault() {
        cryptoService.deleteAllTemporaryPlaybackFiles()
        cryptoService.deleteAllTemporaryExportFiles()
        activeMasterKey = nil
        activeScope = .primary
        isUnlocked = false
    }

    public func noteDidEnterBackground() {
        backgroundedAt = Date()
        cryptoService.deleteAllTemporaryPlaybackFiles()
    }

    public func applyAutoLockIfNeeded(timeout: AutoLockTimeout) {
        guard isPinConfigured, isUnlocked else {
            backgroundedAt = nil
            return
        }
        guard let backgroundedAt else { return }
        defer { self.backgroundedAt = nil }

        if timeout == .immediate {
            lockVault()
            return
        }
        if Date().timeIntervalSince(backgroundedAt) >= TimeInterval(timeout.rawValue) {
            lockVault()
        }
    }

    public func provisionDemoVaultIfNeeded(defaultPIN: String = "2580") throws {
        if !isPinConfigured {
            try setupPrimaryPIN(defaultPIN, enableBiometricQuickUnlock: false)
        } else if !isUnlocked {
            _ = verifyPINAndUnlock(defaultPIN)
        }
    }

    public func wipePrimaryCredentials() throws {
        try keychain.clearAll()
        isPinConfigured = false
        isDecoyPinConfigured = false
        lockVault()
    }

    // MARK: - Private Helpers

    private func saveBundle(_ bundle: PinKeyBundle, account: String) throws {
        let data = try JSONEncoder().encode(bundle)
        try keychain.setData(data, forAccount: account)
    }

    private func loadBundle(account: String) -> PinKeyBundle? {
        guard let data = try? keychain.getData(forAccount: account) else {
            return nil
        }
        return try? JSONDecoder().decode(PinKeyBundle.self, from: data)
    }

    private func storeBiometricMasterKey(_ masterKey: SymmetricKey) throws {
        var rawData = masterKey.withUnsafeBytes { Data($0) }
        defer { rawData.resetBytes(in: rawData.startIndex..<rawData.endIndex) }
        try keychain.setData(rawData, forAccount: KeychainAccounts.primaryBiometricKey)
    }
}
