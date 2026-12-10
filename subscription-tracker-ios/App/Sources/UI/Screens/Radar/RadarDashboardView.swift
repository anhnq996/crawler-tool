import SwiftData
import SwiftUI

/// Tab 1: Radar — Calm overview of recurring spend, urgent trial alerts, upcoming renewals,
/// searchable/filterable active list, and canceled savings archive.
struct RadarDashboardView: View {
    enum FilterOption: Hashable, Identifiable {
        case all
        case trials
        case category(ServiceCategory)

        var id: String {
            switch self {
            case .all: return "all"
            case .trials: return "trials"
            case .category(let cat): return "cat_\(cat.rawValue)"
            }
        }
    }

    enum SortOption: String, CaseIterable, Identifiable {
        case nextDeadline
        case highestCost
        case name

        var id: String { rawValue }

        var title: String {
            switch self {
            case .nextDeadline: return L10n.tr("Next deadline")
            case .highestCost: return L10n.tr("Highest cost")
            case .name: return L10n.tr("Name (A–Z)")
            }
        }
    }

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(RevenueCatManager.self) private var revenueCat

    @Query(sort: \SubscriptionItem.nextRenewalDate) private var allItems: [SubscriptionItem]

    @State private var spendPeriod: HeroSpendCard.SpendPeriod = .monthly
    @State private var selectedFilter: FilterOption = .all
    @State private var sortOption: SortOption = .nextDeadline
    @State private var searchText = ""
    @State private var showCanceledSection = false
    @State private var cancelGuideItem: SubscriptionItem?
    @State private var itemToDelete: SubscriptionItem?
    @Namespace private var filterNamespace

    private var activeAndTrialItems: [SubscriptionItem] {
        allItems.filter { $0.status == .active || $0.status == .trial }
    }

    private var activeOnlyItems: [SubscriptionItem] {
        allItems.filter { $0.status == .active }
    }

    private var trialItems: [SubscriptionItem] {
        allItems
            .filter { $0.status == .trial }
            .sorted { $0.cancelDeadlineDate < $1.cancelDeadlineDate }
    }

    private var urgentTrials: [SubscriptionItem] {
        let now = Date()
        return trialItems.filter { item in
            let level = item.urgencyLevel(relativeTo: now)
            return level == .critical || level == .warning
        }
    }

    private var upcomingSoonItems: [SubscriptionItem] {
        let now = Date()
        let cutoff = Calendar.current.date(byAdding: .day, value: 14, to: now) ?? now
        return activeAndTrialItems
            .filter { $0.cancelDeadlineDate <= cutoff }
            .sorted { $0.cancelDeadlineDate < $1.cancelDeadlineDate }
    }

    private var canceledItems: [SubscriptionItem] {
        allItems
            .filter { $0.status == .canceled || $0.status == .paused }
            .sorted { ($0.canceledAt ?? $0.updatedAt) > ($1.canceledAt ?? $1.updatedAt) }
    }

    private var converter: CurrencyConverter { CurrencyConverter.shared }

    private var monthlyTotal: Decimal {
        activeOnlyItems.reduce(Decimal(0)) { partial, item in
            partial + converter.convert(
                item.monthlyNormalizedAmount,
                from: item.currencyCode,
                to: preferences.baseCurrencyCode,
                overrides: preferences.manualFXOverrides
            )
        }
    }

    private var yearlyTotal: Decimal {
        activeOnlyItems.reduce(Decimal(0)) { partial, item in
            partial + converter.convert(
                item.yearlyNormalizedAmount,
                from: item.currencyCode,
                to: preferences.baseCurrencyCode,
                overrides: preferences.manualFXOverrides
            )
        }
    }

    private var totalSavedAnnual: Decimal {
        allItems
            .filter { $0.status == .canceled }
            .reduce(Decimal(0)) { partial, item in
                partial + converter.convert(
                    item.savedAnnualAmount,
                    from: item.currencyCode,
                    to: preferences.baseCurrencyCode,
                    overrides: preferences.manualFXOverrides
                )
            }
    }

    private var hasCurrencyConversion: Bool {
        converter.hasConversion(items: activeOnlyItems, baseCurrency: preferences.baseCurrencyCode)
    }

    private var usedCategories: [ServiceCategory] {
        let present = Set(activeAndTrialItems.map(\.category))
        return ServiceCategory.allCases.filter { present.contains($0) }
    }

    private var filteredItems: [SubscriptionItem] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let base = activeAndTrialItems.filter { item in
            let matchesFilter: Bool
            switch selectedFilter {
            case .all:
                matchesFilter = true
            case .trials:
                matchesFilter = item.status == .trial
            case .category(let cat):
                matchesFilter = item.category == cat
            }

            guard matchesFilter else { return false }
            guard !trimmed.isEmpty else { return true }

            return item.name.lowercased().contains(trimmed) ||
                item.category.localizedDisplayName.lowercased().contains(trimmed) ||
                item.notes.lowercased().contains(trimmed)
        }

        switch sortOption {
        case .nextDeadline:
            return base.sorted { $0.cancelDeadlineDate < $1.cancelDeadlineDate }
        case .highestCost:
            return base.sorted { lhs, rhs in
                let lhsVal = converter.convert(
                    lhs.monthlyNormalizedAmount,
                    from: lhs.currencyCode,
                    to: preferences.baseCurrencyCode,
                    overrides: preferences.manualFXOverrides
                )
                let rhsVal = converter.convert(
                    rhs.monthlyNormalizedAmount,
                    from: rhs.currencyCode,
                    to: preferences.baseCurrencyCode,
                    overrides: preferences.manualFXOverrides
                )
                return lhsVal > rhsVal
            }
        case .name:
            return base.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.bgPrimary.ignoresSafeArea()

                if allItems.isEmpty {
                    emptyStateView
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 18) {
                            // 1. Hero Spend Card
                            HeroSpendCard(
                                monthlyTotal: monthlyTotal,
                                yearlyTotal: yearlyTotal,
                                baseCurrencyCode: preferences.baseCurrencyCode,
                                activeCount: activeOnlyItems.count,
                                trialCount: trialItems.count,
                                totalSavedAnnual: totalSavedAnnual,
                                hasCurrencyConversion: hasCurrencyConversion,
                                selectedPeriod: $spendPeriod
                            )

                            // 2. Urgent Free-Trial Radar Banner
                            if !urgentTrials.isEmpty {
                                urgentTrialsSection
                            }

                            // 3. Upcoming Renewals Carousel (Next 14 Days)
                            if !upcomingSoonItems.isEmpty {
                                upcomingStripSection
                            }

                            // 4. Filter Chips + Active Subscriptions List
                            activeListSection

                            // 5. Canceled / Saved Archive
                            if !canceledItems.isEmpty {
                                canceledArchiveSection
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 32)
                    }
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            .navigationTitle("Radar")
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .automatic), prompt: Text("Search subscriptions"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !revenueCat.isPro {
                        Button {
                            HapticEngine.selection()
                            router.showPaywall = true
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "sparkles")
                                    .font(.caption2.weight(.bold))
                                Text("\(activeAndTrialItems.count)/\(AppConstants.freeActiveLimit) Free")
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                            }
                            .foregroundStyle(
                                activeAndTrialItems.count >= AppConstants.freeActiveLimit
                                    ? ThemeColors.urgencyWarning
                                    : ThemeColors.brandPrimary
                            )
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(
                                        activeAndTrialItems.count >= AppConstants.freeActiveLimit
                                            ? ThemeColors.urgencyWarningBg
                                            : ThemeColors.brandTint
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 10) {
                        Button {
                            HapticEngine.impact(.light)
                            router.quickAddInitialMode = .scanner
                            router.showQuickAdd = true
                        } label: {
                            Image(systemName: "doc.viewfinder")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                        .accessibilityLabel("Smart Scan Receipt")

                        Button {
                            HapticEngine.impact(.light)
                            router.quickAddInitialMode = .catalog
                            router.showQuickAdd = true
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                        .accessibilityLabel("Add Subscription")
                    }
                }
            }
            .sheet(item: $cancelGuideItem) { item in
                CancelGuideSheetView(item: item)
                    .environment(\.locale, locale)
            }
            .confirmationDialog(
                "Delete Subscription?",
                isPresented: Binding(
                    get: { itemToDelete != nil },
                    set: { if !$0 { itemToDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    if let target = itemToDelete {
                        deleteItem(target)
                    }
                    itemToDelete = nil
                }
                Button("Cancel", role: .cancel) {
                    itemToDelete = nil
                }
            } message: {
                Text("This removes the item and its scheduled reminders from this device.")
            }
        }
    }

    // MARK: - Urgent Free-Trial Banner

    private var urgentTrialsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.urgencyCritical)
                Text("Trial Radar")
                    .font(KansoTypography.sectionTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Text("\(urgentTrials.count)")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(ThemeColors.urgencyCritical)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(ThemeColors.urgencyCriticalBg))
            }

            VStack(spacing: 10) {
                ForEach(urgentTrials) { trial in
                    UrgentTrialBannerCard(item: trial) {
                        HapticEngine.impact(.medium)
                        cancelGuideItem = trial
                    }
                }
            }
        }
    }

    // MARK: - Upcoming Strip

    private var upcomingStripSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Coming up next")
                    .font(KansoTypography.sectionTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Button {
                    HapticEngine.selection()
                    router.selectedTab = .calendar
                } label: {
                    HStack(spacing: 3) {
                        Text("Calendar")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.brandPrimary)
                }
                .buttonStyle(.plain)
            }

            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(upcomingSoonItems.prefix(8)) { item in
                        NavigationLink {
                            SubscriptionDetailView(item: item)
                        } label: {
                            UpcomingMiniCard(item: item)
                        }
                        .buttonStyle(KansoCardPressStyle())
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - Active Subscriptions + Filter Chips

    private var activeListSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Active & Trials")
                    .font(KansoTypography.sectionTitle)
                    .foregroundStyle(ThemeColors.textPrimary)

                Spacer()

                Menu {
                    Picker("Sort by", selection: $sortOption) {
                        ForEach(SortOption.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.caption.weight(.semibold))
                        Text(sortOption.title)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(ThemeColors.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule(style: .continuous)
                            .fill(ThemeColors.bgSubtle)
                    )
                }
            }

            // Filter Chips
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    filterChip(title: L10n.tr("All", locale: locale), option: .all)
                    if !trialItems.isEmpty {
                        filterChip(
                            title: L10n.tr("Free Trials (%lld)", locale: locale, arguments: [Int64(trialItems.count)]),
                            option: .trials
                        )
                    }
                    ForEach(usedCategories) { category in
                        filterChip(
                            title: category.localizedDisplayName,
                            option: .category(category),
                            symbol: category.sfSymbol
                        )
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)

            if filteredItems.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.title2)
                        .foregroundStyle(ThemeColors.textTertiary)
                    Text("No matching subscriptions")
                        .font(.headline)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Button("Clear Filters") {
                        HapticEngine.selection()
                        searchText = ""
                        selectedFilter = .all
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.brandPrimary)
                }
                .frame(maxWidth: .infinity)
                .kansoCard(padding: 24)
            } else {
                VStack(spacing: 10) {
                    ForEach(filteredItems) { item in
                        NavigationLink {
                            SubscriptionDetailView(item: item)
                        } label: {
                            SubscriptionRowCard(
                                item: item,
                                baseCurrencyCode: preferences.baseCurrencyCode,
                                fxOverrides: preferences.manualFXOverrides
                            )
                        }
                        .buttonStyle(KansoCardPressStyle())
                        .contextMenu {
                            Button {
                                cancelGuideItem = item
                            } label: {
                                Label("Cancel Guide", systemImage: "arrow.up.right.square")
                            }

                            Button(role: .destructive) {
                                itemToDelete = item
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
    }

    private func filterChip(title: String, option: FilterOption, symbol: String? = nil) -> some View {
        let isSelected = selectedFilter == option
        return Button {
            HapticEngine.selection()
            if reduceMotion {
                selectedFilter = option
            } else {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    selectedFilter = option
                }
            }
        } label: {
            HStack(spacing: 5) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.caption2.weight(.semibold))
                }
                Text(title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? ThemeColors.brandPrimary : ThemeColors.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background {
                if isSelected {
                    Capsule(style: .continuous)
                        .fill(ThemeColors.brandTint)
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(ThemeColors.brandPrimary.opacity(0.32), lineWidth: 1)
                        )
                        .matchedGeometryEffect(id: "activeFilterChip", in: filterNamespace)
                } else {
                    Capsule(style: .continuous)
                        .fill(ThemeColors.bgSubtle)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Canceled & Saved Section

    private var canceledArchiveSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                HapticEngine.selection()
                if reduceMotion {
                    showCanceledSection.toggle()
                } else {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                        showCanceledSection.toggle()
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "leaf.circle.fill")
                        .font(.title3)
                        .foregroundStyle(ThemeColors.urgencySafe)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Canceled & Paused (\(canceledItems.count))")
                            .font(.headline)
                            .foregroundStyle(ThemeColors.textPrimary)
                        if totalSavedAnnual > 0 {
                            let formatted = CurrencyFormatting.format(totalSavedAnnual, currencyCode: preferences.baseCurrencyCode, locale: locale)
                            Text("Saving \(formatted) every year")
                                .font(.caption.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(ThemeColors.urgencySafe)
                        }
                    }

                    Spacer()

                    Image(systemName: showCanceledSection ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(ThemeColors.textTertiary)
                }
                .kansoCard(padding: 14, cornerRadius: 16)
            }
            .buttonStyle(KansoCardPressStyle())

            if showCanceledSection {
                VStack(spacing: 10) {
                    ForEach(canceledItems) { item in
                        NavigationLink {
                            SubscriptionDetailView(item: item)
                        } label: {
                            SubscriptionRowCard(
                                item: item,
                                baseCurrencyCode: preferences.baseCurrencyCode,
                                fxOverrides: preferences.manualFXOverrides
                            )
                            .opacity(0.85)
                        }
                        .buttonStyle(KansoCardPressStyle())
                    }
                }
            }
        }
    }

    // MARK: - Polished Empty State

    private var emptyStateView: some View {
        ScrollView {
            VStack(spacing: 22) {
                Spacer(minLength: 36)

                ZStack {
                    Circle()
                        .fill(ThemeColors.brandTint)
                        .frame(width: 96, height: 96)
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.largeTitle.weight(.semibold))
                        .foregroundStyle(ThemeColors.brandPrimary)
                }

                VStack(spacing: 8) {
                    Text("Your Radar is clear")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(ThemeColors.textPrimary)
                        .multilineTextAlignment(.center)

                    Text("Add a subscription or free trial in seconds, or snap a receipt screenshot to import automatically on-device.")
                        .font(.subheadline)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 28)

                VStack(spacing: 12) {
                    Button {
                        HapticEngine.impact(.light)
                        router.quickAddInitialMode = .catalog
                        router.showQuickAdd = true
                    } label: {
                        Label("Add First Subscription", systemImage: "plus")
                    }
                    .buttonStyle(KansoPrimaryButtonStyle())

                    Button {
                        HapticEngine.impact(.light)
                        router.quickAddInitialMode = .scanner
                        router.showQuickAdd = true
                    } label: {
                        Label("Smart Scan Receipt", systemImage: "doc.viewfinder")
                    }
                    .buttonStyle(KansoSecondaryButtonStyle())

                    Button("Load Sample Data") {
                        HapticEngine.impact(.light)
                        _ = DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale, forceReset: false)
                        try? modelContext.save()
                        KansoSyncService.syncAll(
                            items: allItems,
                            preferences: preferences,
                            isPro: revenueCat.isPro,
                            modelContext: modelContext
                        )
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(ThemeColors.textSecondary)
                    .padding(.top, 4)
                }
                .padding(.horizontal, 28)

                Spacer(minLength: 40)
            }
        }
    }

    private func deleteItem(_ item: SubscriptionItem) {
        HapticEngine.warning()
        modelContext.delete(item)
        try? modelContext.save()
        KansoSyncService.syncAll(
            items: allItems,
            preferences: preferences,
            isPro: revenueCat.isPro,
            modelContext: modelContext
        )
    }
}

// MARK: - Urgent Trial Banner Card

private struct UrgentTrialBannerCard: View {
    @Environment(\.locale) private var locale
    let item: SubscriptionItem
    let onCancelGuide: () -> Void

    private var urgency: UrgencyLevel { item.urgencyLevel() }
    private var foreground: Color { ThemeColors.foreground(for: urgency) }
    private var background: Color { ThemeColors.background(for: urgency) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ServiceBrandAvatar(
                    brandColorHex: item.brandColorHex,
                    iconSymbol: item.iconSymbol,
                    monogram: item.monogram,
                    size: 44
                )

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 6) {
                        Text(item.name)
                            .font(KansoTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        Spacer(minLength: 4)

                        TrialCountdownPill(
                            urgency: urgency,
                            isTrial: true,
                            daysRemaining: item.daysUntilDeadline(),
                            hoursRemaining: item.hoursUntilDeadline()
                        )
                    }

                    let formatted = CurrencyFormatting.format(item.amount, currencyCode: item.currencyCode, locale: locale)
                    let dateFormatted = item.effectiveNextDate.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale))
                    Text("Would charge \(formatted)\(item.billingCycle.shortSuffix) on \(dateFormatted)")
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(2)

                    if item.billingPlatform.requires24HourEarlyCancel {
                        Text("Cancel 24h early for \(item.billingPlatform.displayName) renewals")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(foreground)
                            .lineLimit(2)
                    }
                }
            }

            HStack(spacing: 10) {
                Button(action: onCancelGuide) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.up.right.square.fill")
                        Text("Cancel Guide")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(foreground)
                    )
                }
                .buttonStyle(KansoCardPressStyle())

                NavigationLink {
                    SubscriptionDetailView(item: item)
                } label: {
                    Text("Details")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textPrimary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(ThemeColors.bgElevated)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                                )
                        )
                }
                .buttonStyle(KansoCardPressStyle())
            }
        }
        .kansoCard(
            padding: 15,
            cornerRadius: 18,
            fill: background,
            border: foreground.opacity(0.28),
            showsShadow: false
        )
    }
}

// MARK: - Upcoming Mini Card

private struct UpcomingMiniCard: View {
    @Environment(\.locale) private var locale
    let item: SubscriptionItem

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ServiceBrandAvatar(
                    brandColorHex: item.brandColorHex,
                    iconSymbol: item.iconSymbol,
                    monogram: item.monogram,
                    size: 34
                )
                Spacer(minLength: 4)
                TrialCountdownPill(
                    urgency: item.urgencyLevel(),
                    isTrial: item.status == .trial,
                    daysRemaining: item.daysUntilDeadline(),
                    hoursRemaining: item.hoursUntilDeadline(),
                    compact: true
                )
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.textPrimary)
                    .lineLimit(1)

                Text(CurrencyFormatting.format(item.amount, currencyCode: item.currencyCode, locale: locale))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(ThemeColors.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(item.cancelDeadlineDate.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale)))
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(width: 152, alignment: .leading)
        .kansoCard(padding: 13, cornerRadius: 16)
    }
}

// MARK: - Subscription Row Card

struct SubscriptionRowCard: View {
    @Environment(\.locale) private var locale
    let item: SubscriptionItem
    let baseCurrencyCode: String
    let fxOverrides: [String: Decimal]

    private var needsConversionHint: Bool {
        item.currencyCode.uppercased() != baseCurrencyCode.uppercased()
    }

    private var convertedMonthlyText: String? {
        guard needsConversionHint else { return nil }
        let converted = CurrencyConverter.shared.convert(
            item.monthlyNormalizedAmount,
            from: item.currencyCode,
            to: baseCurrencyCode,
            overrides: fxOverrides
        )
        return "≈ \(CurrencyFormatting.format(converted, currencyCode: baseCurrencyCode, locale: locale))/mo"
    }

    var body: some View {
        HStack(spacing: 12) {
            ServiceBrandAvatar(
                brandColorHex: item.brandColorHex,
                iconSymbol: item.iconSymbol,
                monogram: item.monogram,
                size: 44
            )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.name)
                        .font(KansoTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    if item.trialConvertedAt != nil && item.status == .active {
                        Text("Trial converted")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(ThemeColors.urgencyWarning)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(ThemeColors.urgencyWarningBg))
                            .lineLimit(1)
                    }
                }

                HStack(spacing: 6) {
                    if item.status == .canceled {
                        let saved = CurrencyFormatting.format(item.savedAnnualAmount, currencyCode: item.currencyCode, locale: locale)
                        Text("Canceled · Saved \(saved)/yr")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(ThemeColors.urgencySafe)
                            .lineLimit(1)
                    } else if item.status == .paused {
                        Text("Paused")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(ThemeColors.textTertiary)
                    } else {
                        Text(item.category.localizedDisplayName)
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .lineLimit(1)
                        Text("·")
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textTertiary)
                        Text(item.cancelDeadlineDate.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale)))
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(CurrencyFormatting.format(item.amount, currencyCode: item.currencyCode, locale: locale))
                        .kansoRowPriceStyle()
                        .foregroundStyle(ThemeColors.textPrimary)

                    Text(item.billingCycle.shortSuffix)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(ThemeColors.textTertiary)
                }

                if item.status == .trial || item.status == .active {
                    TrialCountdownPill(
                        urgency: item.urgencyLevel(),
                        isTrial: item.status == .trial,
                        daysRemaining: item.daysUntilDeadline(),
                        hoursRemaining: item.hoursUntilDeadline(),
                        compact: true
                    )
                }

                if let convertedMonthlyText {
                    Text(convertedMonthlyText)
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textTertiary)
                        .lineLimit(1)
                }
            }
        }
        .kansoCard(padding: 14, cornerRadius: 16)
    }
}
