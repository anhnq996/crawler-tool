import Foundation
import LocalAuthentication
import Observation

@MainActor
@Observable
public final class BiometricLockService {
    public static let shared = BiometricLockService()

    public var isLocked: Bool = false
    public var isAuthenticating: Bool = false
    public var errorMessage: String? = nil

    public init() {}

    public var availableBiometryType: LABiometryType {
        let context = LAContext()
        var error: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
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
            return L10n.tr("Device Passcode")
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

    public func canAuthenticateWithDeviceOwner() -> Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }

    public func lockIfNeeded(enabled: Bool, isPro: Bool) {
        guard enabled && isPro else {
            isLocked = false
            return
        }
        isLocked = true
    }

    @discardableResult
    public func authenticate(reason: String? = nil) async -> Bool {
        guard !isAuthenticating else { return false }
        isAuthenticating = true
        errorMessage = nil
        defer { isAuthenticating = false }

        let context = LAContext()
        context.localizedCancelTitle = L10n.tr("Cancel")
        var authError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &authError) else {
            errorMessage = authError?.localizedDescription
                ?? L10n.tr("Face ID, Touch ID, or a device passcode must be configured in iOS Settings.")
            return false
        }

        let promptReason = reason ?? L10n.tr("Unlock your encrypted VaultScan documents.")
        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: promptReason
            )
            if success {
                isLocked = false
                errorMessage = nil
            }
            return success
        } catch let laError as LAError {
            if laError.code != .userCancel && laError.code != .systemCancel && laError.code != .appCancel {
                errorMessage = laError.localizedDescription
            }
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
