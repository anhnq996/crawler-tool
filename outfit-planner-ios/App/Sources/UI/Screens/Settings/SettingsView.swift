import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Settings screen: Pro membership, Language (`en`/`vi`/System), Currency, Morning Outfit Reminder,
/// Load Demo Closet, CSV Export (Free), Full JSON Backup/Restore (Pro), Auto-Snapshot Recovery,
/// Privacy Policy, Restore Purchases, Support, and Delete All Data.
struct SettingsView: View {
    private struct ShareableExportFile: Identifiable {
        let id = UUID()
        let url: URL
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(ClosetStoreManager.self) private var storeManager

    @Query(sort: \ClothingItem.createdAt, order: .reverse) private var allItems: [ClothingItem]
    @Query(sort: \OutfitCombination.updatedAt, order: .reverse) private var allOutfits: [OutfitCombination]
    @Query(sort: \OutfitLogEntry.date, order: .reverse) private var allLogs: [OutfitLogEntry]
    @Query(sort: \PackingList.startDate, order: .reverse) private var allPackingLists: [PackingList]

    let showsDismissButton: Bool

    @State private var showPrivacySheet = false
    @State private var activeSafariURL: URL? = nil
    @State private var showDeleteAllConfirm = false
    @State private var showJSONImporter = false
    @State private var exportedShareFile: ShareableExportFile? = nil
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var alertShowsOpenSettings = false
    @State private var showStatusAlert = false
    @State private var isRestoring = false

    init(showsDismissButton: Bool = false) {
        self.showsDismissButton = showsDismissButton
    }

    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: {
                var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                comps.hour = preferences.reminderHour
                comps.minute = preferences.reminderMinute
                return Calendar.current.date(from: comps) ?? Date()
            },
            set: { newDate in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                preferences.reminderHour = comps.hour ?? 8
                preferences.reminderMinute = comps.minute ?? 0
                resyncAll()
            }
        )
    }

    private var morningReminderToggleBinding: Binding<Bool> {
        Binding(
            get: { preferences.morningReminderEnabled },
            set: { enabled in
                Task { await updateMorningReminder(enabled: enabled) }
            }
        )
    }

    private var appVersionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        List {
            // Pro Status Card
            Section {
                proStatusCard
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            // General: Language, Currency, Default Accessories
            Section(L10n.tr("General", locale: locale)) {
                NavigationLink {
                    LanguagePickerView()
                } label: {
                    HStack {
                        Label(L10n.tr("Language", locale: locale), systemImage: "globe")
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

                Picker(selection: Bindable(preferences).currencyCode) {
                    ForEach(CurrencyFormatting.supportedCurrencyCodes, id: \.self) { code in
                        Text("\(code) · \(CurrencyFormatting.symbol(for: code, locale: locale))").tag(code)
                    }
                } label: {
                    Label(L10n.tr("Currency", locale: locale), systemImage: "coloncurrencysign.circle")
                }

                Toggle(isOn: Bindable(preferences).defaultIncludeAccessories) {
                    Label(L10n.tr("Include Accessories", locale: locale), systemImage: "handbag.fill")
                }
                .tint(ThemeColors.accentPrimary)
            }

            // Morning Outfit Reminders
            Section {
                Toggle(isOn: morningReminderToggleBinding) {
                    Label(L10n.tr("Morning Outfit Reminder", locale: locale), systemImage: "sunrise.fill")
                }
                .tint(ThemeColors.accentPrimary)

                if preferences.morningReminderEnabled {
                    DatePicker(
                        L10n.tr("Reminder Time", locale: locale),
                        selection: reminderTimeBinding,
                        displayedComponents: [.hourAndMinute]
                    )
                }

                Button {
                    Task { await sendTestNotification() }
                } label: {
                    Label(L10n.tr("Send Test Notification", locale: locale), systemImage: "bell.badge.fill")
                }
            } header: {
                Text(L10n.tr("Reminders", locale: locale))
            } footer: {
                Text(L10n.tr("Get a calm daily nudge to pick your outfit in seconds.", locale: locale))
            }

            // Data, Demo & Backups
            Section {
                Button {
                    loadDemoCloset()
                } label: {
                    Label(L10n.tr("Load Demo Closet", locale: locale), systemImage: "sparkles.rectangle.stack")
                }

                Button {
                    exportCSV()
                } label: {
                    HStack {
                        Label(L10n.tr("Export Wardrobe CSV", locale: locale), systemImage: "doc.plaintext")
                            .foregroundStyle(ThemeColors.textPrimary)
                        Spacer()
                        Text(L10n.tr("Free", locale: locale))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ThemeColors.statusClean)
                    }
                }

                Button {
                    if storeManager.isPro {
                        exportJSON()
                    } else {
                        router.showPaywall = true
                    }
                } label: {
                    HStack {
                        Label(L10n.tr("Export Full JSON Backup", locale: locale), systemImage: "arrow.up.doc")
                            .foregroundStyle(ThemeColors.textPrimary)
                        Spacer()
                        if !storeManager.isPro {
                            proChip
                        }
                    }
                }

                Button {
                    if storeManager.isPro {
                        showJSONImporter = true
                    } else {
                        router.showPaywall = true
                    }
                } label: {
                    HStack {
                        Label(L10n.tr("Import JSON Backup", locale: locale), systemImage: "arrow.down.doc")
                            .foregroundStyle(ThemeColors.textPrimary)
                        Spacer()
                        if !storeManager.isPro {
                            proChip
                        }
                    }
                }

                Button {
                    recoverAutomaticSnapshot()
                } label: {
                    Label(L10n.tr("Recover Latest Auto-Snapshot", locale: locale), systemImage: "clock.arrow.circlepath")
                }
            } header: {
                Text(L10n.tr("Data & Backups", locale: locale))
            } footer: {
                Text(L10n.tr("Automatic local snapshots protect your wardrobe against unexpected data loss.", locale: locale))
            }

            // Support & Legal
            Section(L10n.tr("Support & Legal", locale: locale)) {
                Button {
                    showPrivacySheet = true
                } label: {
                    Label(L10n.tr("Privacy Policy", locale: locale), systemImage: "lock.shield.fill")
                        .foregroundStyle(ThemeColors.textPrimary)
                }

                Button {
                    activeSafariURL = AppConstants.privacyPolicyURL
                } label: {
                    Label(L10n.tr("Online Privacy Policy", locale: locale), systemImage: "safari")
                        .foregroundStyle(ThemeColors.textPrimary)
                }

                Button {
                    activeSafariURL = AppConstants.appleStandardEULAURL
                } label: {
                    Label(L10n.tr("Terms of Use (EULA)", locale: locale), systemImage: "doc.text")
                        .foregroundStyle(ThemeColors.textPrimary)
                }

                Button {
                    Task { await handleRestorePurchases() }
                } label: {
                    HStack {
                        Label(L10n.tr("Restore Purchases", locale: locale), systemImage: "arrow.clockwise")
                            .foregroundStyle(ThemeColors.textPrimary)
                        Spacer()
                        if isRestoring {
                            ProgressView()
                        }
                    }
                }
                .disabled(isRestoring)

                Button {
                    openURL(AppConstants.appleSubscriptionsManageURL)
                } label: {
                    Label(L10n.tr("Manage Subscriptions", locale: locale), systemImage: "creditcard")
                        .foregroundStyle(ThemeColors.textPrimary)
                }

                Button {
                    activeSafariURL = AppConstants.supportURL
                } label: {
                    Label(L10n.tr("Support & FAQ", locale: locale), systemImage: "questionmark.circle")
                        .foregroundStyle(ThemeColors.textPrimary)
                }

                Button {
                    contactSupport()
                } label: {
                    Label(L10n.tr("Contact Support", locale: locale), systemImage: "envelope")
                        .foregroundStyle(ThemeColors.textPrimary)
                }

                HStack {
                    Text(AppConstants.appDisplayName)
                        .foregroundStyle(ThemeColors.textSecondary)
                    Spacer()
                    Text(appVersionString)
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textTertiary)
                }
            }

            // Danger Zone
            Section {
                Button(role: .destructive) {
                    HapticEngine.warning()
                    showDeleteAllConfirm = true
                } label: {
                    Label(L10n.tr("Delete All Data", locale: locale), systemImage: "trash")
                }
            } footer: {
                Text(L10n.tr("This permanently removes all garments, outfits, wear logs, packing lists, and saved photos from this device.", locale: locale))
            }
        }
        .scrollContentBackground(.hidden)
        .background(ThemeColors.bgPrimary)
        .navigationTitle(L10n.tr("Settings", locale: locale))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsDismissButton {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Done", locale: locale)) { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showPrivacySheet) {
            PrivacyPolicySheetView()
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
        .sheet(item: $exportedShareFile) { file in
            ActivityShareSheet(items: [file.url])
        }
        .fileImporter(
            isPresented: $showJSONImporter,
            allowedContentTypes: [.json]
        ) { result in
            handleJSONImport(result)
        }
        .confirmationDialog(
            L10n.tr("Delete All Data?", locale: locale),
            isPresented: $showDeleteAllConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.tr("Delete All Data", locale: locale), role: .destructive) {
                Task { await deleteAllData() }
            }
            Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
        } message: {
            Text(L10n.tr("This permanently removes all garments, outfits, wear logs, packing lists, and saved photos from this device.", locale: locale))
        }
        .alert(alertTitle, isPresented: $showStatusAlert) {
            if alertShowsOpenSettings {
                Button(L10n.tr("Open Settings", locale: locale)) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } else {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            }
        } message: {
            Text(alertMessage)
        }
    }

    // MARK: - Pro Card & Badge

    private var proStatusCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if storeManager.isPro {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(ThemeColors.statusCleanBg)
                            .frame(width: 44, height: 44)
                        Image(systemName: "crown.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.statusClean)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("Pro Unlocked", locale: locale))
                            .font(.headline)
                            .foregroundStyle(ThemeColors.textPrimary)
                        Text(L10n.tr("Thank you for supporting independent, privacy-first software.", locale: locale))
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                }
            } else {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(ThemeColors.proGoldBg)
                            .frame(width: 44, height: 44)
                        Image(systemName: "crown.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.proGold)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("ClosetCraft Pro", locale: locale))
                            .font(.headline)
                            .foregroundStyle(ThemeColors.textPrimary)
                        Text(L10n.tr("Pay once. No subscriptions required. No AI credits. No ads.", locale: locale))
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                }

                Button {
                    HapticEngine.impact(.light)
                    router.showPaywall = true
                } label: {
                    Text(L10n.tr("Upgrade to Pro", locale: locale))
                }
                .buttonStyle(ClosetPrimaryButtonStyle())
            }
        }
        .closetCard(padding: 16, cornerRadius: 18)
    }

    private var proChip: some View {
        Text(L10n.tr("Pro", locale: locale))
            .font(.caption.weight(.bold))
            .foregroundStyle(ThemeColors.proGold)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Capsule().fill(ThemeColors.proGoldBg))
    }

    // MARK: - Actions

    private func updateMorningReminder(enabled: Bool) async {
        if enabled {
            let granted = await ClosetNotificationScheduler.shared.requestAuthorization()
            preferences.hasRequestedNotifications = true
            if granted {
                preferences.morningReminderEnabled = true
                resyncAll()
            } else {
                preferences.morningReminderEnabled = false
                presentAlert(
                    title: L10n.tr("Notifications Disabled", locale: locale),
                    message: L10n.tr("Enable notifications for ClosetCraft in iOS Settings to receive morning outfit reminders.", locale: locale),
                    showsOpenSettings: true
                )
            }
        } else {
            preferences.morningReminderEnabled = false
            resyncAll()
        }
    }

    private func sendTestNotification() async {
        let granted = await ClosetNotificationScheduler.shared.requestAuthorization()
        guard granted else {
            presentAlert(
                title: L10n.tr("Notifications Disabled", locale: locale),
                message: L10n.tr("Enable notifications for ClosetCraft in iOS Settings to receive morning outfit reminders.", locale: locale),
                showsOpenSettings: true
            )
            return
        }

        let scheduled = await ClosetNotificationScheduler.shared.sendTestNotification(locale: locale)
        if scheduled {
            HapticEngine.success()
            presentAlert(
                title: L10n.tr("Test Notification Scheduled", locale: locale),
                message: L10n.tr("You will receive a preview banner in 2 seconds.", locale: locale)
            )
        } else {
            presentAlert(
                title: L10n.tr("Notifications Disabled", locale: locale),
                message: L10n.tr("Enable notifications for ClosetCraft in iOS Settings to receive morning outfit reminders.", locale: locale),
                showsOpenSettings: true
            )
        }
    }

    private func loadDemoCloset() {
        HapticEngine.impact(.light)
        let inserted = DemoDataSeeder.seedIfNeeded(
            in: modelContext,
            imageStorage: .shared,
            currencyCode: preferences.currencyCode,
            locale: locale
        )
        try? modelContext.save()
        resyncAll(saveAutoSnapshot: inserted > 0)

        if inserted > 0 {
            HapticEngine.success()
            presentAlert(
                title: L10n.tr("Sample Closet Loaded", locale: locale),
                message: L10n.tr("Loaded %lld sample garments, 3 outfits, and 1 packing list.", locale: locale, arguments: [Int64(inserted)])
            )
        } else {
            presentAlert(
                title: L10n.tr("My Closet", locale: locale),
                message: L10n.tr("Your closet already contains garments. Clear existing items first if you want to load sample data.", locale: locale)
            )
        }
    }

    private func exportCSV() {
        do {
            let url = try ClosetBackupService.writeCSVFile(
                items: allItems,
                currencyCode: preferences.currencyCode
            )
            presentShareFile(url)
        } catch {
            presentAlert(title: L10n.tr("Export", locale: locale), message: error.localizedDescription)
        }
    }

    private func exportJSON() {
        do {
            let url = try ClosetBackupService.writeJSONFile(
                items: allItems,
                outfits: allOutfits,
                logs: allLogs,
                packingLists: allPackingLists,
                currencyCode: preferences.currencyCode
            )
            presentShareFile(url)
        } catch {
            presentAlert(title: L10n.tr("Export", locale: locale), message: error.localizedDescription)
        }
    }

    private func presentShareFile(_ url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            presentAlert(
                title: L10n.tr("Export", locale: locale),
                message: L10n.tr("Could not export your wardrobe file.", locale: locale)
            )
            return
        }
        HapticEngine.success()
        exportedShareFile = ShareableExportFile(url: url)
    }

    private func handleJSONImport(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            presentAlert(title: L10n.tr("Import", locale: locale), message: error.localizedDescription)
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let decoded = try ClosetBackupService.decodeJSONBackup(data)
                applyDecodedBackup(decoded)
            } catch {
                presentAlert(
                    title: L10n.tr("Import", locale: locale),
                    message: L10n.tr("The selected file is not a valid ClosetCraft JSON backup.", locale: locale)
                )
            }
        }
    }

    private func recoverAutomaticSnapshot() {
        guard let decoded = ClosetBackupService.loadLatestAutomaticSnapshot() else {
            presentAlert(
                title: L10n.tr("Recover Latest Auto-Snapshot", locale: locale),
                message: L10n.tr("No automatic local snapshot is available yet.", locale: locale)
            )
            return
        }
        applyDecodedBackup(decoded)
    }

    private func applyDecodedBackup(_ decoded: DecodedClosetBackup) {
        let freshItems = (try? modelContext.fetch(FetchDescriptor<ClothingItem>())) ?? allItems
        let freshOutfits = (try? modelContext.fetch(FetchDescriptor<OutfitCombination>())) ?? allOutfits
        let freshLogs = (try? modelContext.fetch(FetchDescriptor<OutfitLogEntry>())) ?? allLogs
        let freshLists = (try? modelContext.fetch(FetchDescriptor<PackingList>())) ?? allPackingLists

        var seenItemIDs = Set(freshItems.map(\.id))
        var seenOutfitIDs = Set(freshOutfits.map(\.id))
        var seenLogIDs = Set(freshLogs.map(\.id))
        var seenListIDs = Set(freshLists.map(\.id))

        var insertedItems = 0
        for dto in decoded.items where seenItemIDs.insert(dto.id).inserted {
            modelContext.insert(dto.toClothingItem())
            insertedItems += 1
        }

        var insertedOutfits = 0
        for dto in decoded.outfits where seenOutfitIDs.insert(dto.id).inserted {
            modelContext.insert(dto.toOutfitCombination())
            insertedOutfits += 1
        }

        var insertedLogs = 0
        for dto in decoded.logs where seenLogIDs.insert(dto.id).inserted {
            modelContext.insert(dto.toOutfitLogEntry())
            insertedLogs += 1
        }

        var insertedLists = 0
        for dto in decoded.packingLists where seenListIDs.insert(dto.id).inserted {
            modelContext.insert(dto.toPackingList())
            insertedLists += 1
        }

        let totalInserted = insertedItems + insertedOutfits + insertedLogs + insertedLists
        try? modelContext.save()
        resyncAll(saveAutoSnapshot: totalInserted > 0)
        HapticEngine.success()

        if totalInserted == 0 {
            presentAlert(
                title: L10n.tr("Backup Restored", locale: locale),
                message: L10n.tr("All items in this backup already exist in your closet.", locale: locale)
            )
        } else if insertedItems == 0 && insertedOutfits == 0 {
            presentAlert(
                title: L10n.tr("Backup Restored", locale: locale),
                message: "\(L10n.tr("Calendar", locale: locale)): +\(insertedLogs) · \(L10n.tr("Packing Lists", locale: locale)): +\(insertedLists)"
            )
        } else {
            presentAlert(
                title: L10n.tr("Backup Restored", locale: locale),
                message: L10n.tr("Restored %lld items and %lld outfits.", locale: locale, arguments: [Int64(insertedItems), Int64(insertedOutfits)])
            )
        }
    }

    private func handleRestorePurchases() async {
        isRestoring = true
        defer { isRestoring = false }
        let restored = await storeManager.restorePurchases()
        if restored {
            HapticEngine.success()
            presentAlert(
                title: L10n.tr("Pro Unlocked", locale: locale),
                message: L10n.tr("Thank you for supporting independent, privacy-first software.", locale: locale)
            )
        } else {
            presentAlert(
                title: L10n.tr("Restore Purchases", locale: locale),
                message: storeManager.errorMessage
                    ?? L10n.tr("No previous Pro purchases were found for this Apple Account.", locale: locale)
            )
        }
    }

    private func contactSupport() {
        if let url = URL(string: "mailto:\(AppConstants.supportEmail)?subject=ClosetCraft%20Support") {
            openURL(url) { accepted in
                if !accepted {
                    UIPasteboard.general.string = AppConstants.supportEmail
                    presentAlert(
                        title: L10n.tr("Contact Support", locale: locale),
                        message: L10n.tr("Support email copied to clipboard.", locale: locale)
                    )
                }
            }
        } else {
            UIPasteboard.general.string = AppConstants.supportEmail
            presentAlert(
                title: L10n.tr("Contact Support", locale: locale),
                message: L10n.tr("Support email copied to clipboard.", locale: locale)
            )
        }
    }

    private func deleteAllData() async {
        let freshItems = (try? modelContext.fetch(FetchDescriptor<ClothingItem>())) ?? allItems
        let freshOutfits = (try? modelContext.fetch(FetchDescriptor<OutfitCombination>())) ?? allOutfits
        let freshLogs = (try? modelContext.fetch(FetchDescriptor<OutfitLogEntry>())) ?? allLogs
        let freshLists = (try? modelContext.fetch(FetchDescriptor<PackingList>())) ?? allPackingLists

        for item in freshItems {
            ClosetImageStorage.shared.deleteImages(for: item)
            modelContext.delete(item)
        }
        for outfit in freshOutfits {
            modelContext.delete(outfit)
        }
        for log in freshLogs {
            modelContext.delete(log)
        }
        for list in freshLists {
            modelContext.delete(list)
        }
        ClosetImageStorage.shared.cleanupOrphanedImages(referencedFilenames: [])
        GarmentImageMemoryCache.shared.clearAll()
        try? modelContext.save()

        await ClosetNotificationScheduler.shared.cancelAllNotifications()
        resyncAll(saveAutoSnapshot: false)
        HapticEngine.success()
    }

    private func resyncAll(saveAutoSnapshot: Bool = false) {
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: saveAutoSnapshot
        )
    }

    private func presentAlert(title: String, message: String, showsOpenSettings: Bool = false) {
        alertTitle = title
        alertMessage = message
        alertShowsOpenSettings = showsOpenSettings
        showStatusAlert = true
    }
}
