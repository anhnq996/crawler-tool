import SwiftData
import SwiftUI

public struct VaultLockScreenView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(PVStoreManager.self) private var storeManager
    @Environment(VaultAuthService.self) private var authService

    @State private var enteredPIN = ""
    @State private var errorMessage: String? = nil
    @State private var didAttemptInitialBiometric = false
    @State private var cooldownRemaining = 0

    public init() {}

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer(minLength: 12)

                ZStack {
                    Circle()
                        .fill(ThemeColors.brandPrimary.opacity(0.16))
                        .frame(width: 84, height: 84)
                    Image(systemName: "lock.shield.fill")
                        .font(.largeTitle.weight(.semibold))
                        .imageScale(.large)
                        .foregroundStyle(ThemeColors.brandAccent)
                        .accessibilityHidden(true)
                }

                PinPadView(
                    pin: $enteredPIN,
                    expectedLength: preferences.preferredPinLength,
                    title: L10n.tr("Unlock AegisVault", locale: locale),
                    subtitle: cooldownRemaining > 0
                        ? L10n.tr("Too many failed attempts. Wait %lld seconds.", locale: locale, arguments: [cooldownRemaining])
                        : L10n.tr("Enter your vault PIN to decrypt your media locally.", locale: locale),
                    errorMessage: errorMessage,
                    showBiometricButton: preferences.biometricUnlockEnabled && authService.hasBiometricKeyStored() && authService.canUseBiometrics(),
                    biometricSymbolName: authService.biometrySymbolName,
                    biometricTitle: authService.biometryDisplayName,
                    isDisabled: cooldownRemaining > 0 || authService.isAuthenticatingBiometrics,
                    onBiometricTap: {
                        Task { @MainActor in
                            await triggerBiometricUnlock()
                        }
                    },
                    onComplete: { pin in
                        handlePinSubmission(pin)
                    }
                )

                Spacer(minLength: 16)
            }
            .padding(20)
        }
        .task {
            cooldownRemaining = authService.remainingCooldownSeconds
            if !didAttemptInitialBiometric &&
                preferences.biometricUnlockEnabled &&
                authService.hasBiometricKeyStored() &&
                authService.canUseBiometrics() &&
                cooldownRemaining == 0 {
                didAttemptInitialBiometric = true
                await triggerBiometricUnlock()
            }
        }
        .task(id: authService.cooldownUntil) {
            await runCooldownCountdown()
        }
    }

    @MainActor
    private func handlePinSubmission(_ pin: String) {
        let result = authService.verifyPINAndUnlock(pin)
        enteredPIN = ""

        switch result {
        case .unlockedPrimary, .unlockedDecoy:
            errorMessage = nil
            cooldownRemaining = 0
            HapticEngine.success()
            VaultSyncService.syncWidgetStatus(
                preferences: preferences,
                authService: authService,
                isPro: storeManager.isPro
            )
        case .failed:
            HapticEngine.error()
            errorMessage = L10n.tr("Incorrect PIN. Attempt logged.", locale: locale)
            recordFailedAttempt(kind: .failedPin, digitCount: pin.count)
        case .lockedOut(let remainingSeconds):
            HapticEngine.error()
            cooldownRemaining = remainingSeconds
            errorMessage = L10n.tr("Security lockout active for %lld seconds.", locale: locale, arguments: [remainingSeconds])
            recordFailedAttempt(kind: .cooldownTriggered, digitCount: pin.count)
        }
    }

    @MainActor
    private func triggerBiometricUnlock() async {
        let success = await authService.authenticateWithBiometrics(
            reason: L10n.tr("Unlock your encrypted AegisVault media vault.", locale: locale)
        )
        if success {
            errorMessage = nil
            HapticEngine.success()
            VaultSyncService.syncWidgetStatus(
                preferences: preferences,
                authService: authService,
                isPro: storeManager.isPro
            )
        } else if let bioErr = authService.biometricErrorMessage, !bioErr.isEmpty {
            errorMessage = bioErr
            recordFailedAttempt(kind: .failedBiometric, digitCount: 0)
        }
    }

    @MainActor
    private func recordFailedAttempt(kind: VaultSecurityEventKind, digitCount: Int) {
        let masked = digitCount > 0 ? String(repeating: "•", count: digitCount) : L10n.tr("Biometric", locale: locale)
        let entry = FailedAccessAttempt(
            eventKind: kind,
            enteredDigitCount: digitCount,
            maskedDetail: masked,
            vaultScope: .primary
        )
        modelContext.insert(entry)
        try? modelContext.save()
    }

    @MainActor
    private func runCooldownCountdown() async {
        while !Task.isCancelled && authService.remainingCooldownSeconds > 0 {
            cooldownRemaining = authService.remainingCooldownSeconds
            do {
                try await Task.sleep(for: .seconds(1))
            } catch {
                return
            }
        }
        if !Task.isCancelled {
            cooldownRemaining = 0
        }
    }
}
