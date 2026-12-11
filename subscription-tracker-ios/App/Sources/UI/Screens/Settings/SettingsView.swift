import StoreKit
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Tab 4: Settings — Pro membership, App Language, Base Currency & Manual FX overrides,
/// Notification delivery schedule, PDF / Excel (.xlsx) / CSV Export (Free),
/// JSON Backup/Restore (Pro), Privacy Policy, Support, and Delete All Data.
struct SettingsView: View {
    private struct ShareableExportFile: Identifiable {
        let id = UUID()
        let url: URL
    }

    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(RevenueCatManager.self) private var revenueCat

    @Query(sort: \SubscriptionItem.nextRenewalDate) private var allItems: [SubscriptionItem]

    @State private var showCurrencySheet = false
    @State private var showFXOverridesSheet = false
    @State private var showPrivacySheet = false
    @State private var showManageSubscriptions = false
    @State private var activeSafariURL: URL? = nil
    @State private var showDeleteAllConfirm = false
    @State private var showJSONImporter = false
    @State private var exportedShareFile: ShareableExportFile? = nil
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showStatusAlert = false
    @State private var isRestoring = false

    private var activeCount: Int {
        allItems.filter { $0.status == .active || $0.status == .trial }.count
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
                preferences.reminderHour = comps.hour ?? 9
                preferences.reminderMinute = comps.minute ?? 0
                resyncAll()
            }
        )
    }

    private var appVersionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.bgPrimary.ignoresSafeArea()

                List {
                    // Pro Status Card
                    Section {
                        proStatusCard
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }

                    // Reports & Backup (prominently placed for quick PDF / Excel export)
                    Section {
                        Button {
                            exportPDF()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "doc.richtext.fill")
                                    .foregroundStyle(ThemeColors.brandPrimary)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Export PDF Report")
                                        .foregroundStyle(ThemeColors.textPrimary)
                                    Text("Formatted spending summary (.pdf)")
                                        .font(.caption)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }
                                Spacer()
                                Text("Free")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(ThemeColors.urgencySafe)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            exportXLSX()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "tablecells.fill")
                                    .foregroundStyle(ThemeColors.urgencySafe)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Export Excel (.xlsx)")
                                        .foregroundStyle(ThemeColors.textPrimary)
                                    Text("Spreadsheet with totals & formulas")
                                        .font(.caption)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }
                                Spacer()
                                Text("Free")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(ThemeColors.urgencySafe)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            exportCSV()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "doc.plaintext")
                                    .foregroundStyle(ThemeColors.textSecondary)
                                    .frame(width: 24)
                                Text("Export CSV")
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Spacer()
                                Text("Free")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(ThemeColors.urgencySafe)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            if revenueCat.isPro {
                                exportJSON()
                            } else {
                                router.showPaywall = true
                            }
                        } label: {
                            HStack {
                                Label("Export JSON Backup", systemImage: "arrow.up.doc")
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Spacer()
                                if !revenueCat.isPro {
                                    Text("Pro")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(ThemeColors.proGold)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(ThemeColors.proGoldBg))
                                }
                            }
                        }

                        Button {
                            if revenueCat.isPro {
                                showJSONImporter = true
                            } else {
                                router.showPaywall = true
                            }
                        } label: {
                            HStack {
                                Label("Restore JSON Backup", systemImage: "arrow.down.doc")
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Spacer()
                                if !revenueCat.isPro {
                                    Text("Pro")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(ThemeColors.proGold)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(ThemeColors.proGoldBg))
                                }
                            }
                        }

                    } header: {
                        Text("Reports & Backup")
                    } footer: {
                        Text("Export PDF, Excel, or CSV reports for free anytime. Pro includes local JSON backup & restore — no cloud account needed.")
                    }

                    // General
                    Section("General") {
                        NavigationLink {
                            LanguagePickerView()
                        } label: {
                            HStack(spacing: 10) {
                                Label("App Language", systemImage: "globe")
                                    .foregroundStyle(ThemeColors.textPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                Spacer(minLength: 8)
                                let currentLang = preferences.currentLanguageOption
                                Text(
                                    currentLang.isSystemDefault
                                        ? L10n.tr("System Default", locale: preferences.effectiveLocale)
                                        : currentLang.nativeName
                                )
                                .font(.subheadline)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .layoutPriority(1)
                            }
                        }
                    }

                    // Currency & FX
                    Section("Currency & Exchange Rates") {
                        Button {
                            HapticEngine.selection()
                            showCurrencySheet = true
                        } label: {
                            HStack {
                                Label("Base Currency", systemImage: "coloncurrencysign.circle.fill")
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Spacer()
                                Text("\(preferences.baseCurrencyCode) · \(CurrencyFormatting.symbol(for: preferences.baseCurrencyCode, locale: preferences.effectiveLocale))")
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                        }

                        Button {
                            HapticEngine.selection()
                            showFXOverridesSheet = true
                        } label: {
                            HStack {
                                Label("Manual FX Rate Overrides", systemImage: "slider.horizontal.3")
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Spacer()
                                let overrideCount = preferences.manualFXOverrides.count
                                Text(
                                    overrideCount > 0
                                        ? L10n.tr("%lld custom", Int64(overrideCount))
                                        : FXDateFormatting.formattedRatesAsOfDate(locale: preferences.effectiveLocale)
                                )
                                .font(.subheadline)
                                .foregroundStyle(ThemeColors.textSecondary)
                            }
                        }
                    }

                    // Notifications
                    Section {
                        DatePicker(
                            "Daily Reminder Time",
                            selection: reminderTimeBinding,
                            displayedComponents: [.hourAndMinute]
                        )
                    } header: {
                        Text("Reminders")
                    } footer: {
                        Text("SubWard automatically prioritizes your nearest 60 reminders on-device and warns you 24h early for App Store & other stores.")
                    }

                // Privacy & Support
                Section(L10n.tr("Privacy & Support", locale: locale)) {
                    Button {
                        showPrivacySheet = true
                    } label: {
                        Label(L10n.tr("Privacy Pledge & Policy", locale: locale), systemImage: "lock.shield.fill")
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
                        activeSafariURL = AppConstants.supportURL
                    } label: {
                        Label(L10n.tr("Help & Support", locale: locale), systemImage: "questionmark.circle")
                            .foregroundStyle(ThemeColors.textPrimary)
                    }

                    Button {
                        openURL(AppConstants.appleSubscriptionsManageURL)
                    } label: {
                        Label(L10n.tr("Manage Subscriptions", locale: locale), systemImage: "creditcard")
                            .foregroundStyle(ThemeColors.textPrimary)
                    }

                    Button {
                        Task { await restorePurchases() }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "arrow.clockwise")
                                .foregroundStyle(ThemeColors.brandPrimary)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.tr("Restore Purchases", locale: locale))
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text(L10n.tr("No login needed · Linked to Apple ID", locale: locale))
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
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
                        Label("Delete All Data", systemImage: "trash")
                    }
                } footer: {
                    Text("All subscriptions live locally on your device. Deleting removes every item and cancels pending reminders.")
                }
                }
                .scrollContentBackground(.hidden)
                .adaptiveReadableWidth()
            }
            .manageSubscriptionsSheet(isPresented: $showManageSubscriptions)
            .navigationTitle("Settings")
            .sheet(isPresented: $showCurrencySheet) {
                SettingsCurrencySheet(selectedCode: Bindable(preferences).baseCurrencyCode) {
                    resyncAll()
                }
                .environment(\.locale, preferences.effectiveLocale)
            }
            .sheet(isPresented: $showFXOverridesSheet) {
                FXOverridesSheet {
                    resyncAll()
                }
                .environment(\.locale, preferences.effectiveLocale)
            }
            .sheet(isPresented: $showPrivacySheet) {
                PrivacyPolicySheetView()
                    .environment(\.locale, preferences.effectiveLocale)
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
            .confirmationDialog("Delete All Data?", isPresented: $showDeleteAllConfirm, titleVisibility: .visible) {
                Button("Delete Everything", role: .destructive) {
                    deleteAllData()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes all \(allItems.count) subscriptions and cancels all reminders on this device.")
            }
            .alert(alertTitle, isPresented: $showStatusAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
    }

    // MARK: - Pro Status Card

    private var proStatusCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if revenueCat.isPro {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(ThemeColors.urgencySafe.opacity(0.16))
                            .frame(width: 44, height: 44)
                        Image(systemName: "crown.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.urgencySafe)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("SubWard Pro Active")
                                .font(.headline)
                                .foregroundStyle(ThemeColors.textPrimary)
                            if let planType = revenueCat.activePlanType {
                                Text(planType)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(ThemeColors.urgencySafe)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(ThemeColors.urgencySafeBg))
                                    .lineLimit(1)
                            }
                        }
                        Text("Thank you for supporting independent, privacy-first software.")
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                }

                Button {
                    HapticEngine.selection()
                    showManageSubscriptions = true
                } label: {
                    Label(L10n.tr("Manage Subscription", locale: locale), systemImage: "creditcard")
                }
                .buttonStyle(SubWardSecondaryButtonStyle())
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
                        Text("Free Plan · \(activeCount)/\(AppConstants.freeActiveLimit) slots used")
                            .font(.headline)
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textPrimary)
                        Text("Unlock unlimited plans, Smart Scan, Widgets & Insights—pay once.")
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                }

                Button {
                    HapticEngine.impact(.light)
                    router.showPaywall = true
                } label: {
                    Text("Upgrade to Lifetime Pro")
                }
                .buttonStyle(SubWardPrimaryButtonStyle())
            }

            HStack(spacing: 6) {
                Image(systemName: "person.crop.circle.badge.checkmark")
                    .font(.caption)
                    .foregroundStyle(ThemeColors.urgencySafe)
                Text("No login needed · Linked to Apple ID")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ThemeColors.textSecondary)
            }
            .padding(.top, 2)
        }
        .subWardCard(padding: 16, cornerRadius: 18)
    }

    // MARK: - Actions

    private func exportPDF() {
        do {
            let url = try ExportService.writePDFFile(
                items: allItems,
                baseCurrency: preferences.baseCurrencyCode,
                overrides: preferences.manualFXOverrides,
                locale: preferences.effectiveLocale
            )
            presentShareSheet(for: url)
        } catch {
            presentAlert(title: L10n.tr("Export Failed"), message: error.localizedDescription)
        }
    }

    private func exportXLSX() {
        do {
            let url = try ExportService.writeXLSXFile(
                items: allItems,
                baseCurrency: preferences.baseCurrencyCode,
                overrides: preferences.manualFXOverrides,
                locale: preferences.effectiveLocale
            )
            presentShareSheet(for: url)
        } catch {
            presentAlert(title: L10n.tr("Export Failed"), message: error.localizedDescription)
        }
    }

    private func exportCSV() {
        do {
            let url = try ExportService.writeCSVFile(
                items: allItems,
                baseCurrency: preferences.baseCurrencyCode,
                overrides: preferences.manualFXOverrides
            )
            presentShareSheet(for: url)
        } catch {
            presentAlert(title: L10n.tr("Export Failed"), message: error.localizedDescription)
        }
    }

    private func exportJSON() {
        do {
            let url = try ExportService.writeJSONFile(
                items: allItems,
                baseCurrency: preferences.baseCurrencyCode
            )
            presentShareSheet(for: url)
        } catch {
            presentAlert(title: L10n.tr("Backup Failed"), message: error.localizedDescription)
        }
    }

    private func presentShareSheet(for url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            presentAlert(title: L10n.tr("Export Failed"), message: L10n.tr("Could not prepare export file."))
            return
        }
        HapticEngine.success()
        exportedShareFile = ShareableExportFile(url: url)
    }

    private func contactSupport() {
        if let url = URL(string: "mailto:\(AppConstants.supportEmail)?subject=SubWard%20Support") {
            openURL(url) { accepted in
                if !accepted {
                    UIPasteboard.general.string = AppConstants.supportEmail
                    presentAlert(
                        title: L10n.tr("Mail App Unavailable"),
                        message: L10n.tr("Support email (%@) has been copied to your clipboard.", AppConstants.supportEmail)
                    )
                }
            }
        } else {
            UIPasteboard.general.string = AppConstants.supportEmail
            presentAlert(
                title: L10n.tr("Mail App Unavailable"),
                message: L10n.tr("Support email (%@) has been copied to your clipboard.", AppConstants.supportEmail)
            )
        }
    }

    private func handleJSONImport(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            presentAlert(title: L10n.tr("Import Failed"), message: error.localizedDescription)
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let dtos = try ExportService.decodeJSONBackup(data)
                var importedCount = 0
                var seenIDs = Set(allItems.map(\.id))

                for dto in dtos {
                    let cleanName = dto.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !cleanName.isEmpty, !seenIDs.contains(dto.id) else { continue }
                    seenIDs.insert(dto.id)
                    modelContext.insert(dto.toSubscriptionItem())
                    importedCount += 1
                }
                try? modelContext.save()
                resyncAll()
                HapticEngine.success()
                if importedCount == 0 && !dtos.isEmpty {
                    presentAlert(
                        title: L10n.tr("Backup Up to Date"),
                        message: L10n.tr("All subscriptions in this backup are already on this device.")
                    )
                } else {
                    presentAlert(
                        title: L10n.tr("Backup Restored"),
                        message: L10n.tr("Imported %lld subscriptions from backup.", Int64(importedCount))
                    )
                }
            } catch {
                presentAlert(
                    title: L10n.tr("Invalid Backup File"),
                    message: L10n.tr("Please choose a JSON backup file exported by SubWard.")
                )
            }
        }
    }

    private func restorePurchases() async {
        isRestoring = true
        defer { isRestoring = false }
        let restored = await revenueCat.restorePurchases()
        if restored {
            HapticEngine.success()
            presentAlert(
                title: L10n.tr("Purchases Restored"),
                message: L10n.tr("SubWard Pro is now active on this device.")
            )
        } else {
            presentAlert(
                title: L10n.tr("Nothing to Restore"),
                message: revenueCat.errorMessage ?? L10n.tr("No previous Pro purchases were found for this Apple Account.")
            )
        }
    }

    private func deleteAllData() {
        for item in allItems {
            modelContext.delete(item)
        }
        try? modelContext.save()
        resyncAll()
        HapticEngine.success()
        presentAlert(
            title: L10n.tr("All Data Deleted"),
            message: L10n.tr("Your local subscriptions and scheduled alerts have been cleared.")
        )
    }

    private func resyncAll() {
        SubWardSyncService.syncAll(
            items: allItems,
            preferences: preferences,
            isPro: revenueCat.isPro,
            modelContext: modelContext
        )
    }

    private func presentAlert(title: String, message: String) {
        alertTitle = title
        alertMessage = message
        showStatusAlert = true
    }
}

// MARK: - Supporting Settings Sheets

private struct SettingsCurrencySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedCode: String
    let onChange: () -> Void
    @State private var searchText = ""

    private var filtered: [CurrencyInfo] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return CurrencyConverter.supportedCurrencies }
        return CurrencyConverter.supportedCurrencies.filter {
            $0.code.lowercased().contains(query) ||
            $0.name.lowercased().contains(query) ||
            $0.symbol.lowercased().contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { currency in
                Button {
                    HapticEngine.selection()
                    selectedCode = currency.code
                    onChange()
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(currency.code) · \(currency.symbol)")
                                .font(.headline)
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text(currency.name)
                                .font(.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Spacer()
                        if currency.code == selectedCode {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: Text("Search currency"))
            .navigationTitle("Base Currency")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct FXOverridesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppPreferences.self) private var preferences

    let onChange: () -> Void

    @State private var draftRates: [String: String] = [:]
    @FocusState private var focusedCurrencyCode: String?

    private var currencies: [CurrencyInfo] {
        CurrencyConverter.supportedCurrencies.filter { $0.code != "USD" }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(
                        L10n.tr(
                            "SubWard includes offline rates for 32 currencies (as of %@). Enter a custom rate per 1 USD below if you prefer your own conversion rate.",
                            locale: preferences.effectiveLocale,
                            arguments: [FXDateFormatting.formattedRatesAsOfDate(locale: preferences.effectiveLocale)]
                        )
                    )
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }

                Section("Rates per 1 USD") {
                    ForEach(currencies) { currency in
                        let currentRate = CurrencyConverter.shared.rate(
                            from: "USD",
                            to: currency.code,
                            overrides: preferences.manualFXOverrides
                        )
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(currency.code)
                                    .font(.headline)
                                Text(currency.name)
                                    .font(.caption2)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                            Spacer()
                            TextField(
                                NSDecimalNumber(decimal: currentRate).stringValue,
                                text: Binding(
                                    get: {
                                        if let draft = draftRates[currency.code] {
                                            return draft
                                        }
                                        if let overrideVal = preferences.manualFXOverrides[currency.code] {
                                            return NSDecimalNumber(decimal: overrideVal).stringValue
                                        }
                                        return ""
                                    },
                                    set: { newValue in
                                        draftRates[currency.code] = newValue
                                        let cleaned = newValue.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
                                        if cleaned.isEmpty {
                                            preferences.setManualFXOverride(currencyCode: currency.code, ratePerUSD: nil)
                                            onChange()
                                        } else if let dec = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")), dec > 0 {
                                            preferences.setManualFXOverride(currencyCode: currency.code, ratePerUSD: dec)
                                            onChange()
                                        }
                                    }
                                )
                            )
                            .keyboardType(.decimalPad)
                            .focused($focusedCurrencyCode, equals: currency.code)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .frame(width: 110)
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("FX Rate Overrides")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focusedCurrencyCode = nil }
                        .fontWeight(.semibold)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        focusedCurrencyCode = nil
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = controller.popoverPresentationController {
            popover.permittedArrowDirections = []
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
