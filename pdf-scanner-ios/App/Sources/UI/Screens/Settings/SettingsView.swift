import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VaultStoreManager.self) private var storeManager
    @Environment(BiometricLockService.self) private var lockService

    @Query(sort: [SortDescriptor(\ScannedDocument.updatedAt, order: .reverse)])
    private var documents: [ScannedDocument]

    @Query(sort: [SortDescriptor(\ScanFolder.sortOrder), SortDescriptor(\ScanFolder.createdAt)])
    private var folders: [ScanFolder]

    @State private var shareFileURL: URL? = nil
    @State private var showBackupImporter = false
    @State private var showPrivacySheet = false
    @State private var showResetConfirm = false
    @State private var statusAlertMessage: String? = nil

    public init() {}

    private var formattedStorageUsage: String {
        let bytes = DocumentStorageService.shared.totalStorageBytes()
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack {
            Form {
                // Pro Membership
                Section(L10n.tr("Membership")) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(storeManager.isPro ? L10n.tr("VaultScan Pro Active") : L10n.tr("Free Plan (10 Docs · 3 OCR Pages/Doc)"))
                                .font(AppTypography.sectionHeader)
                            Text(storeManager.isPro
                                 ? L10n.tr("All Pro features unlocked via Apple StoreKit 2.")
                                 : L10n.tr("Standard PDF exports & enhancement filters stay free forever. Upgrade for Searchable PDF, encryption, signatures & unlimited scans."))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Spacer()
                        if !storeManager.isPro {
                            Button(L10n.tr("Upgrade")) {
                                router.showPaywall = true
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }

                    Button(L10n.tr("Restore Purchases")) {
                        Task {
                            let restored = await storeManager.restorePurchases()
                            VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                            statusAlertMessage = restored
                                ? L10n.tr("Pro purchase restored successfully.")
                                : L10n.tr("No active App Store purchases found for this Apple ID.")
                        }
                    }

                    Button(L10n.tr("Manage Apple Subscriptions")) {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    }
                }

                // Scan & Export Defaults
                Section(L10n.tr("Scanning & PDF Defaults")) {
                    Picker(L10n.tr("Default Scan Filter"), selection: $bindablePrefs.defaultFilter) {
                        ForEach(ScanFilterPreset.allCases) { preset in
                            Text(preset.localizedTitle).tag(preset)
                        }
                    }

                    Picker(L10n.tr("Default Page Size"), selection: $bindablePrefs.defaultPageSize) {
                        ForEach(PDFPageSize.allCases) { size in
                            Text(size.localizedTitle).tag(size)
                        }
                    }

                    Picker(L10n.tr("Export Resolution"), selection: $bindablePrefs.defaultExportDPI) {
                        ForEach(PDFExportDPI.allCases) { dpi in
                            Text(dpi.localizedTitle).tag(dpi)
                        }
                    }

                    Toggle(L10n.tr("Auto-Run Vision OCR on New Scans"), isOn: $bindablePrefs.autoOCREnabled)
                    Toggle(L10n.tr("Haptic Feedback"), isOn: $bindablePrefs.hapticsEnabled)
                }

                // Security & Privacy
                Section(L10n.tr("Vault Security")) {
                    Toggle(isOn: Binding(
                        get: { preferences.biometricLockEnabled && storeManager.isPro },
                        set: { newValue in
                            handleBiometricToggle(newValue)
                        }
                    )) {
                        HStack {
                            Label(
                                L10n.tr("%@ Vault Lock", lockService.biometryDisplayName),
                                systemImage: lockService.biometrySymbolName
                            )
                            if !storeManager.canUseBiometricLock() {
                                Text(L10n.tr("PRO"))
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(ThemeColors.brandPrimary.opacity(0.15), in: Capsule())
                                    .foregroundStyle(ThemeColors.brandPrimary)
                            }
                        }
                    }

                    HStack {
                        Text(L10n.tr("Encrypted Local Sandbox Storage"))
                        Spacer()
                        Text(formattedStorageUsage)
                            .font(AppTypography.monoMetadata)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                // Language
                Section(L10n.tr("Language")) {
                    Picker(L10n.tr("App Language"), selection: $bindablePrefs.selectedLanguageCode) {
                        ForEach(AppLanguages.all) { option in
                            Text("\(option.flag) \(option.nativeName)").tag(option.code)
                        }
                    }
                }

                // Data & Backup
                Section(L10n.tr("Vault Data & Backup")) {
                    Button(L10n.tr("Load Sample Documents")) {
                        let inserted = DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                        VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                        statusAlertMessage = inserted > 0
                            ? L10n.tr("Sample invoice, lease, and receipt loaded.")
                            : L10n.tr("Sample documents are already in your vault.")
                    }

                    Button(L10n.tr("Export Document Index (CSV)")) {
                        do {
                            shareFileURL = try VaultBackupService.writeTemporaryCSV(documents: documents)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Export Metadata Backup (JSON)")) {
                        do {
                            shareFileURL = try VaultBackupService.writeTemporaryJSON(folders: folders, documents: documents)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Import Metadata Backup (JSON)")) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Reset All Vault Data"), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                // Privacy & Support
                Section(L10n.tr("Privacy & Support")) {
                    Button(L10n.tr("Offline Privacy Guarantee")) {
                        showPrivacySheet = true
                    }

                    HStack {
                        Text(L10n.tr("Support"))
                        Spacer()
                        Text(AppConstants.supportEmail)
                            .font(AppTypography.monoMetadata)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }

                    Button(L10n.tr("Replay Onboarding")) {
                        preferences.hasCompletedOnboarding = false
                    }
                }
            }
            .navigationTitle(L10n.tr("Settings"))
            .sheet(isPresented: Binding(
                get: { shareFileURL != nil },
                set: {
                    if !$0 {
                        if let stale = shareFileURL {
                            try? FileManager.default.removeItem(at: stale)
                        }
                        shareFileURL = nil
                    }
                }
            )) {
                if let url = shareFileURL {
                    ShareSheet(items: [url])
                }
            }
            .sheet(isPresented: $showPrivacySheet) {
                PrivacyInfoSheetView()
            }
            .fileImporter(
                isPresented: $showBackupImporter,
                allowedContentTypes: [.json]
            ) { result in
                handleJSONImport(result)
            }
            .alert(L10n.tr("Reset All Vault Data?"), isPresented: $showResetConfirm) {
                Button(L10n.tr("Reset"), role: .destructive) {
                    deleteAllSavedData()
                }
                Button(L10n.tr("Cancel"), role: .cancel) {}
            } message: {
                Text(L10n.tr("This permanently deletes all scanned documents, folders, OCR text, and local image files from this device."))
            }
            .alert(L10n.tr("VaultScan"), isPresented: Binding(
                get: { statusAlertMessage != nil },
                set: { if !$0 { statusAlertMessage = nil } }
            )) {
                Button(L10n.tr("OK"), role: .cancel) {}
            } message: {
                Text(statusAlertMessage ?? "")
            }
        }
    }

    private func handleBiometricToggle(_ desired: Bool) {
        guard storeManager.canUseBiometricLock() else {
            router.showPaywall = true
            return
        }
        if !desired {
            preferences.biometricLockEnabled = false
            lockService.isLocked = false
            return
        }
        Task {
            let ok = await lockService.authenticate(reason: L10n.tr("Confirm %@ to enable Vault Lock.", lockService.biometryDisplayName))
            if ok {
                preferences.biometricLockEnabled = true
                HapticEngine.success()
            } else {
                preferences.biometricLockEnabled = false
                if let msg = lockService.errorMessage {
                    statusAlertMessage = msg
                }
            }
        }
    }

    private func handleJSONImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                let decoded = try VaultBackupService.decodeJSONBackup(data)
                let counts = VaultBackupService.restore(decoded, into: modelContext)
                VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                statusAlertMessage = L10n.tr(
                    "Imported %d folder(s) and %d document(s).",
                    counts.foldersInserted,
                    counts.documentsInserted
                )
            } catch {
                statusAlertMessage = error.localizedDescription
            }
        case .failure(let error):
            statusAlertMessage = error.localizedDescription
        }
    }

    private func deleteAllSavedData() {
        DocumentStorageService.shared.deleteAllStoredFiles()
        let freshDocs = (try? modelContext.fetch(FetchDescriptor<ScannedDocument>())) ?? []
        let freshFolders = (try? modelContext.fetch(FetchDescriptor<ScanFolder>())) ?? []
        for doc in freshDocs {
            modelContext.delete(doc)
        }
        for folder in freshFolders {
            modelContext.delete(folder)
        }
        try? modelContext.save()
        preferences.savedSignatureFileName = nil
        preferences.biometricLockEnabled = false
        lockService.isLocked = false
        VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }
}

private struct PrivacyInfoSheetView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("100% Offline, Zero-Server Architecture"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("VaultScan makes zero network calls. Camera scanning (VisionKit), document filters (CoreImage), text recognition (Apple Vision), PDF generation (PDFKit), and vault encryption run strictly on your iPhone or iPad."))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Complete File-Level Encryption"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("All scanned pages and signature stamps are saved inside your app sandbox with iOS FileProtectionType.complete, meaning files are cryptographically inaccessible while your device is locked."))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Zero Ads & Zero Analytics"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("VaultScan contains zero advertising SDKs, zero tracking pixels, zero accounts, and never watermarks your exported PDFs."))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .padding(20)
            }
            .navigationTitle(L10n.tr("Privacy Policy"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done")) {
                        dismiss()
                    }
                }
            }
        }
    }
}
