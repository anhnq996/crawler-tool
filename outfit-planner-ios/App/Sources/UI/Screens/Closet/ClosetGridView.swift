import SwiftData
import SwiftUI

/// Tab 1: Editorial 2-column digital closet with category chips (including Accessories),
/// instant search, season/color/tag/laundry/favorite filters, quick laundry toggle, and `+` Add Garment.
struct ClosetGridView: View {
    private enum LaundryFilter: String, CaseIterable, Identifiable {
        case all
        case cleanOnly
        case inLaundry

        var id: String { rawValue }
    }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(ClosetStoreManager.self) private var storeManager

    @Query(sort: \ClothingItem.createdAt, order: .reverse) private var allItems: [ClothingItem]
    @Query(sort: \OutfitCombination.updatedAt, order: .reverse) private var allOutfits: [OutfitCombination]

    @State private var searchText = ""
    @State private var selectedCategory: ClothingCategory? = nil
    @State private var selectedSeason: Season? = nil
    @State private var selectedColor: WardrobeColor? = nil
    @State private var selectedTag: String? = nil
    @State private var favoritesOnly = false
    @State private var laundryFilter: LaundryFilter = .all
    @State private var showFilterPanel = false
    @State private var editingItem: ClothingItem? = nil
    @State private var toastMessage: String? = nil

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var availableColors: [WardrobeColor] {
        let present = Set(allItems.map(\.wardrobeColor))
        return WardrobeColor.allCases.filter { present.contains($0) }
    }

    private var availableTags: [String] {
        var seen = Set<String>()
        var tags: [String] = []
        for item in allItems {
            for tag in item.customTags {
                let key = tag.lowercased()
                if seen.insert(key).inserted {
                    tags.append(tag)
                }
            }
        }
        return tags.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private var activeFilterCount: Int {
        var count = 0
        if selectedSeason != nil { count += 1 }
        if selectedColor != nil { count += 1 }
        if selectedTag != nil { count += 1 }
        if favoritesOnly { count += 1 }
        if laundryFilter != .all { count += 1 }
        return count
    }

    private var filteredItems: [ClothingItem] {
        allItems.filter { item in
            if let selectedCategory, item.category != selectedCategory {
                return false
            }
            if let selectedSeason, !item.seasons.contains(where: { $0.isCompatible(with: selectedSeason) }) {
                return false
            }
            if let selectedColor, item.wardrobeColor != selectedColor {
                return false
            }
            if let selectedTag,
               !item.customTags.contains(where: { $0.caseInsensitiveCompare(selectedTag) == .orderedSame }) {
                return false
            }
            if favoritesOnly && !item.isFavorite {
                return false
            }
            switch laundryFilter {
            case .all: break
            case .cleanOnly: if item.isInLaundry { return false }
            case .inLaundry: if !item.isInLaundry { return false }
            }
            if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return item.matchesSearch(searchText, locale: locale)
            }
            return true
        }
    }

    private var laundryCount: Int {
        allItems.filter(\.isInLaundry).count
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                ScrollView {
                    VStack(spacing: 14) {
                        summaryBar
                        searchAndFilterBar
                        categoryChipsBar

                        if showFilterPanel {
                            expandedFiltersCard
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }

                        if allItems.isEmpty {
                            emptyClosetView
                        } else if filteredItems.isEmpty {
                            noMatchingGarmentsView
                        } else {
                            LazyVGrid(columns: gridColumns, spacing: 12) {
                                ForEach(filteredItems) { item in
                                    Button {
                                        HapticEngine.selection()
                                        editingItem = item
                                    } label: {
                                        GarmentCardView(
                                            item: item,
                                            currencyCode: preferences.currencyCode
                                        ) {
                                            toggleLaundry(for: item)
                                        }
                                    }
                                    .buttonStyle(ClosetCardPressStyle())
                                    .contextMenu {
                                        Button {
                                            editingItem = item
                                        } label: {
                                            Label(L10n.tr("Edit", locale: locale), systemImage: "pencil")
                                        }

                                        Button {
                                            toggleFavorite(for: item)
                                        } label: {
                                            Label(
                                                L10n.tr("Favorites", locale: locale),
                                                systemImage: item.isFavorite ? "heart.slash" : "heart.fill"
                                            )
                                        }

                                        Button {
                                            toggleLaundry(for: item)
                                        } label: {
                                            Label(
                                                item.isInLaundry
                                                    ? L10n.tr("Mark Clean", locale: locale)
                                                    : L10n.tr("Send to Laundry", locale: locale),
                                                systemImage: item.isInLaundry ? "checkmark.circle" : "washer"
                                            )
                                        }

                                        Button {
                                            logSingleItemToday(item)
                                        } label: {
                                            Label(L10n.tr("Wear Today", locale: locale), systemImage: "calendar.badge.plus")
                                        }

                                        Button {
                                            router.openSuggester(pinning: item.id)
                                        } label: {
                                            Label(L10n.tr("Pin Garments", locale: locale), systemImage: "pin.fill")
                                        }

                                        Divider()

                                        Button(role: .destructive) {
                                            deleteItem(item)
                                        } label: {
                                            Label(L10n.tr("Delete", locale: locale), systemImage: "trash")
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .background(ThemeColors.bgPrimary.ignoresSafeArea())

                if let toastMessage {
                    Text(toastMessage)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(ThemeColors.textPrimary.opacity(0.92)))
                        .padding(.bottom, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .navigationTitle(L10n.tr("My Closet", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        handleAddGarmentTap()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.accentPrimary)
                    }
                    .accessibilityLabel(L10n.tr("Add Garment", locale: locale))
                }
            }
            .sheet(item: $editingItem) { item in
                AddEditGarmentView(editingItem: item)
                    .environment(\.locale, locale)
            }
        }
    }

    // MARK: - Top Summary Bar

    private var summaryBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "tshirt.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.accentPrimary)
                Text(L10n.tr("%lld items", locale: locale, arguments: [Int64(allItems.count)]))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(ThemeColors.textPrimary)
            }

            if laundryCount > 0 {
                Button {
                    HapticEngine.selection()
                    laundryFilter = (laundryFilter == .inLaundry) ? .all : .inLaundry
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "washer.fill")
                            .font(.caption2.weight(.bold))
                        Text("\(laundryCount) \(L10n.tr("Laundry", locale: locale))")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                    }
                    .foregroundStyle(ThemeColors.statusLaundry)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(ThemeColors.statusLaundryBg)
                            .overlay(
                                Capsule().strokeBorder(
                                    laundryFilter == .inLaundry ? ThemeColors.statusLaundry : Color.clear,
                                    lineWidth: 1.2
                                )
                            )
                    )
                }
                .buttonStyle(.plain)
            }

            Spacer()

            if !storeManager.isPro {
                Button {
                    HapticEngine.selection()
                    router.showPaywall = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "crown.fill")
                            .font(.caption2)
                        Text("\(allItems.count)/\(AppConstants.freeClothingItemLimit)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                    }
                    .foregroundStyle(ThemeColors.proGold)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(ThemeColors.proGoldBg))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Search & Filter Toggle

    private var searchAndFilterBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(ThemeColors.textTertiary)
                TextField(
                    L10n.tr("Search garments, brands, tags...", locale: locale),
                    text: $searchText
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(ThemeColors.textTertiary)
                    }
                    .accessibilityLabel(L10n.tr("Clear search", locale: locale))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ThemeColors.bgElevated)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                    )
            )

            Button {
                HapticEngine.selection()
                withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.84)) {
                    showFilterPanel.toggle()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "line.3.horizontal.decrease.circle\(activeFilterCount > 0 ? ".fill" : "")")
                        .font(.subheadline.weight(.semibold))
                    if activeFilterCount > 0 {
                        Text("\(activeFilterCount)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                    }
                }
                .foregroundStyle(activeFilterCount > 0 || showFilterPanel ? .white : ThemeColors.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(activeFilterCount > 0 || showFilterPanel ? ThemeColors.accentPrimary : ThemeColors.bgElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.tr("Filter", locale: locale))
        }
    }

    // MARK: - Category Chips (Includes Accessories)

    private var categoryChipsBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                categoryChip(title: L10n.tr("All", locale: locale), category: nil, count: allItems.count)
                ForEach(ClothingCategory.allCases) { category in
                    let count = allItems.filter { $0.category == category }.count
                    categoryChip(
                        title: category.localizedTitle(locale: locale),
                        category: category,
                        count: count
                    )
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func categoryChip(title: String, category: ClothingCategory?, count: Int) -> some View {
        let isSelected = selectedCategory == category
        return Button {
            HapticEngine.selection()
            selectedCategory = category
        } label: {
            HStack(spacing: 5) {
                if let category {
                    Image(systemName: category.symbolName)
                        .font(.caption2.weight(.semibold))
                }
                Text(title)
                    .font(.caption.weight(.semibold))
                if count > 0 {
                    Text("\(count)")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .opacity(isSelected ? 0.85 : 0.65)
                }
            }
            .foregroundStyle(isSelected ? .white : ThemeColors.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                Capsule(style: .continuous)
                    .fill(isSelected ? ThemeColors.accentPrimary : ThemeColors.bgSubtle)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Expandable Filters Card

    private var expandedFiltersCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.tr("Filter", locale: locale))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                if activeFilterCount > 0 {
                    Button(L10n.tr("Clear", locale: locale)) {
                        HapticEngine.selection()
                        clearAllFilters()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.accentPrimary)
                }
            }

            // Laundry & Favorites Row
            HStack(spacing: 8) {
                filterPill(
                    title: L10n.tr("Clean Only", locale: locale),
                    isSelected: laundryFilter == .cleanOnly
                ) {
                    laundryFilter = (laundryFilter == .cleanOnly) ? .all : .cleanOnly
                }

                filterPill(
                    title: L10n.tr("In Laundry", locale: locale),
                    isSelected: laundryFilter == .inLaundry
                ) {
                    laundryFilter = (laundryFilter == .inLaundry) ? .all : .inLaundry
                }

                filterPill(
                    title: L10n.tr("Favorites", locale: locale),
                    isSelected: favoritesOnly
                ) {
                    favoritesOnly.toggle()
                }
            }

            // Season Filter
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.tr("Seasons", locale: locale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        filterPill(title: L10n.tr("All", locale: locale), isSelected: selectedSeason == nil) {
                            selectedSeason = nil
                        }
                        ForEach(Season.allCases) { season in
                            filterPill(
                                title: season.localizedTitle(locale: locale),
                                isSelected: selectedSeason == season
                            ) {
                                selectedSeason = (selectedSeason == season) ? nil : season
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }

            // Color Filter
            if !availableColors.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr("Color", locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    ColorFilterStrip(selectedColor: $selectedColor, availableColors: availableColors)
                }
            }

            // Custom Tag Filter
            if !availableTags.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr("Custom Tags", locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    ScrollView(.horizontal) {
                        HStack(spacing: 6) {
                            filterPill(title: L10n.tr("All", locale: locale), isSelected: selectedTag == nil) {
                                selectedTag = nil
                            }
                            ForEach(availableTags, id: \.self) { tag in
                                filterPill(
                                    title: "#\(tag)",
                                    isSelected: selectedTag?.caseInsensitiveCompare(tag) == .orderedSame
                                ) {
                                    if selectedTag?.caseInsensitiveCompare(tag) == .orderedSame {
                                        selectedTag = nil
                                    } else {
                                        selectedTag = tag
                                    }
                                }
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
        .closetCard(padding: 14, cornerRadius: 16, showsShadow: false)
    }

    private func filterPill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            HapticEngine.selection()
            action()
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? .white : ThemeColors.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? ThemeColors.accentPrimary : ThemeColors.bgSubtle)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Empty States

    private var emptyClosetView: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(ThemeColors.accentTint)
                    .frame(width: 66, height: 66)
                Image(systemName: "tshirt.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(ThemeColors.accentPrimary)
            }

            Text(L10n.tr("No Garments Yet", locale: locale))
                .font(ClosetTypography.editorialTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            Text(L10n.tr("Add your first piece with on-device background removal or load our sample capsule wardrobe.", locale: locale))
                .font(.subheadline)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 10) {
                Button {
                    handleAddGarmentTap()
                } label: {
                    Label(L10n.tr("Add Garment", locale: locale), systemImage: "plus")
                }
                .buttonStyle(ClosetPrimaryButtonStyle())

                Button {
                    loadDemoCloset()
                } label: {
                    Label(L10n.tr("Load Demo Closet", locale: locale), systemImage: "sparkles")
                }
                .buttonStyle(ClosetSecondaryButtonStyle())
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .closetCard(padding: 24, cornerRadius: 20)
        .padding(.top, 16)
    }

    private var noMatchingGarmentsView: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.title2)
                .foregroundStyle(ThemeColors.textTertiary)

            Text(L10n.tr("No Matching Garments", locale: locale))
                .font(.headline)
                .foregroundStyle(ThemeColors.textPrimary)

            Text(L10n.tr("Try clearing your search or category filter.", locale: locale))
                .font(.caption)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)

            Button(L10n.tr("Clear", locale: locale)) {
                HapticEngine.selection()
                searchText = ""
                selectedCategory = nil
                clearAllFilters()
            }
            .buttonStyle(ClosetSecondaryButtonStyle())
            .frame(maxWidth: 160)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .closetCard(padding: 24, cornerRadius: 18, showsShadow: false)
        .padding(.top, 12)
    }

    // MARK: - Actions

    private func handleAddGarmentTap() {
        HapticEngine.impact(.light)
        if storeManager.canAddClothingItem(currentCount: allItems.count) {
            router.activeSheet = .addGarment
        } else {
            HapticEngine.warning()
            router.showPaywall = true
        }
    }

    private func toggleLaundry(for item: ClothingItem) {
        item.isInLaundry.toggle()
        item.updatedAt = Date()
        try? modelContext.save()
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro
        )
    }

    private func toggleFavorite(for item: ClothingItem) {
        HapticEngine.selection()
        item.isFavorite.toggle()
        item.updatedAt = Date()
        try? modelContext.save()
    }

    private func logSingleItemToday(_ item: ClothingItem) {
        let now = Date()
        let entry = OutfitLogEntry(
            date: now,
            timeSlot: .day,
            outfitID: nil,
            outfitNameSnapshot: item.name,
            itemIDs: [item.id]
        )
        modelContext.insert(entry)
        WardrobeAnalyticsService.applyLogEntry(entry, to: [item])
        try? modelContext.save()
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: true
        )
        HapticEngine.success()
        showToast(L10n.tr("Logged for Today", locale: locale))
    }

    private func deleteItem(_ item: ClothingItem) {
        let deletedID = item.id
        ClosetImageStorage.shared.deleteImages(for: item)
        GarmentImageMemoryCache.shared.invalidate(filename: item.imageFilename)
        GarmentImageMemoryCache.shared.invalidate(filename: item.originalImageFilename)
        GarmentImageMemoryCache.shared.invalidate(filename: item.thumbnailFilename)

        for outfit in allOutfits where outfit.itemIDs.contains(deletedID) {
            outfit.itemIDs = outfit.itemIDs.filter { $0 != deletedID }
        }

        modelContext.delete(item)
        try? modelContext.save()
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: true
        )
        HapticEngine.impact(.medium)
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
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: inserted > 0
        )
        if inserted > 0 {
            HapticEngine.success()
            showToast(L10n.tr("Sample Closet Loaded", locale: locale))
        }
    }

    private func clearAllFilters() {
        selectedSeason = nil
        selectedColor = nil
        selectedTag = nil
        favoritesOnly = false
        laundryFilter = .all
    }

    private func showToast(_ message: String) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85)) {
            toastMessage = message
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation(reduceMotion ? nil : .default) {
                if toastMessage == message {
                    toastMessage = nil
                }
            }
        }
    }
}
