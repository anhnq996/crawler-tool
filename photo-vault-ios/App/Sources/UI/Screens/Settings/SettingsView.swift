import SwiftData
import SwiftUI

public struct SettingsView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(PVStoreManager.self) private var storeManager
    @Environment(VaultAuthService.self) private var authService

    @State private var showPrivacySheet = false
    @State private var activeSafariURL: URL? = nil
    @State private var showResetConfirm = false
    @State private var statusAlertMessage: String? = nil

    public init() {}

    private var formattedStorageUsage: String {
        let bytes = VaultCryptoService.shared.totalEncryptedBytes(in: authService.activeScope)
        return VaultFormatting.formattedByteCount(bytes)
    }

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack {
            Form {
                Section(L10n.tr("Membership", locale: locale)) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(
                                storeManager.isPro
                                    ? L10n.tr("AegisVault Pro Active", locale: locale)
                                    : L10n.tr("Free Plan (50 Items · Privacy Curtain · 0 Ads)", locale: locale)
                            )
                            .font(AppTypography.sectionHeader)

                            Text(
                                storeManager.isPro
                                    ? L10n.tr("All Pro features unlocked via Apple StoreKit 2.", locale: locale)
                                    : L10n.tr("AES-256 encryption, PIN/Face ID, and Privacy Curtain stay free forever. Upgrade once for unlimited items, Decoy PIN, Video Vault & .aegisvault backups.", locale: locale)
                            )
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Spacer()
                        if !storeManager.isPro {
                            Button(L10n.tr("Upgrade", locale: locale)) {
                                router.showPaywall = true
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }

                    Button(L10n.tr("Restore Purchases", locale: locale)) {
                        Task { @MainActor in
                            let restored = await storeManager.restorePurchases()
                            VaultSyncService.syncWidgetStatus(
                                preferences: preferences,
                                authService: authService,
                                isPro: storeManager.isPro
                            )
                            statusAlertMessage = restored
                                ? L10n.tr("Pro purchase restored successfully.", locale: locale)
                                : L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                        }
                    }

                    Button(L10n.tr("Manage Apple Subscriptions", locale: locale)) {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    }
                }

                Section(L10n.tr("General & Display", locale: locale)) {
                    NavigationLink {
                        LanguagePickerView()
                    } label: {
                        HStack {
                            Label(L10n.tr("App Language", locale: locale), systemImage: "globe")
                                .foregroundStyle(ThemeColors.textPrimary)
                            Spacer(minLength: 8)
                            let currentLang = preferences.currentLanguageOption
                            HStack(spacing: 5) {
                                Text(currentLang.flag)
                                Text(
                                    currentLang.isSystemDefault
                                        ? L10n.tr("System Default", locale: locale)
                                        : currentLang.nativeName
                                )
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .lineLimit(1)
                            }
                        }
                    }

                    Toggle(L10n.tr("Haptic Feedback", locale: locale), isOn: $bindablePrefs.hapticsEnabled)
                }

                Section(L10n.tr("Encrypted Storage", locale: locale)) {
                    HStack {
                        Text(L10n.tr("Encrypted Vault Sandbox Size", locale: locale))
                        Spacer()
                        Text(formattedStorageUsage)
                            .font(AppTypography.monoDigit)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }

                    Button(L10n.tr("Purge Temporary Playback Cache", locale: locale)) {
                        VaultCryptoService.shared.deleteAllTemporaryPlaybackFiles()
                        VaultCryptoService.shared.deleteAllTemporaryExportFiles()
                        HapticEngine.success()
                        statusAlertMessage = L10n.tr("Temporary playback directory cleared.", locale: locale)
                    }
                }

                Section(L10n.tr("Vault Data", locale: locale)) {
                    Button(L10n.tr("Load Sample Encrypted Items", locale: locale)) {
                        guard let key = authService.activeEncryptionKey else { return }
                        let inserted: Int
                        if authService.activeScope == .decoy {
                            inserted = DemoVaultSeeder.seedDecoySamplesIfEmpty(
                                into: modelContext,
                                key: key,
                                locale: preferences.effectiveLocale
                            )
                        } else {
                            inserted = DemoVaultSeeder.seedPrimaryDemoIfNeeded(
                                into: modelContext,
                                key: key,
                                locale: preferences.effectiveLocale
                            )
                        }
                        statusAlertMessage = inserted > 0
                            ? L10n.tr("Encrypted sample items loaded.", locale: locale)
                            : L10n.tr("Your vault already contains items.", locale: locale)
                    }

                    Button(L10n.tr("Reset Current Vault Data", locale: locale), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                Section(L10n.tr("Privacy & Support", locale: locale)) {
                    Button(L10n.tr("Zero-Server Security & Encryption Info", locale: locale)) {
                        showPrivacySheet = true
                    }

                    Button(L10n.tr("Online Privacy Policy", locale: locale)) {
                        activeSafariURL = AppConstants.privacyPolicyURL
                    }

                    Button(L10n.tr("Terms (EULA)", locale: locale)) {
                        activeSafariURL = AppConstants.appleStandardEULAURL
                    }

                    Button(L10n.tr("Help & Support", locale: locale)) {
                        activeSafariURL = AppConstants.supportURL
                    }

                    HStack {
                        Text(L10n.tr("Support", locale: locale))
                        Spacer()
                        Text(AppConstants.supportEmail)
                            .font(AppTypography.monoDigit)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }

                    if authService.activeScope == .primary {
                        Button(L10n.tr("Replay Onboarding", locale: locale)) {
                            preferences.hasCompletedOnboarding = false
                        }
                    }
                }
            }
            .navigationTitle(L10n.tr("Settings", locale: locale))
            .sheet(isPresented: $showPrivacySheet) {
                PrivacyAndComplianceSheetView()
                    .environment(\.locale, locale)
            }
            .sheet(isPresented: Binding(
                get: { activeSafariURL != nil },
                set: { if !$0 { activeSafariURL = nil } }
            )) {
                if let url = activeSafariURL {
                    SafariView(url: url)
                        .ignoresSafeArea()
                }
            }
            .alert(L10n.tr("Reset Current Vault Data?", locale: locale), isPresented: $showResetConfirm) {
                Button(L10n.tr("Delete All", locale: locale), role: .destructive) {
                    resetCurrentScope()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This permanently wipes all encrypted items, albums, and sandbox blobs in this vault space.", locale: locale))
            }
            .alert(AppConstants.appName, isPresented: Binding(
                get: { statusAlertMessage != nil },
                set: { if !$0 { statusAlertMessage = nil } }
            )) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(statusAlertMessage ?? "")
            }
        }
    }

    @MainActor
    private func resetCurrentScope() {
        let scope = authService.activeScope
        VaultDeletionHelper.deleteAllInScope(scope, in: modelContext)
        VaultCryptoService.shared.deleteAllTemporaryPlaybackFiles()
        VaultCryptoService.shared.deleteAllTemporaryExportFiles()
        if scope == .primary {
            // Clearing Primary credentials wipes the Keychain (including Decoy bundles),
            // so purge any Decoy records & blobs too to avoid unrecoverable orphaned files.
            VaultDeletionHelper.deleteAllInScope(.decoy, in: modelContext)
            try? authService.wipePrimaryCredentials()
            preferences.hasCompletedOnboarding = false
            preferences.biometricUnlockEnabled = false
            preferences.lastBackupDate = nil
        }
        VaultSyncService.syncWidgetStatus(
            preferences: preferences,
            authService: authService,
            isPro: storeManager.isPro
        )
    }
}

public struct PrivacyAndComplianceSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("0đ Zero-Server Local Architecture", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("AegisVault never uploads photos, videos, documents, PINs, or analytics to any server. All cryptography runs offline inside Apple's native CryptoKit and iOS Keychain.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Cryptographic Specification", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("Media blobs and thumbnails are individually sealed with 256-bit AES-GCM and stored under FileProtectionType.complete. Master Vault Keys are wrapped using 100,000-iteration PBKDF2-HMAC-SHA256 with random 32-byte salts and pinned in Keychain with kSecAttrAccessibleWhenUnlockedThisDeviceOnly.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Apple Export Compliance Disclosure", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("AegisVault uses Apple OS-provided cryptography (CryptoKit AES-256-GCM, HMAC-SHA256, and iOS Data Protection) to encrypt local vault media and portable .aegisvault backups (ITSAppUsesNonExemptEncryption = YES). Because only Apple OS cryptography is used, no CCATS or French ANSSI filing is required in App Store Connect.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .padding(20)
            }
            .navigationTitle(L10n.tr("Privacy & Cryptography", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }
}
