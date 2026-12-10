import SwiftData
import SwiftUI

/// Tab 2: Outfit Studio combining the Saved Outfits Lookbook Gallery and
/// Smart Outfit Suggester (with Lock/Pin garments, Include Accessories toggle,
/// and 1-tap Open on Canvas / Wear Today).
struct OutfitStudioView: View {
    private struct SuggestionEditorPayload: Identifiable {
        let id = UUID()
        let suggestion: OutfitSuggestion
        let occasion: Occasion
        let season: Season
    }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(ClosetStoreManager.self) private var storeManager

    @Query(sort: \ClothingItem.createdAt, order: .reverse) private var allItems: [ClothingItem]
    @Query(sort: \OutfitCombination.updatedAt, order: .reverse) private var allOutfits: [OutfitCombination]

    // Gallery filter state
    @State private var selectedOccasionFilter: Occasion? = nil
    @State private var favoritesOnly = false
    @State private var editingOutfit: OutfitCombination? = nil
    @State private var showNewOutfitEditor = false
    @State private var suggestionToEdit: SuggestionEditorPayload? = nil
    @State private var toastMessage: String? = nil

    // Smart Suggester state
    @State private var suggestSeason: Season = Season.current()
    @State private var suggestOccasion: Occasion = .casual
    @State private var pinnedItemIDs: Set<UUID> = []
    @State private var includeAccessories: Bool = true
    @State private var excludeLaundry: Bool = true
    @State private var suggestionSeed: Int = 0
    @State private var showPinPicker = false
    @State private var didInitializeDefaults = false

    private let galleryColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var itemsByID: [UUID: ClothingItem] {
        Dictionary(allItems.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private var filteredOutfits: [OutfitCombination] {
        allOutfits.filter { outfit in
            if let selectedOccasionFilter, outfit.occasion != selectedOccasionFilter {
                return false
            }
            if favoritesOnly && !outfit.isFavorite {
                return false
            }
            return true
        }
    }

    private var pinnedItems: [ClothingItem] {
        allItems.filter { pinnedItemIDs.contains($0.id) }
    }

    private var currentSuggestions: [OutfitSuggestion] {
        let request = OutfitSuggestionRequest(
            season: suggestSeason,
            occasion: suggestOccasion,
            pinnedItemIDs: pinnedItemIDs,
            includeAccessories: includeAccessories,
            maxAccessories: includeAccessories ? 2 : 0,
            excludeLaundry: excludeLaundry,
            seed: suggestionSeed
        )
        return OutfitSuggestionEngine.generateSuggestions(
            from: allItems,
            request: request,
            count: 3,
            referenceDate: Date()
        )
    }

    var body: some View {
        @Bindable var bindableRouter = router

        NavigationStack {
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    Picker("", selection: $bindableRouter.studioMode) {
                        Text(L10n.tr("Saved Outfits", locale: locale))
                            .tag(AppRouter.StudioMode.gallery)
                        Text(L10n.tr("Smart Suggester", locale: locale))
                            .tag(AppRouter.StudioMode.suggester)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                    .background(ThemeColors.bgPrimary)

                    ScrollView {
                        VStack(spacing: 16) {
                            switch router.studioMode {
                            case .gallery:
                                savedOutfitsGallerySection
                            case .suggester:
                                smartSuggesterSection
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 6)
                        .padding(.bottom, 32)
                    }
                    .scrollIndicators(.hidden)
                }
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
            .navigationTitle(L10n.tr("Outfit Studio", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        handleCreateNewOutfitTap()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.accentPrimary)
                    }
                    .accessibilityLabel(L10n.tr("New Outfit", locale: locale))
                }
            }
            .onAppear {
                if !didInitializeDefaults {
                    includeAccessories = preferences.defaultIncludeAccessories
                    didInitializeDefaults = true
                }
                consumePendingPinnedItemIfNeeded()
            }
            .onChange(of: router.pinnedSuggesterItemID) { _, _ in
                consumePendingPinnedItemIfNeeded()
            }
            .sheet(item: $editingOutfit) { outfit in
                OutfitCanvasEditorView(editingOutfit: outfit)
                    .environment(\.locale, locale)
            }
            .sheet(isPresented: $showNewOutfitEditor) {
                OutfitCanvasEditorView(editingOutfit: nil)
                    .environment(\.locale, locale)
            }
            .sheet(item: $suggestionToEdit) { payload in
                OutfitCanvasEditorView(
                    editingOutfit: nil,
                    initialItems: payload.suggestion.items,
                    initialPlacements: payload.suggestion.placements,
                    initialName: payload.suggestion.suggestedName,
                    initialOccasion: payload.occasion,
                    initialSeason: payload.season
                )
                .environment(\.locale, locale)
            }
            .sheet(isPresented: $showPinPicker) {
                GarmentMultiPickerSheet(
                    allItems: allItems,
                    selectedIDs: pinnedItemIDs
                ) { chosen in
                    pinnedItemIDs = Set(chosen.map(\.id))
                }
                .environment(\.locale, locale)
            }
        }
    }

    // MARK: - Saved Outfits Gallery

    private var savedOutfitsGallerySection: some View {
        VStack(spacing: 14) {
            // Occasion Filter Strip
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    galleryFilterChip(
                        title: L10n.tr("All", locale: locale),
                        isSelected: selectedOccasionFilter == nil && !favoritesOnly
                    ) {
                        selectedOccasionFilter = nil
                        favoritesOnly = false
                    }

                    galleryFilterChip(
                        title: L10n.tr("Favorites", locale: locale),
                        isSelected: favoritesOnly
                    ) {
                        favoritesOnly.toggle()
                    }

                    ForEach(Occasion.allCases) { occ in
                        galleryFilterChip(
                            title: occ.localizedTitle(locale: locale),
                            isSelected: selectedOccasionFilter == occ
                        ) {
                            selectedOccasionFilter = (selectedOccasionFilter == occ) ? nil : occ
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)

            if allOutfits.isEmpty {
                emptyOutfitsCard
            } else if filteredOutfits.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "square.stack.3d.up")
                        .font(.title2)
                        .foregroundStyle(ThemeColors.textTertiary)
                    Text(L10n.tr("No Outfits Yet", locale: locale))
                        .font(.headline)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Button(L10n.tr("Clear", locale: locale)) {
                        selectedOccasionFilter = nil
                        favoritesOnly = false
                    }
                    .buttonStyle(ClosetSecondaryButtonStyle())
                    .frame(maxWidth: 160)
                }
                .frame(maxWidth: .infinity)
                .closetCard(padding: 24, cornerRadius: 18, showsShadow: false)
            } else {
                LazyVGrid(columns: galleryColumns, spacing: 12) {
                    ForEach(filteredOutfits) { outfit in
                        savedOutfitCard(outfit)
                    }
                }
            }
        }
    }

    private func savedOutfitCard(_ outfit: OutfitCombination) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Button {
                HapticEngine.selection()
                editingOutfit = outfit
            } label: {
                ZStack(alignment: .topTrailing) {
                    OutfitCollagePreviewView(
                        placements: outfit.placements,
                        itemsByID: itemsByID,
                        cornerRadius: 14
                    )
                    .frame(height: 164)

                    if outfit.isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(ThemeColors.accentPrimary)
                            .padding(6)
                            .background(Circle().fill(ThemeColors.bgElevated.opacity(0.92)))
                            .padding(8)
                    }
                }
            }
            .buttonStyle(ClosetCardPressStyle())
            .accessibilityLabel(L10n.tr("Edit %@", locale: locale, arguments: [outfit.name]))

            VStack(alignment: .leading, spacing: 3) {
                Text(outfit.name)
                    .font(ClosetTypography.garmentTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Text(outfit.occasion.localizedTitle(locale: locale))
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(1)
                    Text("·")
                        .foregroundStyle(ThemeColors.textTertiary)
                    Text(L10n.tr("%lld items", locale: locale, arguments: [Int64(outfit.itemIDs.count)]))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textTertiary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 2)

            Button {
                logOutfitWearToday(outfit)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                    Text(L10n.tr("Wear Today", locale: locale))
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(ThemeColors.accentPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(ThemeColors.accentTint)
                )
            }
            .buttonStyle(.plain)
        }
        .closetCard(padding: 10, cornerRadius: 18)
        .contextMenu {
            Button {
                editingOutfit = outfit
            } label: {
                Label(L10n.tr("Edit Outfit", locale: locale), systemImage: "pencil")
            }

            Button {
                logOutfitWearToday(outfit)
            } label: {
                Label(L10n.tr("Wear Today", locale: locale), systemImage: "calendar.badge.plus")
            }

            Button {
                HapticEngine.selection()
                outfit.isFavorite.toggle()
                outfit.updatedAt = Date()
                try? modelContext.save()
                ClosetSyncService.syncAll(
                    modelContext: modelContext,
                    preferences: preferences,
                    isPro: storeManager.isPro
                )
            } label: {
                Label(
                    L10n.tr("Favorites", locale: locale),
                    systemImage: outfit.isFavorite ? "heart.slash" : "heart.fill"
                )
            }

            Divider()

            Button(role: .destructive) {
                deleteOutfit(outfit)
            } label: {
                Label(L10n.tr("Delete", locale: locale), systemImage: "trash")
            }
        }
    }

    private var emptyOutfitsCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(ThemeColors.accentTint)
                    .frame(width: 64, height: 64)
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(ThemeColors.accentPrimary)
            }

            Text(L10n.tr("No Outfits Yet", locale: locale))
                .font(ClosetTypography.editorialTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            Text(L10n.tr("Create your first look on the interactive canvas or let Smart Suggester style one for you.", locale: locale))
                .font(.subheadline)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 10) {
                Button {
                    handleCreateNewOutfitTap()
                } label: {
                    Label(L10n.tr("New Outfit", locale: locale), systemImage: "plus")
                }
                .buttonStyle(ClosetPrimaryButtonStyle())

                Button {
                    HapticEngine.selection()
                    router.studioMode = .suggester
                } label: {
                    Label(L10n.tr("Smart Suggester", locale: locale), systemImage: "sparkles")
                }
                .buttonStyle(ClosetSecondaryButtonStyle())
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .closetCard(padding: 24, cornerRadius: 20)
        .padding(.top, 12)
    }

    // MARK: - Smart Outfit Suggester (Pinning + Accessories Toggle)

    private var smartSuggesterSection: some View {
        VStack(spacing: 16) {
            // Controls Card
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.tr("Seasons", locale: locale))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ThemeColors.textSecondary)
                        Picker("", selection: $suggestSeason) {
                            ForEach(Season.allCases) { s in
                                Text(s.localizedTitle(locale: locale)).tag(s)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(ThemeColors.accentPrimary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.tr("Occasions", locale: locale))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ThemeColors.textSecondary)
                        Picker("", selection: $suggestOccasion) {
                            ForEach(Occasion.allCases) { occ in
                                Text(occ.localizedTitle(locale: locale)).tag(occ)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(ThemeColors.accentPrimary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Divider().overlay(ThemeColors.hairlineBorder)

                Toggle(isOn: $includeAccessories) {
                    HStack(spacing: 8) {
                        Image(systemName: "handbag.fill")
                            .foregroundStyle(ThemeColors.accentPrimary)
                        Text(L10n.tr("Include Accessories", locale: locale))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(ThemeColors.textPrimary)
                    }
                }
                .tint(ThemeColors.accentPrimary)

                Toggle(isOn: $excludeLaundry) {
                    HStack(spacing: 8) {
                        Image(systemName: "washer.fill")
                            .foregroundStyle(ThemeColors.statusLaundry)
                        Text(L10n.tr("Exclude Laundry", locale: locale))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(ThemeColors.textPrimary)
                    }
                }
                .tint(ThemeColors.accentPrimary)

                Divider().overlay(ThemeColors.hairlineBorder)

                // Pin / Lock Garments Section
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label(L10n.tr("Pin Garments", locale: locale), systemImage: "pin.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ThemeColors.textPrimary)
                        Spacer()
                        if !pinnedItemIDs.isEmpty {
                            Button(L10n.tr("Clear", locale: locale)) {
                                HapticEngine.selection()
                                pinnedItemIDs.removeAll()
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Button(L10n.tr("Add", locale: locale)) {
                            HapticEngine.selection()
                            if storeManager.isPro {
                                showPinPicker = true
                            } else {
                                router.showPaywall = true
                            }
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(ThemeColors.accentPrimary)
                    }

                    if !pinnedItems.isEmpty {
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                ForEach(pinnedItems) { item in
                                    HStack(spacing: 6) {
                                        Image(systemName: "pin.fill")
                                            .font(.caption2)
                                            .foregroundStyle(ThemeColors.accentPrimary)
                                        Text(item.name)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(ThemeColors.textPrimary)
                                            .lineLimit(1)
                                        Button {
                                            HapticEngine.selection()
                                            pinnedItemIDs.remove(item.id)
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.caption)
                                                .foregroundStyle(ThemeColors.textTertiary)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel(L10n.tr("Unpin %@", locale: locale, arguments: [item.name]))
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(ThemeColors.accentTint))
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                    }
                }

                Button {
                    if storeManager.isPro {
                        HapticEngine.impact(.light)
                        suggestionSeed += 1
                    } else {
                        HapticEngine.selection()
                        router.showPaywall = true
                    }
                } label: {
                    Label(
                        storeManager.isPro
                            ? L10n.tr("Shuffle Ideas", locale: locale)
                            : L10n.tr("Upgrade to Pro", locale: locale),
                        systemImage: storeManager.isPro ? "shuffle" : "crown.fill"
                    )
                }
                .buttonStyle(ClosetPrimaryButtonStyle(
                    backgroundColor: storeManager.isPro ? ThemeColors.accentPrimary : ThemeColors.proGold
                ))
            }
            .closetCard(padding: 16, cornerRadius: 18)

            // Generated Suggestions Results
            if currentSuggestions.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .font(.title2)
                        .foregroundStyle(ThemeColors.textTertiary)
                    Text(L10n.tr("Not enough clean garments to generate an outfit. Add a few tops, bottoms, or dresses first.", locale: locale))
                        .font(.subheadline)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .closetCard(padding: 22, cornerRadius: 18, showsShadow: false)
            } else {
                // Show 1 preview card for Free users (with Pro banner for full generator & pinning), all 3 for Pro
                let displayed = storeManager.isPro ? currentSuggestions : Array(currentSuggestions.prefix(1))
                ForEach(displayed) { suggestion in
                    suggestionResultCard(suggestion)
                }

                if !storeManager.isPro {
                    proSuggesterUpsellCard
                }
            }
        }
    }

    private func suggestionResultCard(_ suggestion: OutfitSuggestion) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(suggestion.suggestedName)
                        .font(ClosetTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(suggestion.harmonySummary)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(ThemeColors.statusClean)
                }
                Spacer()
                Text(L10n.tr("%lld items", locale: locale, arguments: [Int64(suggestion.items.count)]))
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(ThemeColors.textSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(ThemeColors.bgSubtle))
            }

            OutfitCollagePreviewView(
                placements: suggestion.placements,
                itemsByID: itemsByID,
                cornerRadius: 16
            )
            .frame(height: 220)

            // Included pieces chips (highlighting pinned & accessories)
            FlowLayout(spacing: 6) {
                ForEach(suggestion.items) { item in
                    let isPinned = pinnedItemIDs.contains(item.id)
                    HStack(spacing: 4) {
                        if isPinned {
                            Image(systemName: "pin.fill")
                                .font(.caption2)
                                .foregroundStyle(ThemeColors.accentPrimary)
                        } else {
                            Circle()
                                .fill(Color(hex: item.colorHex))
                                .frame(width: 7, height: 7)
                        }
                        Text(item.name)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(ThemeColors.textPrimary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(isPinned ? ThemeColors.accentTint : ThemeColors.bgSubtle))
                }
            }

            HStack(spacing: 10) {
                Button {
                    saveSuggestionDirectly(suggestion)
                } label: {
                    Label(L10n.tr("Save to Outfits", locale: locale), systemImage: "bookmark.fill")
                }
                .buttonStyle(ClosetPrimaryButtonStyle())

                Button {
                    openSuggestionOnCanvas(suggestion)
                } label: {
                    Label(L10n.tr("Open on Canvas", locale: locale), systemImage: "square.and.pencil")
                }
                .buttonStyle(ClosetSecondaryButtonStyle())
            }
        }
        .closetCard(padding: 15, cornerRadius: 20)
    }

    private var proSuggesterUpsellCard: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ThemeColors.proGoldBg)
                    .frame(width: 44, height: 44)
                Image(systemName: "crown.fill")
                    .font(.headline)
                    .foregroundStyle(ThemeColors.proGold)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.tr("Smart Outfit Generator & Pinning", locale: locale))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)
                Text(L10n.tr("Pay once. No subscriptions required. No AI credits. No ads.", locale: locale))
                    .font(.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            Button(L10n.tr("Pro", locale: locale)) {
                HapticEngine.selection()
                router.showPaywall = true
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(ThemeColors.proGold))
        }
        .closetCard(padding: 14, cornerRadius: 16, showsShadow: false)
    }

    private func galleryFilterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            HapticEngine.selection()
            action()
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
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

    // MARK: - Actions

    private func consumePendingPinnedItemIfNeeded() {
        if let pendingID = router.pinnedSuggesterItemID {
            pinnedItemIDs.insert(pendingID)
            router.pinnedSuggesterItemID = nil
        }
    }

    private func handleCreateNewOutfitTap() {
        HapticEngine.impact(.light)
        if storeManager.canAddOutfit(currentCount: allOutfits.count) {
            showNewOutfitEditor = true
        } else {
            HapticEngine.warning()
            router.showPaywall = true
        }
    }

    private func saveSuggestionDirectly(_ suggestion: OutfitSuggestion) {
        guard storeManager.canAddOutfit(currentCount: allOutfits.count) else {
            HapticEngine.warning()
            router.showPaywall = true
            return
        }

        let created = OutfitCombination(
            name: suggestion.suggestedName,
            occasion: suggestOccasion,
            season: suggestSeason,
            itemIDs: suggestion.itemIDs,
            placements: suggestion.placements
        )
        modelContext.insert(created)
        try? modelContext.save()
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: true
        )
        HapticEngine.success()
        showToast(L10n.tr("Outfit Saved", locale: locale))
    }

    private func openSuggestionOnCanvas(_ suggestion: OutfitSuggestion) {
        guard storeManager.canAddOutfit(currentCount: allOutfits.count) else {
            HapticEngine.warning()
            router.showPaywall = true
            return
        }
        HapticEngine.selection()
        suggestionToEdit = SuggestionEditorPayload(
            suggestion: suggestion,
            occasion: suggestOccasion,
            season: suggestSeason
        )
    }

    private func logOutfitWearToday(_ outfit: OutfitCombination) {
        let now = Date()
        let entry = OutfitLogEntry(
            date: now,
            timeSlot: .day,
            outfitID: outfit.id,
            outfitNameSnapshot: outfit.name,
            itemIDs: outfit.itemIDs
        )
        modelContext.insert(entry)
        WardrobeAnalyticsService.applyLogEntry(entry, to: allItems)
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

    private func deleteOutfit(_ outfit: OutfitCombination) {
        modelContext.delete(outfit)
        try? modelContext.save()
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: true
        )
        HapticEngine.impact(.medium)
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
