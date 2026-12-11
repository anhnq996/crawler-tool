import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Tab 4: Settings — PulseLog Pro, Multi-Profile manager (Self/Mom/Dad), Morning/Evening/Medication
/// reminders, Apple HealthKit sync, Default Arm/Posture, Doctor PDF/CSV/JSON Backup & Restore,
/// Demo Data loader, Language switcher (System + 23 locales), Privacy Policy & Medical Disclaimer, Support, Delete All.
struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(BPStoreManager.self) private var storeManager
    @Environment(HealthKitSyncService.self) private var healthKit

    @Query(sort: \BPProfile.createdAt, order: .forward) private var profiles: [BPProfile]
    @Query(sort: \BPReading.measuredAt, order: .reverse) private var allReadings: [BPReading]

    @State private var editingProfile: BPProfile? = nil
    @State private var profilePendingDelete: BPProfile? = nil
    @State private var showNewProfileSheet = false
    @State private var showPrivacySheet = false
    @State private var activeSafariLink: SafariLinkItem? = nil
    @State private var showDeleteAllConfirm = false
    @State private var showJSONImporter = false
    @State private var pdfPreviewFile: ShareableFileItem? = nil
    @State private var exportedShareFile: ShareableFileItem? = nil
    @State private var isRestoring = false

    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var alertShowsOpenSettings = false
    @State private var showStatusAlert = false

    @FocusState private var isMedicationFieldFocused: Bool

    private var activeProfile: BPProfile? {
        ActiveProfileResolver.resolve(profiles: profiles, preferences: preferences)
    }

    private var appVersionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                // Pro Status Card
                Section {
                    proStatusCard
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                // Multi-Profile Manager
                Section(L10n.tr("Profiles", locale: locale)) {
                    ForEach(profiles) { profile in
                        let isSelected = profile.id == activeProfile?.id
                        HStack(spacing: 12) {
                            Button {
                                HapticEngine.selection()
                                preferences.selectedProfileID = profile.id
                                resyncAll()
                            } label: {
                                HStack(spacing: 12) {
                                    BPProfileAvatar(
                                        initials: profile.initials,
                                        accentHex: profile.accentColorHex,
                                        size: 34
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(profile.displayTitle)
                                            .font(.headline)
                                            .foregroundStyle(ThemeColors.textPrimary)
                                        Text("\(L10n.tr("Target BP", locale: locale)): \(profile.targetReadingText)")
                                            .font(.caption)
                                            .monospacedDigit()
                                            .foregroundStyle(ThemeColors.textSecondary)
                                    }
                                    Spacer()
                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(ThemeColors.brandPrimary)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                HapticEngine.selection()
                                editingProfile = profile
                            } label: {
                                Image(systemName: "pencil.circle")
                                    .font(.title3)
                                    .foregroundStyle(ThemeColors.textTertiary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L10n.tr("Edit Profile", locale: locale))
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if !profile.isPrimary {
                                Button(role: .destructive) {
                                    HapticEngine.warning()
                                    profilePendingDelete = profile
                                } label: {
                                    Label(L10n.tr("Delete Profile", locale: locale), systemImage: "trash")
                                }
                            }
                        }
                    }

                    Button {
                        HapticEngine.selection()
                        if storeManager.canAddProfile(currentCount: profiles.count) {
                            showNewProfileSheet = true
                        } else {
                            router.showPaywall = true
                        }
                    } label: {
                        HStack {
                            Label(L10n.tr("Add Profile", locale: locale), systemImage: "person.badge.plus")
                                .foregroundStyle(ThemeColors.brandPrimary)
                            Spacer()
                            if !storeManager.canAddProfile(currentCount: profiles.count) {
                                proBadgePill
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                // Reminders
                Section(L10n.tr("Reminders", locale: locale)) {
                    Toggle(
                        L10n.tr("Morning Check-in", locale: locale),
                        isOn: reminderToggleBinding(
                            get: { preferences.morningReminderEnabled },
                            set: { preferences.morningReminderEnabled = $0 }
                        )
                    )
                    .tint(ThemeColors.brandPrimary)

                    if preferences.morningReminderEnabled {
                        DatePicker(
                            L10n.tr("Morning", locale: locale),
                            selection: timeBinding(
                                getHour: { preferences.morningReminderHour },
                                getMinute: { preferences.morningReminderMinute },
                                set: { h, m in
                                    preferences.morningReminderHour = h
                                    preferences.morningReminderMinute = m
                                    resyncAll()
                                }
                            ),
                            displayedComponents: [.hourAndMinute]
                        )
                    }

                    Toggle(
                        L10n.tr("Evening Check-in", locale: locale),
                        isOn: reminderToggleBinding(
                            get: { preferences.eveningReminderEnabled },
                            set: { preferences.eveningReminderEnabled = $0 }
                        )
                    )
                    .tint(ThemeColors.brandPrimary)

                    if preferences.eveningReminderEnabled {
                        DatePicker(
                            L10n.tr("Evening", locale: locale),
                            selection: timeBinding(
                                getHour: { preferences.eveningReminderHour },
                                getMinute: { preferences.eveningReminderMinute },
                                set: { h, m in
                                    preferences.eveningReminderHour = h
                                    preferences.eveningReminderMinute = m
                                    resyncAll()
                                }
                            ),
                            displayedComponents: [.hourAndMinute]
                        )
                    }

                    Toggle(
                        L10n.tr("Medication Reminder", locale: locale),
                        isOn: reminderToggleBinding(
                            get: { preferences.medicationReminderEnabled },
                            set: { preferences.medicationReminderEnabled = $0 }
                        )
                    )
                    .tint(ThemeColors.brandPrimary)

                    if preferences.medicationReminderEnabled {
                        DatePicker(
                            L10n.tr("Medication", locale: locale),
                            selection: timeBinding(
                                getHour: { preferences.medicationReminderHour },
                                getMinute: { preferences.medicationReminderMinute },
                                set: { h, m in
                                    preferences.medicationReminderHour = h
                                    preferences.medicationReminderMinute = m
                                    resyncAll()
                                }
                            ),
                            displayedComponents: [.hourAndMinute]
                        )

                        TextField(
                            L10n.tr("Medication Name", locale: locale),
                            text: Binding(
                                get: { preferences.medicationReminderLabel },
                                set: { preferences.medicationReminderLabel = $0 }
                            )
                        )
                        .focused($isMedicationFieldFocused)
                        .onSubmit {
                            resyncAll()
                        }
                        .onChange(of: isMedicationFieldFocused) { _, focused in
                            if !focused {
                                resyncAll()
                            }
                        }
                    }

                    Button {
                        Task { await sendTestNotification() }
                    } label: {
                        Label(L10n.tr("Send Test Reminder", locale: locale), systemImage: "bell.badge.fill")
                    }
                }

                // Apple HealthKit
                Section(L10n.tr("Apple Health", locale: locale)) {
                    if !healthKit.isAvailable {
                        Text(L10n.tr("Apple Health is not available on this device.", locale: locale))
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    } else {
                        HStack {
                            Toggle(
                                L10n.tr("Sync with Apple Health", locale: locale),
                                isOn: Binding(
                                    get: { preferences.healthKitAutoSyncEnabled && storeManager.canUseHealthKitSync() },
                                    set: { newValue in
                                        handleHealthKitToggle(newValue)
                                    }
                                )
                            )
                            .tint(ThemeColors.brandPrimary)

                            if !storeManager.canUseHealthKitSync() {
                                proBadgePill
                            }
                        }

                        Button {
                            Task { await performHealthKitSyncNow() }
                        } label: {
                            HStack {
                                Label(L10n.tr("Sync Now", locale: locale), systemImage: "arrow.triangle.2.circlepath")
                                    .foregroundStyle(ThemeColors.brandPrimary)
                                Spacer()
                                if healthKit.isSyncing {
                                    ProgressView()
                                } else if !storeManager.canUseHealthKitSync() {
                                    proBadgePill
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(healthKit.isSyncing)

                        if let syncedAt = healthKit.lastSyncedAt {
                            Text(L10n.tr(
                                "Last synced %@",
                                locale: locale,
                                arguments: [BPFormatting.formatDateTime(syncedAt, locale: locale)]
                            ))
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textTertiary)
                        }
                    }
                }

                // Default Measurement Preferences
                Section(L10n.tr("Default Measurement Settings", locale: locale)) {
                    Picker(
                        L10n.tr("Arm", locale: locale),
                        selection: Binding(
                            get: { preferences.defaultArm },
                            set: { preferences.defaultArm = $0 }
                        )
                    ) {
                        ForEach(MeasurementArm.allCases) { arm in
                            Text(L10n.tr(arm.localizedTitleKey, locale: locale)).tag(arm)
                        }
                    }

                    Picker(
                        L10n.tr("Posture", locale: locale),
                        selection: Binding(
                            get: { preferences.defaultPosture },
                            set: { preferences.defaultPosture = $0 }
                        )
                    ) {
                        ForEach(MeasurementPosture.allCases) { posture in
                            Text(L10n.tr(posture.localizedTitleKey, locale: locale)).tag(posture)
                        }
                    }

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
                Section(L10n.tr("Data & Backup", locale: locale)) {
                    Button {
                        exportDoctorPDF()
                    } label: {
                        HStack {
                            Label(L10n.tr("Export Doctor PDF", locale: locale), systemImage: "doc.richtext.fill")
                                .foregroundStyle(ThemeColors.textPrimary)
                            Spacer()
                            if !storeManager.canExportDoctorPDF() {
                                proBadgePill
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        exportCSV()
                    } label: {
                        HStack {
                            Label(L10n.tr("Export CSV", locale: locale), systemImage: "doc.plaintext")
                                .foregroundStyle(ThemeColors.textPrimary)
                            Spacer()
                            Text(L10n.tr("Free", locale: locale))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ThemeColors.bpNormal)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        if storeManager.canUseFullHistoryExport() {
                            exportJSON()
                        } else {
                            router.showPaywall = true
                        }
                    } label: {
                        HStack {
                            Label(L10n.tr("Export JSON Backup", locale: locale), systemImage: "arrow.up.doc")
                                .foregroundStyle(ThemeColors.textPrimary)
                            Spacer()
                            if !storeManager.canUseFullHistoryExport() {
                                proBadgePill
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        if storeManager.canUseFullHistoryExport() {
                            showJSONImporter = true
                        } else {
                            router.showPaywall = true
                        }
                    } label: {
                        HStack {
                            Label(L10n.tr("Restore JSON Backup", locale: locale), systemImage: "arrow.down.doc")
                                .foregroundStyle(ThemeColors.textPrimary)
                            Spacer()
                            if !storeManager.canUseFullHistoryExport() {
                                proBadgePill
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        loadSampleData()
                    } label: {
                        Label(L10n.tr("Load Sample Data", locale: locale), systemImage: "sparkles.rectangle.stack")
                    }
                }

                // Privacy, Legal & Support
                Section(L10n.tr("Privacy & Medical Notice", locale: locale)) {
                    Button {
                        showPrivacySheet = true
                    } label: {
                        Label(L10n.tr("Privacy & Medical Notice", locale: locale), systemImage: "lock.shield.fill")
                            .foregroundStyle(ThemeColors.textPrimary)
                    }

                    Button {
                        activeSafariLink = SafariLinkItem(url: AppConstants.privacyPolicyURL)
                    } label: {
                        Label(L10n.tr("Privacy Policy", locale: locale), systemImage: "hand.raised.fill")
                            .foregroundStyle(ThemeColors.textPrimary)
                    }

                    Button {
                        activeSafariLink = SafariLinkItem(url: AppConstants.appleStandardEULAURL)
                    } label: {
                        Label(L10n.tr("Terms of Use (EULA)", locale: locale), systemImage: "doc.text")
                            .foregroundStyle(ThemeColors.textPrimary)
                    }

                    Button {
                        activeSafariLink = SafariLinkItem(url: AppConstants.supportURL)
                    } label: {
                        Label(L10n.tr("Help & Support", locale: locale), systemImage: "questionmark.circle")
                            .foregroundStyle(ThemeColors.textPrimary)
                    }

                    Button {
                        activeSafariLink = SafariLinkItem(url: AppConstants.ahaGuidelinesURL)
                    } label: {
                        Label(L10n.tr("AHA Blood Pressure Guidelines", locale: locale), systemImage: "heart.text.square")
                            .foregroundStyle(ThemeColors.textPrimary)
                    }

                    Button {
                        Task { await restorePurchases() }
                    } label: {
                        HStack {
                            Label(L10n.tr("Restore Purchases", locale: locale), systemImage: "arrow.clockwise")
                                .foregroundStyle(ThemeColors.textPrimary)
                            Spacer()
                            if isRestoring {
                                ProgressView()
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isRestoring)

                    Button {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    } label: {
                        Label(L10n.tr("Manage Subscription", locale: locale), systemImage: "creditcard")
                            .foregroundStyle(ThemeColors.textPrimary)
                    }

                    Button {
                        contactSupport()
                    } label: {
                        Label(L10n.tr("Contact Support", locale: locale), systemImage: "envelope")
                            .foregroundStyle(ThemeColors.textPrimary)
                    }

                    HStack {
                        Text(L10n.tr("Version", locale: locale))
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
                    Text(L10n.tr("All blood pressure readings, profiles, notes, and PDF reports are created and stored exclusively on your device. PulseLog has no user accounts, no ad networks, and no analytics trackers.", locale: locale))
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle(L10n.tr("Settings", locale: locale))
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done", locale: locale)) {
                        isMedicationFieldFocused = false
                    }
                    .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showNewProfileSheet) {
                ProfileEditorSheet(
                    existingProfile: nil,
                    onSave: { created in
                        preferences.selectedProfileID = created.id
                        resyncAll()
                    }
                )
                .environment(\.locale, locale)
            }
            .sheet(item: $editingProfile) { profile in
                ProfileEditorSheet(
                    existingProfile: profile,
                    onSave: { _ in
                        resyncAll()
                    },
                    onDelete: {
                        resyncAll()
                    }
                )
                .environment(\.locale, locale)
            }
            .sheet(isPresented: $showPrivacySheet) {
                PrivacyMedicalNoticeSheet()
                    .environment(\.locale, locale)
            }
            .sheet(item: $activeSafariLink) { item in
                SafariView(url: item.url)
                    .ignoresSafeArea()
            }
            .sheet(item: $pdfPreviewFile) { file in
                let readingsForProfile = activeProfile.map { profile in
                    allReadings.filter { $0.profileID == profile.id }
                } ?? allReadings
                DoctorPDFPreviewSheet(
                    fileURL: file.url,
                    readings: readingsForProfile,
                    profileName: activeProfile?.displayTitle ?? L10n.tr("Me", locale: locale),
                    targetSystolic: activeProfile?.targetSystolic ?? 120,
                    targetDiastolic: activeProfile?.targetDiastolic ?? 80,
                    isPro: storeManager.isPro,
                    initialRange: .allTime
                )
                .environment(\.locale, locale)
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
                    deleteAllData()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This permanently removes all profiles and blood pressure readings from this device. This cannot be undone.", locale: locale))
            }
            .confirmationDialog(
                L10n.tr("Delete Profile?", locale: locale),
                isPresented: Binding(
                    get: { profilePendingDelete != nil },
                    set: { if !$0 { profilePendingDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button(L10n.tr("Delete Profile", locale: locale), role: .destructive) {
                    if let target = profilePendingDelete {
                        deleteSecondaryProfile(target)
                    }
                    profilePendingDelete = nil
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {
                    profilePendingDelete = nil
                }
            } message: {
                Text(L10n.tr("This removes this profile and its readings from this device.", locale: locale))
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
    }

    // MARK: - Subviews

    private var proBadgePill: some View {
        Text(L10n.tr("Pro", locale: locale))
            .font(.caption2.weight(.bold))
            .foregroundStyle(ThemeColors.proGold)
            .padding(.horizontal, 8)
            .padding(.vertical, 2.5)
            .background(Capsule().fill(ThemeColors.proGoldBg))
    }

    private var proStatusCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if storeManager.isPro {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(ThemeColors.bpNormalBg)
                            .frame(width: 44, height: 44)
                        Image(systemName: "crown.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.bpNormal)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("Pro Active", locale: locale))
                            .font(.headline)
                            .foregroundStyle(ThemeColors.textPrimary)
                        Text(L10n.tr("Thank you for supporting private, ad-free health software.", locale: locale))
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
                        Text(L10n.tr("PulseLog Pro", locale: locale))
                            .font(.headline)
                            .foregroundStyle(ThemeColors.textPrimary)
                        Text(L10n.tr("Pay Once. Own It Forever.", locale: locale))
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                }

                Button {
                    HapticEngine.impact(.light)
                    router.showPaywall = true
                } label: {
                    Text(L10n.tr("Unlock PulseLog Pro", locale: locale))
                }
                .buttonStyle(PulsePrimaryButtonStyle())
            }

            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "person.crop.circle.badge.checkmark")
                    .font(.caption)
                    .foregroundStyle(ThemeColors.bpNormal)
                    .padding(.top, 1)
                Text(L10n.tr("No account required. Pro is securely linked to your Apple ID — tap Restore Purchases anytime on any device.", locale: locale))
                    .font(.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .pulseCard(padding: 16, cornerRadius: 18)
    }

    // MARK: - Bindings & Reminder Helpers

    private func reminderToggleBinding(
        get: @escaping () -> Bool,
        set: @escaping (Bool) -> Void
    ) -> Binding<Bool> {
        Binding(
            get: get,
            set: { newValue in
                if newValue {
                    Task { @MainActor in
                        let granted = await BPNotificationScheduler.shared.requestAuthorization()
                        preferences.hasRequestedNotifications = true
                        if granted {
                            set(true)
                            resyncAll()
                        } else {
                            set(false)
                            presentAlert(
                                title: L10n.tr("Notifications Disabled", locale: locale),
                                message: L10n.tr("Enable notifications in Settings to receive daily blood pressure reminders.", locale: locale),
                                showsOpenSettings: true
                            )
                        }
                    }
                } else {
                    set(false)
                    resyncAll()
                }
            }
        )
    }

    private func timeBinding(
        getHour: @escaping () -> Int,
        getMinute: @escaping () -> Int,
        set: @escaping (Int, Int) -> Void
    ) -> Binding<Date> {
        Binding(
            get: {
                var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                comps.hour = getHour()
                comps.minute = getMinute()
                return Calendar.current.date(from: comps) ?? Date()
            },
            set: { date in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
                set(comps.hour ?? 8, comps.minute ?? 0)
            }
        )
    }

    private func sendTestNotification() async {
        let granted = await BPNotificationScheduler.shared.requestAuthorization()
        preferences.hasRequestedNotifications = true
        guard granted else {
            presentAlert(
                title: L10n.tr("Notifications Disabled", locale: locale),
                message: L10n.tr("Enable notifications in Settings to receive daily blood pressure reminders.", locale: locale),
                showsOpenSettings: true
            )
            return
        }
        do {
            try await BPNotificationScheduler.shared.scheduleTestNotification(locale: locale)
            HapticEngine.success()
            presentAlert(
                title: L10n.tr("Test Reminder Scheduled", locale: locale),
                message: L10n.tr("You will receive a test notification in 3 seconds.", locale: locale)
            )
        } catch {
            presentAlert(title: L10n.tr("Reminders", locale: locale), message: error.localizedDescription)
        }
    }

    // MARK: - Apple HealthKit Actions

    private func handleHealthKitToggle(_ enabled: Bool) {
        guard storeManager.canUseHealthKitSync() else {
            router.showPaywall = true
            return
        }
        if !enabled {
            preferences.healthKitAutoSyncEnabled = false
            return
        }
        Task { @MainActor in
            let granted = await healthKit.requestAuthorization()
            if granted && healthKit.isAuthorized {
                preferences.healthKitAutoSyncEnabled = true
                HapticEngine.success()
            } else {
                preferences.healthKitAutoSyncEnabled = false
                presentAlert(
                    title: L10n.tr("Apple Health", locale: locale),
                    message: healthKit.lastErrorMessage
                        ?? L10n.tr("Apple Health permission has not been granted. Enable access in the Health app.", locale: locale),
                    showsOpenSettings: true
                )
            }
        }
    }

    private func performHealthKitSyncNow() async {
        guard storeManager.canUseHealthKitSync() else {
            router.showPaywall = true
            return
        }
        let granted = await healthKit.requestAuthorization()
        guard granted || healthKit.isAuthorized || healthKit.hasCompletedAuthorizationPrompt else {
            presentAlert(
                title: L10n.tr("Apple Health", locale: locale),
                message: healthKit.lastErrorMessage
                    ?? L10n.tr("Apple Health permission has not been granted. Enable access in the Health app.", locale: locale),
                showsOpenSettings: true
            )
            return
        }

        let targetProfile = activeProfile ?? DemoDataSeeder.ensurePrimaryProfile(in: modelContext, locale: locale)
        do {
            let targetProfileID = targetProfile.id
            var exportedCount = 0
            if healthKit.isAuthorized {
                let currentProfileReadings = ((try? modelContext.fetch(FetchDescriptor<BPReading>())) ?? allReadings)
                    .filter { $0.profileID == targetProfileID && $0.healthKitSampleID == nil }
                let exportResult = await healthKit.exportUnsyncedReadings(currentProfileReadings)
                exportedCount = exportResult.exportedCount
                if exportedCount > 0 {
                    try? modelContext.save()
                }
            }

            let freshReadings = (try? modelContext.fetch(FetchDescriptor<BPReading>())) ?? allReadings
            let imported = try await healthKit.importNewReadings(
                existingReadings: freshReadings,
                profileID: targetProfileID
            )
            for item in imported {
                modelContext.insert(item)
            }
            if !imported.isEmpty {
                try? modelContext.save()
            }
            if exportedCount > 0 || !imported.isEmpty {
                resyncAll()
            }
            HapticEngine.success()
            if exportedCount == 0 && imported.isEmpty {
                presentAlert(
                    title: L10n.tr("Health Sync Complete", locale: locale),
                    message: L10n.tr("No new readings found in Apple Health.", locale: locale)
                )
            } else if exportedCount > 0 && imported.isEmpty {
                presentAlert(
                    title: L10n.tr("Health Sync Complete", locale: locale),
                    message: L10n.tr("Exported %lld readings to Apple Health.", locale: locale, arguments: [Int64(exportedCount)])
                )
            } else if exportedCount == 0 && !imported.isEmpty {
                presentAlert(
                    title: L10n.tr("Health Sync Complete", locale: locale),
                    message: L10n.tr("Imported %lld readings from Apple Health.", locale: locale, arguments: [Int64(imported.count)])
                )
            } else {
                presentAlert(
                    title: L10n.tr("Health Sync Complete", locale: locale),
                    message: L10n.tr(
                        "Exported %lld readings and imported %lld readings with Apple Health.",
                        locale: locale,
                        arguments: [Int64(exportedCount), Int64(imported.count)]
                    )
                )
            }
        } catch {
            presentAlert(title: L10n.tr("Apple Health", locale: locale), message: error.localizedDescription)
        }
    }

    // MARK: - Exports, Backup & Sample Data

    private func exportDoctorPDF() {
        guard storeManager.canExportDoctorPDF() else {
            router.showPaywall = true
            return
        }
        let readingsForProfile = activeProfile.map { profile in
            allReadings.filter { $0.profileID == profile.id }
        } ?? allReadings

        do {
            let url = try BPExportService.writeDoctorPDFFile(
                readings: readingsForProfile,
                profileName: activeProfile?.displayTitle ?? L10n.tr("Me", locale: locale),
                rangeTitle: L10n.tr("All Time", locale: locale),
                targetSystolic: activeProfile?.targetSystolic ?? 120,
                targetDiastolic: activeProfile?.targetDiastolic ?? 80,
                locale: locale
            )
            HapticEngine.success()
            pdfPreviewFile = ShareableFileItem(url: url)
        } catch {
            presentAlert(title: L10n.tr("Doctor PDF Report", locale: locale), message: error.localizedDescription)
        }
    }

    private func exportCSV() {
        let accessible = BPAnalytics.accessibleReadings(
            from: allReadings,
            isPro: storeManager.isPro,
            referenceDate: Date(),
            calendar: .current
        )
        guard !accessible.isEmpty else {
            presentAlert(
                title: L10n.tr("Export CSV", locale: locale),
                message: L10n.tr("There are no readings available to export.", locale: locale)
            )
            return
        }
        do {
            let url = try BPExportService.writeCSVFile(readings: accessible, profiles: profiles, locale: locale)
            HapticEngine.success()
            exportedShareFile = ShareableFileItem(url: url)
        } catch {
            presentAlert(title: L10n.tr("Export CSV", locale: locale), message: error.localizedDescription)
        }
    }

    private func exportJSON() {
        do {
            let url = try BPExportService.writeJSONFile(profiles: profiles, readings: allReadings)
            HapticEngine.success()
            exportedShareFile = ShareableFileItem(url: url)
        } catch {
            presentAlert(title: L10n.tr("Export JSON Backup", locale: locale), message: error.localizedDescription)
        }
    }

    private func handleJSONImport(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            presentAlert(title: L10n.tr("Restore JSON Backup", locale: locale), message: error.localizedDescription)
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let decoded = try BPExportService.decodeJSONBackup(data)
                let importedCount = BPBackupRestoreHelper.restore(
                    decoded: decoded,
                    into: modelContext,
                    preferences: preferences,
                    locale: locale
                )
                resyncAll()
                HapticEngine.success()

                if importedCount == 0 && !decoded.readings.isEmpty {
                    presentAlert(
                        title: L10n.tr("Backup Restored", locale: locale),
                        message: L10n.tr("All readings in this backup are already present on your device.", locale: locale)
                    )
                } else {
                    presentAlert(
                        title: L10n.tr("Backup Restored", locale: locale),
                        message: L10n.tr("Imported %lld new readings.", locale: locale, arguments: [Int64(importedCount)])
                    )
                }
            } catch {
                presentAlert(title: L10n.tr("Restore JSON Backup", locale: locale), message: error.localizedDescription)
            }
        }
    }

    private func loadSampleData() {
        HapticEngine.impact(.light)
        let inserted = DemoDataSeeder.seedIfNeeded(
            into: modelContext,
            locale: locale,
            forceReset: false
        )
        try? modelContext.save()
        resyncAll()

        if inserted > 0 {
            HapticEngine.success()
            presentAlert(
                title: L10n.tr("Sample Data Loaded", locale: locale),
                message: L10n.tr("Added %lld sample readings so you can explore trends and PDF reports.", locale: locale, arguments: [Int64(inserted)])
            )
        } else {
            presentAlert(
                title: L10n.tr("Load Sample Data", locale: locale),
                message: L10n.tr("You already have readings logged. Delete existing data first if you want to load sample data.", locale: locale)
            )
        }
    }

    // MARK: - Restore, Support & Delete All

    private func restorePurchases() async {
        isRestoring = true
        defer { isRestoring = false }
        let restored = await storeManager.restorePurchases()
        if restored {
            HapticEngine.success()
            presentAlert(
                title: L10n.tr("Pro Active", locale: locale),
                message: L10n.tr("Thank you for supporting private, ad-free health software.", locale: locale)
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
        let email = AppConstants.supportEmail
        if let url = URL(string: "mailto:\(email)?subject=PulseLog%20Support") {
            openURL(url) { accepted in
                if !accepted {
                    UIPasteboard.general.string = email
                    presentAlert(
                        title: L10n.tr("Support Email Copied", locale: locale),
                        message: L10n.tr("Mail app is unavailable. Copied %@ to your clipboard.", locale: locale, arguments: [email])
                    )
                }
            }
        } else {
            UIPasteboard.general.string = email
            presentAlert(
                title: L10n.tr("Support Email Copied", locale: locale),
                message: L10n.tr("Mail app is unavailable. Copied %@ to your clipboard.", locale: locale, arguments: [email])
            )
        }
    }

    private func deleteSecondaryProfile(_ profile: BPProfile) {
        guard !profile.isPrimary else { return }
        let targetID = profile.id

        let descriptor = FetchDescriptor<BPReading>(
            predicate: #Predicate<BPReading> { $0.profileID == targetID }
        )
        let profileReadings = (try? modelContext.fetch(descriptor)) ?? []
        for reading in profileReadings {
            modelContext.delete(reading)
        }
        modelContext.delete(profile)
        try? modelContext.save()

        if preferences.selectedProfileID == targetID {
            let primary = DemoDataSeeder.ensurePrimaryProfile(in: modelContext, locale: locale)
            preferences.selectedProfileID = primary.id
        }

        resyncAll()
        HapticEngine.success()
    }

    private func deleteAllData() {
        let freshReadings = (try? modelContext.fetch(FetchDescriptor<BPReading>())) ?? allReadings
        for reading in freshReadings {
            modelContext.delete(reading)
        }
        let freshProfiles = (try? modelContext.fetch(FetchDescriptor<BPProfile>())) ?? profiles
        for profile in freshProfiles {
            modelContext.delete(profile)
        }
        try? modelContext.save()

        let primary = DemoDataSeeder.ensurePrimaryProfile(in: modelContext, locale: locale)
        preferences.selectedProfileID = primary.id
        preferences.morningReminderEnabled = false
        preferences.eveningReminderEnabled = false
        preferences.medicationReminderEnabled = false

        resyncAll()
        HapticEngine.success()
    }

    private func resyncAll() {
        BPSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            modelContext: modelContext
        )
    }

    private func presentAlert(title: String, message: String, showsOpenSettings: Bool = false) {
        alertTitle = title
        alertMessage = message
        alertShowsOpenSettings = showsOpenSettings
        showStatusAlert = true
    }
}

// MARK: - Profile Editor Sheet (Shared by Dashboard & Settings)

struct ProfileEditorSheet: View {
    let existingProfile: BPProfile?
    let onSave: (BPProfile) -> Void
    var onDelete: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences

    private enum Field: Hashable {
        case name, relationship, targetSys, targetDia
    }

    @State private var name: String = ""
    @State private var relationship: String = ""
    @State private var accentHex: String = ProfileAvatarColor.blue.hex
    @State private var targetSysText: String = "120"
    @State private var targetDiaText: String = "80"
    @State private var didPopulateInitialState = false
    @State private var showDeleteConfirm = false
    @FocusState private var focusedField: Field?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L10n.tr("Profile Name", locale: locale), text: $name)
                        .focused($focusedField, equals: .name)
                    TextField(L10n.tr("Relationship (Optional)", locale: locale), text: $relationship)
                        .focused($focusedField, equals: .relationship)
                }

                Section(L10n.tr("Target BP", locale: locale)) {
                    HStack {
                        Text(L10n.tr("Systolic", locale: locale))
                        Spacer()
                        TextField("120", text: $targetSysText)
                            .keyboardType(.numberPad)
                            .focused($focusedField, equals: .targetSys)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .frame(width: 80)
                    }
                    HStack {
                        Text(L10n.tr("Diastolic", locale: locale))
                        Spacer()
                        TextField("80", text: $targetDiaText)
                            .keyboardType(.numberPad)
                            .focused($focusedField, equals: .targetDia)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .frame(width: 80)
                    }
                }

                Section {
                    HStack(spacing: 12) {
                        ForEach(ProfileAvatarColor.allCases) { colorOption in
                            Button {
                                HapticEngine.selection()
                                accentHex = colorOption.hex
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: colorOption.hex))
                                        .frame(width: 34, height: 34)
                                    if accentHex == colorOption.hex {
                                        Image(systemName: "checkmark")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L10n.tr(colorOption.localizedTitleKey, locale: locale))
                            .accessibilityAddTraits(accentHex == colorOption.hex ? [.isSelected] : [])
                        }
                    }
                    .padding(.vertical, 4)
                }

                if let existing = existingProfile, !existing.isPrimary {
                    Section {
                        Button(role: .destructive) {
                            HapticEngine.warning()
                            showDeleteConfirm = true
                        } label: {
                            Label(L10n.tr("Delete Profile", locale: locale), systemImage: "trash")
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(
                existingProfile == nil
                    ? L10n.tr("Add Profile", locale: locale)
                    : L10n.tr("Edit Profile", locale: locale)
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) {
                        saveProfile()
                    }
                    .fontWeight(.semibold)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done", locale: locale)) {
                        focusedField = nil
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                guard !didPopulateInitialState else { return }
                didPopulateInitialState = true
                if let existing = existingProfile {
                    name = existing.name
                    relationship = existing.relationshipLabel
                    accentHex = existing.accentColorHex
                    targetSysText = "\(existing.targetSystolic)"
                    targetDiaText = "\(existing.targetDiastolic)"
                }
            }
            .confirmationDialog(
                L10n.tr("Delete Profile?", locale: locale),
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button(L10n.tr("Delete Profile", locale: locale), role: .destructive) {
                    deleteCurrentProfile()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This removes this profile and its readings from this device.", locale: locale))
            }
        }
    }

    private func deleteCurrentProfile() {
        guard let existing = existingProfile, !existing.isPrimary else { return }
        focusedField = nil
        let targetID = existing.id

        let descriptor = FetchDescriptor<BPReading>(
            predicate: #Predicate<BPReading> { $0.profileID == targetID }
        )
        let profileReadings = (try? modelContext.fetch(descriptor)) ?? []
        for reading in profileReadings {
            modelContext.delete(reading)
        }
        modelContext.delete(existing)
        try? modelContext.save()

        if preferences.selectedProfileID == targetID {
            let primary = DemoDataSeeder.ensurePrimaryProfile(in: modelContext, locale: locale)
            preferences.selectedProfileID = primary.id
        }

        HapticEngine.success()
        onDelete?()
        dismiss()
    }

    private func saveProfile() {
        focusedField = nil
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmedName.isEmpty ? L10n.tr("Me", locale: locale) : trimmedName
        let sys = min(160, max(90, BPFormatting.parseStrictPositiveInt(targetSysText) ?? 120))
        let rawDia = min(110, max(60, BPFormatting.parseStrictPositiveInt(targetDiaText) ?? 80))
        let dia = rawDia < sys ? rawDia : max(60, sys - 10)

        if let existing = existingProfile {
            existing.name = finalName
            existing.relationshipLabel = relationship.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.accentColorHex = accentHex
            existing.targetSystolic = sys
            existing.targetDiastolic = dia
            existing.updatedAt = Date()
            try? modelContext.save()
            HapticEngine.success()
            onSave(existing)
        } else {
            let profile = BPProfile(
                name: finalName,
                relationshipLabel: relationship,
                accentColorHex: accentHex,
                targetSystolic: sys,
                targetDiastolic: dia,
                isPrimary: false
            )
            modelContext.insert(profile)
            try? modelContext.save()
            HapticEngine.success()
            onSave(profile)
        }
        dismiss()
    }
}

// MARK: - Privacy Policy & Medical Disclaimer Sheet

struct PrivacyMedicalNoticeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Medical Disclaimer Card
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "stethoscope")
                                .font(.title3)
                                .foregroundStyle(ThemeColors.bpStage1)
                            Text(L10n.tr("Medical Disclaimer", locale: locale))
                                .font(.headline)
                                .foregroundStyle(ThemeColors.textPrimary)
                        }
                        Text(L10n.tr("PulseLog does NOT measure blood pressure through your phone's camera or finger. Use a validated upper-arm or wrist cuff monitor, then log manually or scan the monitor screen.", locale: locale))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(ThemeColors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(L10n.tr("PulseLog is a personal blood pressure logbook and informational companion—not a medical device. Readings are entered by the user from an external blood pressure cuff. Always consult a qualified healthcare professional before making medical or medication decisions.", locale: locale))
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pulseCard(
                        padding: 16,
                        cornerRadius: 16,
                        fill: ThemeColors.bpElevatedBg,
                        border: ThemeColors.bpElevated.opacity(0.32),
                        showsShadow: false
                    )

                    // Privacy Guarantee Hero
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "lock.shield.fill")
                                .font(.title3)
                                .foregroundStyle(ThemeColors.bpNormal)
                            Text(L10n.tr("Your Privacy Guarantee", locale: locale))
                                .font(.headline)
                                .foregroundStyle(ThemeColors.textPrimary)
                        }
                        Text(L10n.tr("Zero ads, zero cloud accounts, 100% stored privately on your iPhone.", locale: locale))
                            .font(.subheadline)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pulseCard(
                        padding: 16,
                        cornerRadius: 16,
                        fill: ThemeColors.bpNormalBg,
                        border: ThemeColors.bpNormal.opacity(0.28),
                        showsShadow: false
                    )

                    policyCard(
                        title: L10n.tr("100% Local-First Storage", locale: locale),
                        body: L10n.tr("All blood pressure readings, profiles, notes, and PDF reports are created and stored exclusively on your device. PulseLog has no user accounts, no ad networks, and no analytics trackers.", locale: locale)
                    )

                    policyCard(
                        title: L10n.tr("On-Device Camera OCR", locale: locale),
                        body: L10n.tr("When you scan your blood pressure monitor screen, image recognition runs completely offline via Apple Vision. Photos are never uploaded to any server.", locale: locale)
                    )

                    policyCard(
                        title: L10n.tr("Optional Apple Health", locale: locale),
                        body: L10n.tr("If you enable Apple Health sync, readings are shared solely between PulseLog and Apple Health on your device in accordance with Apple HealthKit privacy rules. Health data is never used for advertising, marketing, or data mining, and is never shared with third parties.", locale: locale)
                    )

                    policyCard(
                        title: L10n.tr("Purchases & Apple ID", locale: locale),
                        body: L10n.tr("Pro upgrades are processed exclusively by Apple StoreKit. PulseLog never sees your payment details.", locale: locale)
                    )
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle(L10n.tr("Privacy & Medical Notice", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Done", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }

    private func policyCard(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundStyle(ThemeColors.textPrimary)
            Text(body)
                .font(.subheadline)
                .foregroundStyle(ThemeColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pulseCard(padding: 15, cornerRadius: 15, showsShadow: false)
    }
}
