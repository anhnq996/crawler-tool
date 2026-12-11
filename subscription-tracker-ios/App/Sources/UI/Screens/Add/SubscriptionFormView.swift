import SwiftData
import SwiftUI

/// Add & Edit form with smart 32-currency picker, zero-decimal handling,
/// billing platform selector with inline 24h early-cancel explanation for App Store / Google Play,
/// trial toggle, custom reminders, and cancel URL.
struct SubscriptionFormView: View {
    enum Mode {
        case custom
        case template(ServiceTemplate)
        case parsed(ParsedSubscriptionCandidate)
        case edit(SubscriptionItem)
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(RevenueCatManager.self) private var revenueCat

    @Query(sort: \SubscriptionItem.nextRenewalDate) private var allItems: [SubscriptionItem]

    let mode: Mode
    var embedded: Bool = false
    let onSaved: () -> Void

    @State private var name: String = ""
    @State private var amountText: String = ""
    @State private var currencyCode: String = "USD"
    @State private var billingCycle: BillingCycle = .monthly
    @State private var category: ServiceCategory = .other
    @State private var billingPlatform: BillingPlatform = .appleAppStore
    @State private var isTrial: Bool = false
    @State private var nextRenewalDate: Date = Calendar.current.date(byAdding: .month, value: 1, to: Date()) ?? Date()
    @State private var trialEndDate: Date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var selectedReminderOffsets: Set<Int> = [4320, 1440, 120]
    @State private var cancelURLString: String = ""
    @State private var paymentMethodLabel: String = ""
    @State private var notes: String = ""
    @State private var iconSymbol: String = "creditcard.fill"
    @State private var brandColorHex: String = "#1D4ED8"
    @State private var templateID: String? = nil

    private enum Field: Hashable {
        case name
        case amount
        case cancelURL
        case paymentMethod
        case notes
    }

    @FocusState private var focusedField: Field?
    @State private var didInitialize = false
    @State private var showCurrencySheet = false
    @State private var showPaywall = false
    @State private var validationMessage: String? = nil

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    private var isZeroDecimalInput: Bool {
        CurrencyFormatting.isZeroDecimalInput(currencyCode)
    }

    private var parsedDecimalAmount: Decimal? {
        let stripped = amountText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .filter { $0.isNumber || $0 == "." || $0 == "," || $0 == "-" }
        guard !stripped.isEmpty else { return nil }
        if stripped.hasPrefix("-") {
            return Decimal(string: stripped.replacingOccurrences(of: ",", with: "."), locale: Locale(identifier: "en_US_POSIX"))
        }
        return ReceiptParser.parseLocalizedNumber(stripped, currencyCode: currencyCode)
    }

    private var activeSlotCount: Int {
        allItems.filter { $0.status == .active || $0.status == .trial }.count
    }

    var body: some View {
        Form {
            // Identity Preview & Name
            Section {
                HStack(spacing: 14) {
                    ServiceBrandAvatar(
                        brandColorHex: brandColorHex,
                        iconSymbol: iconSymbol,
                        monogram: String(name.isEmpty ? "KS" : name.prefix(2)),
                        size: 50
                    )

                    VStack(alignment: .leading, spacing: 4) {
                        TextField("Service name (e.g. Netflix, ChatGPT)", text: $name)
                            .font(.headline)
                            .focused($focusedField, equals: .name)
                            .submitLabel(.next)
                            .onSubmit { focusedField = .amount }
                        Text(category.localizedDisplayName)
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
                .padding(.vertical, 4)

                Picker("Category", selection: $category) {
                    ForEach(ServiceCategory.allCases) { cat in
                        Label(cat.localizedDisplayName, systemImage: cat.sfSymbol)
                            .tag(cat)
                    }
                }
                .onChange(of: category) { _, newCat in
                    if templateID == nil && !isEditing {
                        iconSymbol = newCat.sfSymbol
                        brandColorHex = newCat.accentHex
                    }
                }
            } header: {
                Text("Service")
            }

            // Pricing & Currency
            Section {
                HStack {
                    Button {
                        HapticEngine.selection()
                        showCurrencySheet = true
                    } label: {
                        HStack(spacing: 5) {
                            Text(currencyCode)
                                .font(.headline)
                            Text(CurrencyFormatting.symbol(for: currencyCode, locale: locale))
                                .font(.subheadline)
                                .foregroundStyle(ThemeColors.textSecondary)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                                .foregroundStyle(ThemeColors.textTertiary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(ThemeColors.bgSubtle)
                        )
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 12)

                    TextField(isZeroDecimalInput ? "0" : "9.99", text: $amountText)
                        .keyboardType(isZeroDecimalInput ? .numberPad : .decimalPad)
                        .focused($focusedField, equals: .amount)
                        .multilineTextAlignment(.trailing)
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .monospacedDigit()
                }

                if isZeroDecimalInput {
                    Text("\(currencyCode) uses whole numbers without decimals.")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textTertiary)
                }

                Picker("Billing Cycle", selection: $billingCycle) {
                    ForEach(BillingCycle.allCases) { cycle in
                        Text(cycle.localizedDisplayName).tag(cycle)
                    }
                }
            } header: {
                Text("Price & Cycle")
            }

            // Free Trial & Dates
            Section {
                Toggle(isOn: $isTrial) {
                    Label("Free Trial", systemImage: "clock.badge.exclamationmark")
                }
                .tint(ThemeColors.urgencyWarning)
                .onChange(of: isTrial) { _, newValue in
                    HapticEngine.impact(.light)
                    if newValue {
                        selectedReminderOffsets = Set(preferences.defaultTrialReminderMinutes)
                    } else if !isEditing {
                        selectedReminderOffsets = Set(preferences.defaultSubReminderMinutes)
                    }
                }

                if isTrial {
                    DatePicker(
                        "Trial Ends",
                        selection: $trialEndDate,
                        displayedComponents: [.date, .hourAndMinute]
                    )

                    if billingPlatform.requires24HourEarlyCancel {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "info.circle.fill")
                                .foregroundStyle(ThemeColors.urgencyWarning)
                                .padding(.top, 2)
                            Text("Because \(billingPlatform.displayName) can charge up to 24 hours early, SubWard sets your safe cancel deadline 24 hours before trial end.")
                                .font(.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                } else {
                    DatePicker(
                        "Next Renewal",
                        selection: $nextRenewalDate,
                        displayedComponents: [.date]
                    )
                }
            } header: {
                Text("Schedule")
            }

            // Billing Platform & Cancel URL
            Section {
                Picker("Billed Via", selection: $billingPlatform) {
                    ForEach(BillingPlatform.allCases) { platform in
                        Label(platform.displayName, systemImage: platform.sfSymbol)
                            .tag(platform)
                    }
                }

                TextField("Official cancel URL (optional)", text: $cancelURLString)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .cancelURL)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .paymentMethod }

                TextField("Payment card / label (optional)", text: $paymentMethodLabel)
                    .focused($focusedField, equals: .paymentMethod)
                    .submitLabel(.done)
                    .onSubmit { focusedField = nil }
            } header: {
                Text("Billing Channel")
            } footer: {
                Text("Used by Cancel Guide to take you directly to Apple Subscriptions, Google Play, or the merchant's cancellation page.")
            }

            // Reminders
            Section {
                ForEach(ReminderOffsetOption.allCases) { option in
                    let isSelected = selectedReminderOffsets.contains(option.rawValue)
                    Button {
                        HapticEngine.selection()
                        if isSelected {
                            selectedReminderOffsets.remove(option.rawValue)
                        } else {
                            if !revenueCat.isPro && !isTrial && selectedReminderOffsets.count >= 1 {
                                selectedReminderOffsets = [option.rawValue]
                            } else {
                                selectedReminderOffsets.insert(option.rawValue)
                            }
                        }
                    } label: {
                        HStack {
                            Text(option.label)
                                .foregroundStyle(ThemeColors.textPrimary)
                            Spacer()
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isSelected ? ThemeColors.brandPrimary : ThemeColors.textTertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("Reminders")
            } footer: {
                if !revenueCat.isPro && !isTrial {
                    Text("Free plan includes 1 reminder per paid subscription and full 3-stage alerts for free trials. Upgrade to Pro for up to 5 custom stages.")
                } else {
                    Text("Local alerts fire privately on your device—no cloud servers.")
                }
            }

            // Notes
            Section("Notes") {
                TextField("Plan tier, shared members, or cancellation notes...", text: $notes, axis: .vertical)
                    .lineLimit(2...5)
                    .focused($focusedField, equals: .notes)
            }

            if let validationMessage {
                Section {
                    Text(validationMessage)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(ThemeColors.urgencyCritical)
                }
            }

            if embedded {
                Section {
                    Button {
                        saveItem()
                    } label: {
                        Text(isEditing ? "Save Changes" : "Save Subscription")
                    }
                    .buttonStyle(SubWardPrimaryButtonStyle())
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(ThemeColors.bgPrimary)
        .navigationTitle(isEditing ? "Edit Subscription" : "Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    focusedField = nil
                }
                .fontWeight(.semibold)
            }
            if !embedded {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveItem()
                    }
                    .fontWeight(.semibold)
                }
                if isEditing {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
        }
        .onAppear {
            initializeFieldsIfNeeded()
        }
        .sheet(isPresented: $showCurrencySheet) {
            FormCurrencyPickerSheet(selectedCode: $currencyCode)
                .environment(\.locale, locale)
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
                .environment(\.locale, locale)
        }
    }

    private func initializeFieldsIfNeeded() {
        guard !didInitialize else { return }
        didInitialize = true

        currencyCode = preferences.baseCurrencyCode
        selectedReminderOffsets = Set(preferences.defaultSubReminderMinutes)

        switch mode {
        case .custom:
            break
        case .template(let template):
            name = template.name
            templateID = template.id
            category = template.category
            billingCycle = template.defaultCycle
            billingPlatform = template.defaultPlatform
            currencyCode = template.defaultCurrency ?? preferences.baseCurrencyCode
            iconSymbol = template.iconSymbol
            brandColorHex = template.brandColorHex
            cancelURLString = template.manageURLString ?? ""
            nextRenewalDate = template.defaultCycle.nextDate(from: Date(), calendar: .current)
        case .parsed(let candidate):
            let template = ServiceCatalog.template(byID: candidate.matchedTemplateID)
            name = candidate.merchantName
            templateID = candidate.matchedTemplateID
            category = template?.category ?? .other
            if let amt = candidate.amount {
                amountText = NSDecimalNumber(decimal: amt).stringValue
            }
            currencyCode = candidate.currencyCode
            billingCycle = candidate.billingCycle
            billingPlatform = candidate.billingPlatform
            isTrial = candidate.isTrial
            let targetDate = candidate.detectedDate ?? candidate.billingCycle.nextDate(from: Date(), calendar: .current)
            if candidate.isTrial {
                trialEndDate = targetDate
                selectedReminderOffsets = Set(preferences.defaultTrialReminderMinutes)
            } else {
                nextRenewalDate = targetDate
            }
            iconSymbol = template?.iconSymbol ?? category.sfSymbol
            brandColorHex = template?.brandColorHex ?? category.accentHex
            cancelURLString = template?.manageURLString ?? ""
            if let paymentHint = candidate.paymentMethodHint, !paymentHint.isEmpty {
                paymentMethodLabel = paymentHint
            }
            if let notesHint = candidate.notesHint, !notesHint.isEmpty {
                notes = notesHint
            }
        case .edit(let item):
            name = item.name
            templateID = item.templateID
            category = item.category
            amountText = NSDecimalNumber(decimal: item.amount).stringValue
            currencyCode = item.currencyCode
            billingCycle = item.billingCycle
            billingPlatform = item.billingPlatform
            isTrial = item.status == .trial
            nextRenewalDate = item.nextRenewalDate
            trialEndDate = item.trialEndDate ?? item.nextRenewalDate
            selectedReminderOffsets = Set(item.reminderOffsetsMinutes)
            cancelURLString = item.cancelURLString ?? ""
            paymentMethodLabel = item.paymentMethodLabel
            notes = item.notes
            iconSymbol = item.iconSymbol
            brandColorHex = item.brandColorHex
        }
    }

    private func saveItem() {
        focusedField = nil
        validationMessage = nil
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            HapticEngine.error()
            validationMessage = L10n.tr("Please enter a subscription name.", locale: locale)
            return
        }

        let trimmedAmount = amountText.trimmingCharacters(in: .whitespacesAndNewlines)
        let amountValue: Decimal
        if trimmedAmount.isEmpty {
            amountValue = Decimal(0)
        } else if let parsed = parsedDecimalAmount, parsed >= 0 {
            amountValue = parsed
        } else {
            HapticEngine.error()
            validationMessage = L10n.tr("Please enter a valid price.", locale: locale)
            return
        }

        // Enforce Free active slot cap on new additions
        if !isEditing && !revenueCat.canAddActiveSubscription(currentActiveCount: activeSlotCount) {
            HapticEngine.warning()
            showPaywall = true
            return
        }

        let now = Date()
        let offsets = Array(selectedReminderOffsets).sorted(by: >)
        let trimmedURL = cancelURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedURLString: String?
        if trimmedURL.isEmpty {
            normalizedURLString = nil
        } else {
            normalizedURLString = SafariView.sanitizedWebURL(from: trimmedURL)?.absoluteString ?? trimmedURL
        }

        switch mode {
        case .edit(let existing):
            existing.name = trimmedName
            existing.category = category
            existing.amount = amountValue
            existing.currencyCode = currencyCode
            existing.billingCycle = billingCycle
            existing.billingPlatform = billingPlatform
            if isTrial {
                existing.status = .trial
                existing.canceledAt = nil
                existing.savedAnnualAmountDecimalString = nil
                existing.trialEndDate = trialEndDate
                existing.nextRenewalDate = trialEndDate
            } else {
                if existing.status == .trial {
                    existing.status = .active
                }
                existing.trialEndDate = nil
                existing.nextRenewalDate = nextRenewalDate
            }
            existing.reminderOffsetsMinutes = offsets
            existing.cancelURLString = normalizedURLString
            existing.paymentMethodLabel = paymentMethodLabel.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.iconSymbol = iconSymbol
            existing.brandColorHex = brandColorHex
            existing.updatedAt = now
        case .custom, .template, .parsed:
            let item = SubscriptionItem()
            item.name = trimmedName
            item.templateID = templateID
            item.category = category
            item.amount = amountValue
            item.currencyCode = currencyCode
            item.billingCycle = billingCycle
            item.billingPlatform = billingPlatform
            item.status = isTrial ? .trial : .active
            item.startDate = now
            item.nextRenewalDate = isTrial ? trialEndDate : nextRenewalDate
            item.trialEndDate = isTrial ? trialEndDate : nil
            item.reminderOffsetsMinutes = offsets
            item.cancelURLString = normalizedURLString
            item.paymentMethodLabel = paymentMethodLabel.trimmingCharacters(in: .whitespacesAndNewlines)
            item.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            item.iconSymbol = iconSymbol
            item.brandColorHex = brandColorHex
            item.createdAt = now
            item.updatedAt = now
            modelContext.insert(item)
        }

        try? modelContext.save()
        HapticEngine.success()
        onSaved()
        if !embedded {
            dismiss()
        }
    }
}

private struct FormCurrencyPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedCode: String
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
            .searchable(text: $searchText, prompt: Text("Search 32 currencies"))
            .navigationTitle("Currency")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
