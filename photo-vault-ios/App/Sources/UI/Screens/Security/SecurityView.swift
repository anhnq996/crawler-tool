import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct SecurityView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(PVStoreManager.self) private var storeManager
    @Environment(VaultAuthService.self) private var authService

    @Query(sort: [SortDescriptor(\FailedAccessAttempt.timestamp, order: .reverse)])
    private var failedAttempts: [FailedAccessAttempt]

    @Query(sort: [SortDescriptor(\VaultAlbum.sortOrder)])
    private var allAlbums: [VaultAlbum]

    @Query(sort: [SortDescriptor(\VaultItem.createdAt, order: .reverse)])
    private var allItems: [VaultItem]

    @State private var showChangePinSheet = false
    @State private var showDecoyPinSheet = false
    @State private var showBreakInLogSheet = false
    @State private var showBackupExportSheet = false
    @State private var showBackupFileImporter = false
    @State private var pendingRestoreData: Data? = nil
    @State private var showRestorePasswordSheet = false
    @State private var pendingExportShareURL: URL? = nil
    @State private var exportedBackupURL: URL? = nil
    @State private var statusAlertMessage: String? = nil

    public init() {}

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack {
            Form {
                Section(L10n.tr("Vault Shield Status", locale: locale)) {
                    HStack(spacing: 14) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.title2)
                            .foregroundStyle(ThemeColors.shieldEmerald)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(L10n.tr("AES-256-GCM + FileProtectionType.complete", locale: locale))
                                .font(AppTypography.cardTitle)
                            Text(L10n.tr("Keychain: kSecAttrAccessibleWhenUnlockedThisDeviceOnly · 100k HMAC-SHA256", locale: locale))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }

                    Button {
                        HapticEngine.impact(.medium)
                        authService.lockVault()
                    } label: {
                        Label(L10n.tr("Lock Vault Immediately", locale: locale), systemImage: "lock.fill")
                            .foregroundStyle(ThemeColors.brandAccent)
                    }
                }

                Section(L10n.tr("Authentication & App Switcher", locale: locale)) {
                    if authService.activeScope == .primary {
                        Toggle(isOn: Binding(
                            get: { preferences.biometricUnlockEnabled },
                            set: { desired in
                                Task { @MainActor in
                                    await handleBiometricToggle(desired)
                                }
                            }
                        )) {
                            Label(
                                L10n.tr("%@ Quick Unlock", locale: locale, arguments: [authService.biometryDisplayName]),
                                systemImage: authService.biometrySymbolName
                            )
                        }
                    }

                    Toggle(isOn: $bindablePrefs.privacyCurtainEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("Instant Privacy Curtain", locale: locale))
                            Text(L10n.tr("Covers the app switcher preview with an opaque shield instead of a blurry screenshot.", locale: locale))
                                .font(.caption2)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }

                    Picker(L10n.tr("Auto-Lock When Backgrounded", locale: locale), selection: $bindablePrefs.autoLockTimeout) {
                        ForEach(AutoLockTimeout.allCases) { option in
                            Text(option.localizedTitle(locale: locale)).tag(option)
                        }
                    }

                    if authService.activeScope == .primary {
                        Button(L10n.tr("Change Primary PIN", locale: locale)) {
                            showChangePinSheet = true
                        }
                    }
                }

                // Strictly Primary-only sections so Decoy mode reveals zero hints of Primary features
                if authService.activeScope == .primary {
                    Section(L10n.tr("Dual-Vault Decoy PIN (Pro)", locale: locale)) {
                        Button {
                            if storeManager.canUseDecoyVault() {
                                showDecoyPinSheet = true
                            } else {
                                router.showPaywall = true
                            }
                        } label: {
                            HStack {
                                Label(
                                    authService.isDecoyPinConfigured
                                        ? L10n.tr("Manage Decoy PIN", locale: locale)
                                        : L10n.tr("Set Up Decoy PIN", locale: locale),
                                    systemImage: "theatermasks.fill"
                                )
                                Spacer()
                                if !storeManager.canUseDecoyVault() {
                                    proBadge
                                } else if authService.isDecoyPinConfigured {
                                    Text(L10n.tr("Active", locale: locale))
                                        .font(AppTypography.captionBold)
                                        .foregroundStyle(ThemeColors.shieldEmerald)
                                }
                            }
                        }

                        if authService.isDecoyPinConfigured {
                            Button(L10n.tr("Remove Decoy PIN", locale: locale), role: .destructive) {
                                try? authService.removeDecoyPIN()
                                statusAlertMessage = L10n.tr("Decoy PIN removed.", locale: locale)
                            }
                        }
                    }

                    Section(L10n.tr("Failed Attempt Access Log (Pro)", locale: locale)) {
                        Button {
                            if storeManager.canUseBreakInLog() {
                                showBreakInLogSheet = true
                            } else {
                                router.showPaywall = true
                            }
                        } label: {
                            HStack {
                                Label(L10n.tr("View Break-In Attempts", locale: locale), systemImage: "exclamationmark.shield.fill")
                                Spacer()
                                if !storeManager.canUseBreakInLog() {
                                    proBadge
                                } else {
                                    Text("\(failedAttempts.count)")
                                        .font(AppTypography.monoDigit)
                                        .foregroundStyle(failedAttempts.isEmpty ? ThemeColors.textSecondary : ThemeColors.crimsonAlert)
                                }
                            }
                        }
                    }

                    Section(L10n.tr("Encrypted .aegisvault Backup (Pro)", locale: locale)) {
                        HStack {
                            Text(L10n.tr("Last Encrypted Backup", locale: locale))
                            Spacer()
                            if let last = preferences.lastBackupDate {
                                Text(last, style: .relative)
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.shieldEmerald)
                            } else {
                                Text(L10n.tr("Never", locale: locale))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.amberWarning)
                            }
                        }

                        Button {
                            if storeManager.canUseEncryptedBackup() {
                                showBackupExportSheet = true
                            } else {
                                router.showPaywall = true
                            }
                        } label: {
                            HStack {
                                Label(L10n.tr("Export Encrypted .aegisvault Backup", locale: locale), systemImage: "square.and.arrow.up.fill")
                                Spacer()
                                if !storeManager.canUseEncryptedBackup() {
                                    proBadge
                                }
                            }
                        }

                        Button {
                            if storeManager.canUseEncryptedBackup() {
                                showBackupFileImporter = true
                            } else {
                                router.showPaywall = true
                            }
                        } label: {
                            HStack {
                                Label(L10n.tr("Restore from .aegisvault File", locale: locale), systemImage: "arrow.down.doc.fill")
                                Spacer()
                                if !storeManager.canUseEncryptedBackup() {
                                    proBadge
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(L10n.tr("Security", locale: locale))
            .onAppear {
                if router.pendingBackupSheet {
                    router.pendingBackupSheet = false
                    if authService.activeScope == .primary {
                        if storeManager.canUseEncryptedBackup() {
                            showBackupExportSheet = true
                        } else {
                            router.showPaywall = true
                        }
                    }
                }
            }
            .sheet(isPresented: $showChangePinSheet) {
                ChangePinSheetView()
            }
            .sheet(isPresented: $showDecoyPinSheet) {
                SetupDecoyPinSheetView()
            }
            .sheet(isPresented: $showBreakInLogSheet) {
                BreakInLogSheetView(attempts: failedAttempts)
            }
            .sheet(isPresented: $showBackupExportSheet, onDismiss: {
                if let readyURL = pendingExportShareURL {
                    pendingExportShareURL = nil
                    exportedBackupURL = readyURL
                }
            }) {
                BackupExportPasswordSheetView(
                    albums: allAlbums,
                    items: allItems,
                    onExportReady: { url in
                        pendingExportShareURL = url
                        showBackupExportSheet = false
                        preferences.lastBackupDate = Date()
                        VaultSyncService.syncWidgetStatus(
                            preferences: preferences,
                            authService: authService,
                            isPro: storeManager.isPro
                        )
                    }
                )
            }
            .sheet(isPresented: Binding(
                get: { exportedBackupURL != nil },
                set: {
                    if !$0 {
                        if let stale = exportedBackupURL {
                            VaultCryptoService.shared.deleteTemporaryExportFile(at: stale)
                        }
                        exportedBackupURL = nil
                    }
                }
            )) {
                if let exportedBackupURL {
                    ShareSheet(items: [exportedBackupURL])
                }
            }
            .fileImporter(
                isPresented: $showBackupFileImporter,
                allowedContentTypes: [
                    UTType(exportedAs: AppConstants.backupUTTypeIdentifier, conformingTo: .data),
                    .data
                ]
            ) { result in
                handleBackupFilePicked(result)
            }
            .sheet(isPresented: $showRestorePasswordSheet) {
                if let pendingRestoreData {
                    BackupRestorePasswordSheetView(
                        archiveData: pendingRestoreData,
                        onRestored: { result in
                            showRestorePasswordSheet = false
                            self.pendingRestoreData = nil
                            preferences.lastBackupDate = Date()
                            VaultSyncService.syncWidgetStatus(
                                preferences: preferences,
                                authService: authService,
                                isPro: storeManager.isPro
                            )
                            statusAlertMessage = L10n.tr(
                                "Restored %lld album(s) and %lld encrypted item(s) cleanly.",
                                locale: locale,
                                arguments: [result.albumsInserted, result.itemsInserted]
                            )
                        }
                    )
                }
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

    private var proBadge: some View {
        Text(L10n.tr("PRO", locale: locale))
            .font(AppTypography.badge)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(ThemeColors.brandPrimary.opacity(0.18), in: Capsule())
            .foregroundStyle(ThemeColors.brandAccent)
    }

    @MainActor
    private func handleBiometricToggle(_ desired: Bool) async {
        // Strictly ignore in Decoy scope so Primary biometric Keychain/preference state never leaks or mutates.
        guard authService.activeScope == .primary else { return }

        if !desired {
            try? authService.setBiometricQuickUnlock(enabled: false)
            preferences.biometricUnlockEnabled = false
            return
        }

        let confirmed = await authService.evaluateSimpleBiometricConfirmation(
            reason: L10n.tr("Confirm %@ to enable quick vault unlock.", locale: locale, arguments: [authService.biometryDisplayName])
        )
        if confirmed {
            do {
                try authService.setBiometricQuickUnlock(enabled: true)
                preferences.biometricUnlockEnabled = true
                HapticEngine.success()
            } catch {
                preferences.biometricUnlockEnabled = false
                statusAlertMessage = error.localizedDescription
            }
        } else {
            preferences.biometricUnlockEnabled = false
            if let bioError = authService.biometricErrorMessage {
                statusAlertMessage = bioError
            }
        }
    }

    @MainActor
    private func handleBackupFilePicked(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            do {
                pendingRestoreData = try Data(contentsOf: url)
                showRestorePasswordSheet = true
            } catch {
                statusAlertMessage = error.localizedDescription
            }
        case .failure(let error):
            statusAlertMessage = error.localizedDescription
        }
    }
}

private struct ChangePinSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(VaultAuthService.self) private var authService

    @State private var currentPIN = ""
    @State private var newPIN = ""
    @State private var confirmPIN = ""
    @State private var errorMessage: String? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Primary Vault PIN", locale: locale)) {
                    SecureField(L10n.tr("Current PIN", locale: locale), text: $currentPIN)
                        .keyboardType(.numberPad)
                    SecureField(
                        L10n.tr("New PIN (%lld digits)", locale: locale, arguments: [preferences.preferredPinLength]),
                        text: $newPIN
                    )
                    .keyboardType(.numberPad)
                    SecureField(L10n.tr("Confirm New PIN", locale: locale), text: $confirmPIN)
                        .keyboardType(.numberPad)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.crimsonAlert)
                }
            }
            .navigationTitle(L10n.tr("Change Primary PIN", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Update", locale: locale)) {
                        guard newPIN.count == preferences.preferredPinLength, newPIN.allSatisfy(\.isNumber) else {
                            errorMessage = L10n.tr("PIN must be %lld numeric digits.", locale: locale, arguments: [preferences.preferredPinLength])
                            return
                        }
                        guard newPIN == confirmPIN else {
                            errorMessage = L10n.tr("New PIN confirmation does not match.", locale: locale)
                            return
                        }
                        do {
                            try authService.changePrimaryPIN(currentPIN: currentPIN, newPIN: newPIN)
                            HapticEngine.success()
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

private struct SetupDecoyPinSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(VaultAuthService.self) private var authService

    @State private var primaryPIN = ""
    @State private var decoyPIN = ""
    @State private var confirmDecoyPIN = ""
    @State private var seedDecoySample = true
    @State private var errorMessage: String? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Dual-Vault Decoy Space", locale: locale)) {
                    Text(L10n.tr("Entering your Decoy PIN opens an isolated vault with its own AES-256 key and zero access to primary items. Keep the same %lld-digit length for total plausibility.", locale: locale, arguments: [preferences.preferredPinLength]))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)

                    SecureField(L10n.tr("Verify Current Primary PIN", locale: locale), text: $primaryPIN)
                        .keyboardType(.numberPad)
                    SecureField(
                        L10n.tr("New Decoy PIN (%lld digits)", locale: locale, arguments: [preferences.preferredPinLength]),
                        text: $decoyPIN
                    )
                    .keyboardType(.numberPad)
                    SecureField(L10n.tr("Confirm Decoy PIN", locale: locale), text: $confirmDecoyPIN)
                        .keyboardType(.numberPad)

                    Toggle(L10n.tr("Add Innocent Sample Photo to Decoy", locale: locale), isOn: $seedDecoySample)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.crimsonAlert)
                }
            }
            .navigationTitle(L10n.tr("Decoy PIN", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Save", locale: locale)) {
                        saveDecoyPin()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    @MainActor
    private func saveDecoyPin() {
        guard decoyPIN.count == preferences.preferredPinLength, decoyPIN.allSatisfy(\.isNumber) else {
            errorMessage = L10n.tr("Decoy PIN must match your %lld-digit PIN length.", locale: locale, arguments: [preferences.preferredPinLength])
            return
        }
        guard decoyPIN == confirmDecoyPIN else {
            errorMessage = L10n.tr("Decoy PIN entries do not match.", locale: locale)
            return
        }
        do {
            let decoyKey = try authService.setupDecoyPIN(decoyPIN, verifyingPrimaryPIN: primaryPIN)
            if seedDecoySample {
                DemoVaultSeeder.seedDecoySamplesIfEmpty(
                    into: modelContext,
                    key: decoyKey,
                    locale: preferences.effectiveLocale
                )
            }
            HapticEngine.success()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct BreakInLogSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext

    let attempts: [FailedAccessAttempt]

    var body: some View {
        NavigationStack {
            List {
                if attempts.isEmpty {
                    Text(L10n.tr("No failed unlock attempts recorded.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                } else {
                    ForEach(attempts) { attempt in
                        HStack(spacing: 12) {
                            Image(systemName: attempt.eventKind.sfSymbol)
                                .foregroundStyle(ThemeColors.crimsonAlert)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(attempt.eventKind.localizedTitle(locale: locale))
                                    .font(AppTypography.cardTitle)
                                Text(attempt.timestamp.formatted(date: .abbreviated, time: .shortened))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                            Spacer()
                            if !attempt.maskedDetail.isEmpty {
                                Text(attempt.maskedDetail)
                                    .font(AppTypography.monoDigit)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle(L10n.tr("Break-In Access Log", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !attempts.isEmpty {
                        Button(L10n.tr("Clear", locale: locale), role: .destructive) {
                            for attempt in attempts {
                                modelContext.delete(attempt)
                            }
                            try? modelContext.save()
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done", locale: locale)) { dismiss() }
                }
            }
        }
    }
}

private struct BackupExportPasswordSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(VaultAuthService.self) private var authService

    let albums: [VaultAlbum]
    let items: [VaultItem]
    let onExportReady: (URL) -> Void

    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var isExporting = false
    @State private var errorMessage: String? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Backup Encryption Password", locale: locale)) {
                    Text(L10n.tr("Your .aegisvault archive is encrypted with PBKDF2-HMAC-SHA256 (150,000 rounds) + AES-256-GCM so you can restore safely to a replacement iPhone.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)

                    SecureField(
                        L10n.tr("Password (min %lld characters)", locale: locale, arguments: [AppConstants.minBackupPasswordLength]),
                        text: $password
                    )
                    SecureField(L10n.tr("Confirm Password", locale: locale), text: $confirmPassword)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.crimsonAlert)
                }
            }
            .navigationTitle(L10n.tr("Export .aegisvault Backup", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                        .disabled(isExporting)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Export", locale: locale)) {
                        Task { @MainActor in
                            await runExport()
                        }
                    }
                    .disabled(isExporting)
                    .fontWeight(.semibold)
                }
            }
        }
    }

    @MainActor
    private func runExport() async {
        guard password.count >= AppConstants.minBackupPasswordLength else {
            errorMessage = EncryptedBackupError.weakPassword.localizedDescription
            return
        }
        guard password == confirmPassword else {
            errorMessage = L10n.tr("Backup passwords do not match.", locale: locale)
            return
        }
        guard let vaultKey = authService.activeEncryptionKey, authService.activeScope == .primary else {
            errorMessage = EncryptedBackupError.missingVaultKey.localizedDescription
            return
        }

        isExporting = true
        defer { isExporting = false }

        do {
            let url = try EncryptedBackupService.writeTemporaryBackupFile(
                albums: albums,
                items: items,
                vaultKey: vaultKey,
                backupPassword: password
            )
            HapticEngine.success()
            onExportReady(url)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct BackupRestorePasswordSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(VaultAuthService.self) private var authService

    let archiveData: Data
    let onRestored: (BackupRestoreResult) -> Void

    @State private var password = ""
    @State private var isRestoring = false
    @State private var errorMessage: String? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Enter Backup Password", locale: locale)) {
                    Text(L10n.tr("Restored items are verified with AES-GCM and re-encrypted under this device's Primary Vault Key.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)

                    SecureField(L10n.tr("Archive Password", locale: locale), text: $password)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.crimsonAlert)
                }
            }
            .navigationTitle(L10n.tr("Restore .aegisvault Backup", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                        .disabled(isRestoring)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Restore", locale: locale)) {
                        runRestore()
                    }
                    .disabled(isRestoring)
                    .fontWeight(.semibold)
                }
            }
        }
    }

    @MainActor
    private func runRestore() {
        guard let vaultKey = authService.activeEncryptionKey, authService.activeScope == .primary else {
            errorMessage = EncryptedBackupError.missingVaultKey.localizedDescription
            return
        }

        isRestoring = true
        defer { isRestoring = false }

        do {
            let result = try EncryptedBackupService.restoreArchive(
                archiveData,
                backupPassword: password,
                into: modelContext,
                targetVaultKey: vaultKey
            )
            HapticEngine.success()
            onRestored(result)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
