import SwiftData
import SwiftUI
import UniformTypeIdentifiers

public struct SettingsView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    @Query(sort: \BabyProfile.createdAt, order: .forward) private var babies: [BabyProfile]

    private enum ActiveModal: Identifiable {
        case editBaby(BabyProfile)
        case shareFile(ShareableFileItem)
        case privacy
        case webURL(URL)

        var id: String {
            switch self {
            case .editBaby(let baby): return "edit-\(baby.id.uuidString)"
            case .shareFile(let item): return "share-\(item.id.uuidString)"
            case .privacy: return "privacy"
            case .webURL(let url): return "web-\(url.absoluteString)"
            }
        }
    }

    @State private var activeModal: ActiveModal? = nil
    @State private var pendingShareFileURL: URL? = nil
    @State private var showImportPicker = false
    @State private var showResetConfirm = false
    @State private var statusAlertMessage: String? = nil

    public init() {}

    private var activeBaby: BabyProfile? {
        BabySelectorHelper.resolveActiveBaby(babies: babies, preferredID: preferences.activeBabyID)
    }

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack {
            Form {
                // 1. Membership & Honest Pricing
                Section(L10n.tr("CribNote Pro", locale: locale)) {
                    HStack(spacing: 12) {
                        Image(systemName: storeManager.isPro ? "checkmark.seal.fill" : "sparkles")
                            .font(.title2)
                            .foregroundStyle(storeManager.isPro ? ThemeColors.growthEmerald : ThemeColors.brandPrimary)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(storeManager.isPro
                                 ? L10n.tr("CribNote Pro Active", locale: locale)
                                 : L10n.tr("Free Tier · 1 Baby · 0 Ads Forever", locale: locale))
                                .font(AppTypography.cardTitle)
                            Text(storeManager.isPro
                                 ? L10n.tr("Multi-baby, Partner Sync Packs, Pediatrician PDFs, reminders & Widgets unlocked.", locale: locale)
                                 : L10n.tr(
                                    "Upgrade once (%@ Lifetime) for twins/siblings, .cribnote Partner Sync, PDFs & Widgets.",
                                    locale: locale,
                                    arguments: [storeManager.packages.first(where: \.isLifetime)?.localizedPriceString ?? "$12.99"]
                                 ))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }

                    if !storeManager.isPro {
                        Button(L10n.tr("Upgrade to CribNote Pro", locale: locale)) {
                            router.presentPaywallSafely()
                        }
                        .foregroundStyle(ThemeColors.brandPrimary)
                    }

                    Button(L10n.tr("Restore Purchases", locale: locale)) {
                        Task { @MainActor in
                            let ok = await storeManager.restorePurchases()
                            CNSyncService.syncAll(preferences: preferences, isPro: ok, modelContext: modelContext, timerEngine: timerEngine)
                            statusAlertMessage = ok
                                ? L10n.tr("Pro purchase restored successfully.", locale: locale)
                                : L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                        }
                    }
                }

                // 2. Baby Profiles
                Section(L10n.tr("Baby Profiles", locale: locale)) {
                    ForEach(babies) { baby in
                        HStack(spacing: 10) {
                            BabyAvatarBadge(baby: baby, size: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(baby.displayName)
                                    .font(AppTypography.cardTitle)
                                Text(baby.formattedAge(locale: locale))
                                    .font(.caption2)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                            Spacer()
                            if activeBaby?.id == baby.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(ThemeColors.brandPrimary)
                            }
                            Button(L10n.tr("Edit", locale: locale)) {
                                activeModal = .editBaby(baby)
                            }
                            .font(AppTypography.captionBold)
                            .buttonStyle(.borderless)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            preferences.activeBabyID = baby.id
                            HapticEngine.selection()
                        }
                    }
                    .onDelete(perform: deleteBabies)

                    Button {
                        if storeManager.canAddBabyProfile(currentCount: babies.count) {
                            router.showAddBabySheet = true
                        } else {
                            router.presentPaywallSafely()
                        }
                    } label: {
                        Label(L10n.tr("Add Baby Profile", locale: locale), systemImage: storeManager.isPro ? "plus.circle" : "lock.fill")
                    }
                }

                // 3. Partner Sync Pack (.cribnote Zero-Server Merge)
                Section {
                    Button {
                        runProAction {
                            guard let baby = activeBaby else {
                                throw BabyExportError.noDataToExport
                            }
                            return try BabyExportSyncService.writePartnerSyncFile(baby: baby)
                        }
                    } label: {
                        Label(L10n.tr("Share Partner Sync Pack (.cribnote)", locale: locale), systemImage: "person.2.badge.gearshape")
                    }

                    Button {
                        guard storeManager.canUsePartnerSync() else {
                            router.presentPaywallSafely()
                            return
                        }
                        showImportPicker = true
                    } label: {
                        Label(L10n.tr("Import & Merge Partner Sync Pack", locale: locale), systemImage: "square.and.arrow.down.on.square")
                    }
                } header: {
                    Text(L10n.tr("Partner Sync Pack (0đ Server)", locale: locale))
                } footer: {
                    Text(L10n.tr("Send a .cribnote pack via AirDrop, iMessage, or Files to merge feeds, naps, diapers, and growth by UUID without duplicates or cloud accounts.", locale: locale))
                }

                // 4. Pediatrician Reports & Data Backups
                Section(L10n.tr("Pediatrician Reports & Backups", locale: locale)) {
                    Button {
                        runProAction {
                            guard let baby = activeBaby else {
                                throw BabyExportError.noDataToExport
                            }
                            return try BabyExportSyncService.writePediatricianPDFFile(
                                baby: baby,
                                reportDays: 14,
                                volumeUnit: preferences.preferredVolumeUnit,
                                growthSystem: preferences.preferredGrowthUnitSystem,
                                locale: locale
                            )
                        }
                    } label: {
                        Label(L10n.tr("Export Pediatrician PDF (14 Days)", locale: locale), systemImage: "doc.richtext")
                    }

                    Button {
                        runProAction {
                            guard let baby = activeBaby else {
                                throw BabyExportError.noDataToExport
                            }
                            return try BabyExportSyncService.writeCSVFile(
                                baby: baby,
                                volumeUnit: preferences.preferredVolumeUnit,
                                locale: locale
                            )
                        }
                    } label: {
                        Label(L10n.tr("Export CSV Log", locale: locale), systemImage: "tablecells")
                    }

                    Button {
                        runProAction {
                            try BabyExportSyncService.writeJSONBackupFile(babies: babies)
                        }
                    } label: {
                        Label(L10n.tr("Export Full JSON Backup", locale: locale), systemImage: "externaldrive.badge.plus")
                    }

                    Button {
                        guard storeManager.canExportReports() else {
                            router.presentPaywallSafely()
                            return
                        }
                        showImportPicker = true
                    } label: {
                        Label(L10n.tr("Restore JSON Backup", locale: locale), systemImage: "arrow.counterclockwise.circle")
                    }
                }

                // 5. Smart Reminders (UserNotifications)
                Section(L10n.tr("Smart Reminders", locale: locale)) {
                    Toggle(isOn: Binding(
                        get: { preferences.feedReminderEnabled },
                        set: { newValue in
                            handleReminderToggle(feedEnabled: newValue, napEnabled: preferences.napReminderEnabled)
                        }
                    )) {
                        Text(L10n.tr("Feeding Interval Reminder", locale: locale))
                    }

                    if preferences.feedReminderEnabled {
                        Stepper(
                            L10n.tr("Every %.1f hours", locale: locale, arguments: [preferences.feedReminderIntervalHours]),
                            value: $bindablePrefs.feedReminderIntervalHours,
                            in: AppConstants.minFeedReminderHours...AppConstants.maxFeedReminderHours,
                            step: 0.5
                        )
                    }

                    Toggle(isOn: Binding(
                        get: { preferences.napReminderEnabled },
                        set: { newValue in
                            handleReminderToggle(feedEnabled: preferences.feedReminderEnabled, napEnabled: newValue)
                        }
                    )) {
                        Text(L10n.tr("Wake Window Nap Alert", locale: locale))
                    }

                    if preferences.napReminderEnabled {
                        Stepper(
                            L10n.tr("Alert %lld min before window end", locale: locale, arguments: [preferences.napReminderLeadMinutes]),
                            value: $bindablePrefs.napReminderLeadMinutes,
                            in: AppConstants.minNapLeadMinutes...AppConstants.maxNapLeadMinutes,
                            step: 5
                        )
                    }

                    Button(L10n.tr("Send Test Notification", locale: locale)) {
                        sendTestNotification()
                    }
                }

                // 6. Units, Display & Language
                Section(L10n.tr("Units & Preferences", locale: locale)) {
                    Picker(L10n.tr("Bottle & Pump Units", locale: locale), selection: $bindablePrefs.preferredVolumeUnit) {
                        ForEach(VolumeUnit.allCases) { unit in
                            Text(unit.shortLabel(locale: locale)).tag(unit)
                        }
                    }

                    Picker(L10n.tr("Growth Units", locale: locale), selection: $bindablePrefs.preferredGrowthUnitSystem) {
                        ForEach(GrowthUnitSystem.allCases) { sys in
                            Text(sys.localizedTitle(locale: locale)).tag(sys)
                        }
                    }

                    Toggle(L10n.tr("Keep Screen Awake During Timers", locale: locale), isOn: $bindablePrefs.keepScreenAwakeDuringTimer)
                    Toggle(L10n.tr("Haptic Feedback", locale: locale), isOn: $bindablePrefs.hapticsEnabled)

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

                // 7. Sample Data, Privacy & Reset
                Section(L10n.tr("Data & Privacy", locale: locale)) {
                    Button(L10n.tr("Load Sample Baby & 7-Day Logs", locale: locale)) {
                        let inserted = DemoDataSeeder.seedIfNeeded(into: modelContext, locale: locale, forceReset: true)
                        let freshBabies = (try? modelContext.fetch(FetchDescriptor<BabyProfile>())) ?? []
                        preferences.activeBabyID = freshBabies.first?.id
                        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
                        statusAlertMessage = L10n.tr("Loaded sample baby with %lld entries.", locale: locale, arguments: [inserted])
                    }

                    Button(L10n.tr("On-Device Privacy Guarantee", locale: locale)) {
                        activeModal = .privacy
                    }

                    Button(L10n.tr("Privacy Policy", locale: locale)) {
                        activeModal = .privacy
                    }

                    Button(L10n.tr("Online Privacy Policy", locale: locale)) {
                        activeModal = .webURL(AppConstants.privacyPolicyURL)
                    }

                    Button(L10n.tr("Terms (EULA)", locale: locale)) {
                        activeModal = .webURL(AppConstants.appleStandardEULAURL)
                    }

                    Button(L10n.tr("Help & Support", locale: locale)) {
                        activeModal = .webURL(AppConstants.supportURL)
                    }

                    Button(L10n.tr("Replay Onboarding", locale: locale)) {
                        preferences.hasCompletedOnboarding = false
                    }

                    Button(L10n.tr("Reset All Saved Data", locale: locale), role: .destructive) {
                        showResetConfirm = true
                    }
                }
            }
            .navigationTitle(L10n.tr("Settings", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $activeModal, onDismiss: cleanupTempShareFile) { modal in
                switch modal {
                case .editBaby(let baby):
                    AddEditBabySheet(existingBaby: baby)
                case .shareFile(let item):
                    ShareSheet(items: [item.url])
                case .privacy:
                    CribNotePrivacySheetView()
                case .webURL(let url):
                    SafariView(url: url)
                }
            }
            .fileImporter(
                isPresented: $showImportPicker,
                allowedContentTypes: [UTType.json, UTType.data]
            ) { result in
                handleSyncImport(result)
            }
            .alert(L10n.tr("Reset All Saved Data?", locale: locale), isPresented: $showResetConfirm) {
                Button(L10n.tr("Reset", locale: locale), role: .destructive) {
                    deleteAllSavedData()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This permanently deletes all baby profiles, feedings, sleeps, diapers, pumpings, and growth measurements on this device.", locale: locale))
            }
            .alert(L10n.tr("CribNote", locale: locale), isPresented: Binding(
                get: { statusAlertMessage != nil },
                set: { if !$0 { statusAlertMessage = nil } }
            )) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(statusAlertMessage ?? "")
            }
            .onChange(of: preferences.feedReminderIntervalHours) { _, _ in
                CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
            }
            .onChange(of: preferences.napReminderLeadMinutes) { _, _ in
                CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
            }
        }
    }

    @MainActor
    private func runProAction(_ builder: () throws -> URL) {
        guard storeManager.canExportReports() else {
            router.presentPaywallSafely()
            return
        }
        cleanupTempShareFile()
        do {
            let url = try builder()
            pendingShareFileURL = url
            activeModal = .shareFile(ShareableFileItem(url: url))
        } catch {
            statusAlertMessage = error.localizedDescription
        }
    }

    @MainActor
    private func cleanupTempShareFile() {
        if let staleURL = pendingShareFileURL {
            try? FileManager.default.removeItem(at: staleURL)
        }
        pendingShareFileURL = nil
    }

    @MainActor
    private func handleSyncImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                let archive = try BabyExportSyncService.decodeSyncArchive(data)
                let merged = BabyExportSyncService.mergeArchive(archive, into: modelContext)
                CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
                statusAlertMessage = L10n.tr(
                    "Partner Sync merged: %lld new log(s), %lld updated, %lld unchanged.",
                    locale: locale,
                    arguments: [merged.logsInserted, merged.logsUpdated, merged.logsSkipped]
                )
            } catch {
                statusAlertMessage = error.localizedDescription
            }
        case .failure(let error):
            statusAlertMessage = error.localizedDescription
        }
    }

    @MainActor
    private func handleReminderToggle(feedEnabled: Bool, napEnabled: Bool) {
        if (feedEnabled || napEnabled) && !storeManager.canUseReminders() {
            router.presentPaywallSafely()
            return
        }
        preferences.feedReminderEnabled = feedEnabled
        preferences.napReminderEnabled = napEnabled

        if feedEnabled || napEnabled {
            Task { @MainActor in
                let granted = await BabyNotificationScheduler.shared.requestAuthorization()
                if !granted {
                    preferences.feedReminderEnabled = false
                    preferences.napReminderEnabled = false
                    statusAlertMessage = L10n.tr("Notifications are disabled in iOS Settings. Enable notifications for CribNote to receive feed and nap reminders.", locale: locale)
                } else {
                    CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
                }
            }
        } else {
            CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
        }
    }

    @MainActor
    private func sendTestNotification() {
        guard storeManager.canUseReminders() else {
            router.presentPaywallSafely()
            return
        }
        let babyName = activeBaby?.displayName ?? L10n.tr("Baby", locale: locale)
        Task { @MainActor in
            let granted = await BabyNotificationScheduler.shared.requestAuthorization()
            guard granted else {
                statusAlertMessage = L10n.tr("Notifications are disabled in iOS Settings. Enable notifications for CribNote to receive feed and nap reminders.", locale: locale)
                return
            }
            do {
                try await BabyNotificationScheduler.shared.scheduleTestNotification(babyName: babyName, locale: locale)
                statusAlertMessage = L10n.tr("Test reminder scheduled — it will arrive in 3 seconds.", locale: locale)
            } catch {
                statusAlertMessage = error.localizedDescription
            }
        }
    }

    @MainActor
    private func deleteBabies(at offsets: IndexSet) {
        guard babies.count > 1 else {
            statusAlertMessage = L10n.tr("At least one baby profile is required. Use Reset All Saved Data to start fresh.", locale: locale)
            return
        }
        var remainingCount = babies.count
        var deletedIDs = Set<UUID>()
        var hitLastBabyGuard = false

        for index in offsets where babies.indices.contains(index) {
            guard remainingCount > 1 else {
                hitLastBabyGuard = true
                break
            }
            let baby = babies[index]
            timerEngine.discardNursing(for: baby.id)
            timerEngine.discardSleep(for: baby.id)
            deletedIDs.insert(baby.id)
            modelContext.delete(baby)
            remainingCount -= 1
        }
        try? modelContext.save()

        let remaining = ((try? modelContext.fetch(FetchDescriptor<BabyProfile>(sortBy: [SortDescriptor(\.createdAt, order: .forward)]))) ?? [])
            .filter { !deletedIDs.contains($0.id) && !$0.isDeleted }
        preferences.activeBabyID = BabySelectorHelper.resolveActiveBaby(babies: remaining, preferredID: preferences.activeBabyID)?.id
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)

        if hitLastBabyGuard {
            statusAlertMessage = L10n.tr("At least one baby profile is required. Use Reset All Saved Data to start fresh.", locale: locale)
        }
    }

    @MainActor
    private func deleteAllSavedData() {
        timerEngine.clearAll()
        for baby in babies {
            modelContext.delete(baby)
        }
        let starter = BabyProfile(name: L10n.tr("Baby", locale: locale), isPrimary: true)
        modelContext.insert(starter)
        try? modelContext.save()
        preferences.activeBabyID = starter.id
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
        statusAlertMessage = L10n.tr("All saved baby logs have been reset.", locale: locale)
    }
}
