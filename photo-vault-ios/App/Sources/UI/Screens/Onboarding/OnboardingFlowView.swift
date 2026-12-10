import SwiftData
import SwiftUI

public struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(PVStoreManager.self) private var storeManager
    @Environment(VaultAuthService.self) private var authService

    @State private var currentPage = 0
    @State private var selectedPinLength = 4
    @State private var firstPin = ""
    @State private var confirmPin = ""
    @State private var isConfirmingPin = false
    @State private var enableBiometrics = true
    @State private var pinErrorMessage: String? = nil
    @State private var isStarting = false

    public init() {}

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(L10n.tr("Try Demo Vault", locale: locale)) {
                        HapticEngine.impact(.light)
                        launchDemoVault()
                    }
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.brandAccent)
                    .disabled(isStarting)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                TabView(selection: $currentPage) {
                    welcomePage.tag(0)
                    featuresPage.tag(1)
                    setupPinPage.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))

                if currentPage < 2 {
                    VStack(spacing: 12) {
                        Button {
                            HapticEngine.impact(.light)
                            if reduceMotion {
                                currentPage += 1
                            } else {
                                withAnimation {
                                    currentPage += 1
                                }
                            }
                        } label: {
                            Text(L10n.tr("Continue", locale: locale))
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .disabled(isStarting)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 28)
                }
            }
        }
        .onAppear {
            selectedPinLength = preferences.preferredPinLength
            enableBiometrics = authService.canUseBiometrics()
        }
    }

    private var welcomePage: some View {
        VStack(spacing: 24) {
            Spacer()
            ZStack {
                Circle()
                    .fill(ThemeColors.brandPrimary.opacity(0.16))
                    .frame(width: 120, height: 120)
                Image(systemName: "lock.shield.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandAccent)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Private Photo Vault. Zero Subscriptions Required.", locale: locale))
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Every photo, video, and PDF is sealed inside your sandbox with AES-256-GCM encryption and FileProtectionType.complete — zero cloud servers, zero tracking, zero ads.", locale: locale))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .padding(.horizontal, 8)
            }
            Spacer()
        }
        .padding(24)
    }

    private var featuresPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text(L10n.tr("Built to Solve Every Vault Frustration", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(ThemeColors.textPrimary)

            onboardingRow(
                icon: "eye.slash.fill",
                color: ThemeColors.shieldEmerald,
                title: L10n.tr("Instant App-Switcher Privacy Curtain", locale: locale),
                detail: L10n.tr("Covers the entire screen with a solid opaque shield the instant you leave the app — never leaking blurred snapshots in App Switcher.", locale: locale)
            )
            onboardingRow(
                icon: "externaldrive.badge.checkmark",
                color: ThemeColors.brandAccent,
                title: L10n.tr("Encrypted .aegisvault Backup & Restore", locale: locale),
                detail: L10n.tr("Export a password-protected encrypted archive to Files or iCloud Drive so upgrading or servicing your iPhone never costs you a memory.", locale: locale)
            )
            onboardingRow(
                icon: "theatermasks.fill",
                color: ThemeColors.amberWarning,
                title: L10n.tr("Dual-Vault Decoy PIN & Pay-Once Pro", locale: locale),
                detail: L10n.tr("50 encrypted items stay free forever with 0 ads. Upgrade once for Decoy PIN, Video Vault, unlimited items, and backups.", locale: locale)
            )
            Spacer()
        }
        .padding(24)
    }

    private var setupPinPage: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker(L10n.tr("PIN Length", locale: locale), selection: $selectedPinLength) {
                    Text(L10n.tr("4 Digits", locale: locale)).tag(4)
                    Text(L10n.tr("6 Digits", locale: locale)).tag(6)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 240)
                .disabled(isStarting || isConfirmingPin)
                .onChange(of: selectedPinLength) { _, _ in
                    firstPin = ""
                    confirmPin = ""
                    isConfirmingPin = false
                    pinErrorMessage = nil
                }

                if authService.canUseBiometrics() {
                    Toggle(
                        L10n.tr("Enable %@ Quick Unlock", locale: locale, arguments: [authService.biometryDisplayName]),
                        isOn: $enableBiometrics
                    )
                    .font(AppTypography.cardTitle)
                    .padding(.horizontal, 20)
                    .disabled(isStarting)
                }

                PinPadView(
                    pin: isConfirmingPin ? $confirmPin : $firstPin,
                    expectedLength: selectedPinLength,
                    title: isConfirmingPin
                        ? L10n.tr("Confirm Vault PIN", locale: locale)
                        : L10n.tr("Create Primary PIN", locale: locale),
                    subtitle: isConfirmingPin
                        ? L10n.tr("Re-enter your PIN to seal your AES-256 master key.", locale: locale)
                        : L10n.tr("Derives your 256-bit Keychain-wrapped vault key via 100,000 HMAC-SHA256 rounds.", locale: locale),
                    errorMessage: pinErrorMessage,
                    showBiometricButton: false,
                    isDisabled: isStarting,
                    onComplete: { completed in
                        handlePinStepComplete(completed)
                    }
                )

                if isConfirmingPin {
                    Button(L10n.tr("Start Over", locale: locale)) {
                        firstPin = ""
                        confirmPin = ""
                        isConfirmingPin = false
                        pinErrorMessage = nil
                    }
                    .font(AppTypography.captionBold)
                    .foregroundStyle(ThemeColors.brandAccent)
                    .disabled(isStarting)
                }

                Button {
                    launchDemoVault()
                } label: {
                    Text(L10n.tr("Try Demo Vault Instead (PIN: 2580)", locale: locale))
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .padding(.top, 4)
                }
                .disabled(isStarting)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .scrollIndicators(.hidden)
    }

    private func onboardingRow(icon: String, color: Color, title: String, detail: String) -> some View {
        CardSurface(padding: 14, cornerRadius: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(color)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(detail)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    @MainActor
    private func handlePinStepComplete(_ completed: String) {
        if !isConfirmingPin {
            firstPin = completed
            confirmPin = ""
            pinErrorMessage = nil
            isConfirmingPin = true
            return
        }

        guard completed == firstPin else {
            HapticEngine.error()
            pinErrorMessage = L10n.tr("PINs do not match. Please try again.", locale: locale)
            firstPin = ""
            confirmPin = ""
            isConfirmingPin = false
            return
        }

        Task { @MainActor in
            await finalizePinSetup(pin: completed)
        }
    }

    @MainActor
    private func finalizePinSetup(pin: String) async {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        let prefs = preferences
        let context = modelContext
        let auth = authService
        let store = storeManager
        let appRouter = router

        var useBiometrics = false
        if enableBiometrics && auth.canUseBiometrics() {
            useBiometrics = await auth.evaluateSimpleBiometricConfirmation(
                reason: L10n.tr("Confirm %@ to unlock your primary vault.", locale: locale, arguments: [auth.biometryDisplayName])
            )
        }

        do {
            try auth.setupPrimaryPIN(pin, enableBiometricQuickUnlock: useBiometrics)
            prefs.preferredPinLength = selectedPinLength
            prefs.biometricUnlockEnabled = useBiometrics
            prefs.privacyCurtainEnabled = true
            if let key = auth.activeEncryptionKey {
                DemoVaultSeeder.seedPrimaryDemoIfNeeded(into: context, key: key, locale: prefs.effectiveLocale)
            }
            VaultSyncService.syncWidgetStatus(preferences: prefs, authService: auth, isPro: store.isPro)
            HapticEngine.success()
            prefs.hasCompletedOnboarding = true
            appRouter.selectedTab = .vault
        } catch {
            HapticEngine.error()
            pinErrorMessage = error.localizedDescription
            firstPin = ""
            confirmPin = ""
            isConfirmingPin = false
        }
    }

    @MainActor
    private func launchDemoVault() {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        do {
            try authService.provisionDemoVaultIfNeeded(defaultPIN: "2580")
            preferences.preferredPinLength = 4
            preferences.privacyCurtainEnabled = true
            if let key = authService.activeEncryptionKey {
                DemoVaultSeeder.seedPrimaryDemoIfNeeded(
                    into: modelContext,
                    key: key,
                    locale: preferences.effectiveLocale
                )
            }
            VaultSyncService.syncWidgetStatus(
                preferences: preferences,
                authService: authService,
                isPro: storeManager.isPro
            )
            HapticEngine.success()
            preferences.hasCompletedOnboarding = true
            router.selectedTab = .vault
        } catch {
            HapticEngine.error()
            pinErrorMessage = error.localizedDescription
        }
    }
}
