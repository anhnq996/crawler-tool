import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(\.locale) private var locale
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
    @State private var activeSafariURL: URL? = nil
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

    private var appVersionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack {
            Form {
                // Pro Membership
                Section(L10n.tr("Membership", locale: locale)) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(storeManager.isPro
                                 ? L10n.tr("VaultScan Pro Active", locale: locale)
                                 : L10n.tr("Free Plan (10 Docs · 3 OCR Pages/Doc)", locale: locale))
                                .font(AppTypography.sectionHeader)
                            Text(storeManager.isPro
                                 ? L10n.tr("All Pro features unlocked via Apple StoreKit 2.", locale: locale)
                                 : L10n.tr("Standard PDF exports & enhancement filters stay free forever. Upgrade for Searchable PDF, encryption, signatures & unlimited scans.", locale: locale))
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
                        Task {
                            let restored = await storeManager.restorePurchases()
                            VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, isLocked: lockService.isLocked, modelContext: modelContext)
                            statusAlertMessage = restored
                                ? L10n.tr("Pro purchase restored successfully.", locale: locale)
                                : L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                        }
                    }

                    Button(L10n.tr("Manage Apple Subscriptions", locale: locale)) {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    }
                }

                // Scan & Export Defaults
                Section(L10n.tr("Scanning & PDF Defaults", locale: locale)) {
                    Picker(L10n.tr("Default Scan Filter", locale: locale), selection: $bindablePrefs.defaultFilter) {
                        ForEach(ScanFilterPreset.allCases) { preset in
                            Text(preset.localizedTitle(locale: locale)).tag(preset)
                        }
                    }

                    Picker(L10n.tr("Default Page Size", locale: locale), selection: $bindablePrefs.defaultPageSize) {
                        ForEach(PDFPageSize.allCases) { size in
                            Text(size.localizedTitle(locale: locale)).tag(size)
                        }
                    }

                    Picker(L10n.tr("Export Resolution", locale: locale), selection: $bindablePrefs.defaultExportDPI) {
                        ForEach(PDFExportDPI.allCases) { dpi in
                            Text(dpi.localizedTitle(locale: locale)).tag(dpi)
                        }
                    }

                    Toggle(L10n.tr("Auto-Run Vision OCR on New Scans", locale: locale), isOn: $bindablePrefs.autoOCREnabled)
                    Toggle(L10n.tr("Haptic Feedback", locale: locale), isOn: $bindablePrefs.hapticsEnabled)
                }

                // Security & Privacy
                Section(L10n.tr("Vault Security", locale: locale)) {
                    Toggle(isOn: Binding(
                        get: { preferences.biometricLockEnabled && storeManager.isPro },
                        set: { newValue in
                            handleBiometricToggle(newValue)
                        }
                    )) {
                        HStack {
                            Label(
                                L10n.tr("%@ Vault Lock", locale: locale, arguments: [lockService.biometryDisplayName(locale: locale)]),
                                systemImage: lockService.biometrySymbolName
                            )
                            if !storeManager.canUseBiometricLock() {
                                Text(L10n.tr("PRO", locale: locale))
                                    .font(AppTypography.badge)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(ThemeColors.brandPrimary.opacity(0.15), in: Capsule())
                                    .foregroundStyle(ThemeColors.brandPrimary)
                            }
                        }
                    }

                    HStack {
                        Text(L10n.tr("Encrypted Local Sandbox Storage", locale: locale))
                        Spacer()
                        Text(formattedStorageUsage)
                            .font(AppTypography.monoMetadata)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                // Language
                Section(L10n.tr("Language", locale: locale)) {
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
                                .font(.subheadline)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .lineLimit(1)
                            }
                        }
                    }
                }

                // Data & Backup
                Section(L10n.tr("Vault Data & Backup", locale: locale)) {
                    Button(L10n.tr("Load Sample Documents", locale: locale)) {
                        let inserted = DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                        VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, isLocked: lockService.isLocked, modelContext: modelContext)
                        statusAlertMessage = inserted > 0
                            ? L10n.tr("Sample invoice, lease, and receipt loaded.", locale: locale)
                            : L10n.tr("Sample documents are already in your vault.", locale: locale)
                    }

                    Button(L10n.tr("Export Document Index (CSV)", locale: locale)) {
                        do {
                            shareFileURL = try VaultBackupService.writeTemporaryCSV(documents: documents)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Export Metadata Backup (JSON)", locale: locale)) {
                        do {
                            shareFileURL = try VaultBackupService.writeTemporaryJSON(folders: folders, documents: documents)
                        } catch {
                            statusAlertMessage = error.localizedDescription
                        }
                    }

                    Button(L10n.tr("Import Metadata Backup (JSON)", locale: locale)) {
                        showBackupImporter = true
                    }

                    Button(L10n.tr("Reset All Vault Data", locale: locale), role: .destructive) {
                        showResetConfirm = true
                    }
                }

                // Privacy & Support
                Section(L10n.tr("Privacy & Support", locale: locale)) {
                    Button(L10n.tr("Offline Privacy Guarantee", locale: locale)) {
                        showPrivacySheet = true
                    }

                    Button(L10n.tr("Privacy Policy", locale: locale)) {
                        activeSafariURL = AppConstants.privacyPolicyURL
                    }

                    Button(L10n.tr("Support & FAQ", locale: locale)) {
                        activeSafariURL = AppConstants.supportURL
                    }

                    Button(L10n.tr("Terms of Use (EULA)", locale: locale)) {
                        activeSafariURL = AppConstants.appleStandardEULAURL
                    }

                    Button {
                        contactSupport()
                    } label: {
                        HStack {
                            Text(L10n.tr("Email Support", locale: locale))
                            Spacer()
                            Text(AppConstants.supportEmail)
                                .font(AppTypography.monoMetadata)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }

                    Button(L10n.tr("Replay Onboarding", locale: locale)) {
                        preferences.hasCompletedOnboarding = false
                    }

                    HStack {
                        Text(L10n.tr("Version", locale: locale))
                            .foregroundStyle(ThemeColors.textSecondary)
                        Spacer()
                        Text(appVersionString)
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
            }
            .navigationTitle(L10n.tr("Settings", locale: locale))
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
            .sheet(isPresented: Binding(
                get: { activeSafariURL != nil },
                set: { if !$0 { activeSafariURL = nil } }
            )) {
                if let url = activeSafariURL {
                    SafariView(url: url)
                }
            }
            .fileImporter(
                isPresented: $showBackupImporter,
                allowedContentTypes: [.json]
            ) { result in
                handleJSONImport(result)
            }
            .alert(L10n.tr("Reset All Vault Data?", locale: locale), isPresented: $showResetConfirm) {
                Button(L10n.tr("Reset", locale: locale), role: .destructive) {
                    deleteAllSavedData()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This permanently deletes all scanned documents, folders, OCR text, and local image files from this device.", locale: locale))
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
            let reason = L10n.tr(
                "Confirm %@ to enable Vault Lock.",
                locale: locale,
                arguments: [lockService.biometryDisplayName(locale: locale)]
            )
            let ok = await lockService.authenticate(reason: reason)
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

    private func contactSupport() {
        if let url = URL(string: "mailto:\(AppConstants.supportEmail)?subject=VaultScan%20Support") {
            openURL(url) { accepted in
                if !accepted {
                    UIPasteboard.general.string = AppConstants.supportEmail
                    statusAlertMessage = L10n.tr(
                        "Support email (%@) has been copied to your clipboard.",
                        locale: locale,
                        arguments: [AppConstants.supportEmail]
                    )
                }
            }
        } else {
            UIPasteboard.general.string = AppConstants.supportEmail
            statusAlertMessage = L10n.tr(
                "Support email (%@) has been copied to your clipboard.",
                locale: locale,
                arguments: [AppConstants.supportEmail]
            )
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
                VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, isLocked: lockService.isLocked, modelContext: modelContext)
                statusAlertMessage = L10n.tr(
                    "Imported %d folder(s) and %d document(s).",
                    locale: locale,
                    arguments: [counts.foldersInserted, counts.documentsInserted]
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
        VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, isLocked: false, modelContext: modelContext)
    }
}

private struct PrivacyInfoSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("100% Offline, Zero-Server Architecture", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("VaultScan makes zero network calls. Camera scanning (VisionKit), document filters (CoreImage), text recognition (Apple Vision), PDF generation (PDFKit), and vault encryption run strictly on your iPhone or iPad.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Complete File-Level Encryption", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("All scanned pages and signature stamps are saved inside your app sandbox with iOS FileProtectionType.complete, meaning files are cryptographically inaccessible while your device is locked.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Zero Ads & Zero Analytics", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("VaultScan contains zero advertising SDKs, zero tracking pixels, zero accounts, and never watermarks your exported PDFs.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .padding(20)
            }
            .navigationTitle(L10n.tr("Privacy Policy", locale: locale))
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
