import SwiftData
import SwiftUI

/// Trip Packing List builder generating an automatic deduplicated garment checklist
/// from chosen outfits (`WardrobeAnalyticsService.deduplicatedPackingItems`) plus extra travel essentials.
struct TripPackingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(ClosetStoreManager.self) private var storeManager

    @Query(sort: \PackingList.startDate, order: .reverse) private var packingLists: [PackingList]
    @Query(sort: \OutfitCombination.updatedAt, order: .reverse) private var allOutfits: [OutfitCombination]
    @Query(sort: \ClothingItem.createdAt, order: .reverse) private var allItems: [ClothingItem]

    @Binding var showCreateSheet: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if !storeManager.isPro {
                    proPackingBanner
                }

                if packingLists.isEmpty {
                    emptyPackingCard
                } else {
                    ForEach(packingLists) { list in
                        NavigationLink {
                            TripPackingDetailView(packingList: list)
                        } label: {
                            tripSummaryCard(list)
                        }
                        .buttonStyle(ClosetCardPressStyle())
                        .contextMenu {
                            Button(role: .destructive) {
                                deleteList(list)
                            } label: {
                                Label(L10n.tr("Delete", locale: locale), systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .sheet(isPresented: $showCreateSheet) {
            CreatePackingListSheet(allOutfits: allOutfits) { created in
                modelContext.insert(created)
                try? modelContext.save()
                ClosetSyncService.syncAll(
                    modelContext: modelContext,
                    preferences: preferences,
                    isPro: storeManager.isPro,
                    saveAutoSnapshot: true
                )
                HapticEngine.success()
            }
            .environment(\.locale, locale)
        }
    }

    private func tripSummaryCard(_ list: PackingList) -> some View {
        let result = WardrobeAnalyticsService.deduplicatedPackingItems(
            for: list,
            outfits: allOutfits,
            allItems: allItems
        )

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(list.tripName)
                        .font(ClosetTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)

                    HStack(spacing: 6) {
                        if !list.destination.isEmpty {
                            Label(list.destination, systemImage: "mappin.and.ellipse")
                                .font(.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                            Text("·")
                                .foregroundStyle(ThemeColors.textTertiary)
                        }
                        Text(L10n.tr("%lld days", locale: locale, arguments: [Int64(list.tripDaysCount)]))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.accentPrimary)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ThemeColors.textTertiary)
            }

            HStack(spacing: 8) {
                Text(list.startDate.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale)))
                Text("–")
                Text(list.endDate.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale)))
                Spacer()
                Text(
                    L10n.tr(
                        "%lld of %lld packed",
                        locale: locale,
                        arguments: [Int64(result.totalPackedCount), Int64(result.totalChecklistCount)]
                    )
                )
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(result.progressFraction >= 1.0 && result.totalChecklistCount > 0 ? ThemeColors.statusClean : ThemeColors.textSecondary)
            }
            .font(.caption)
            .foregroundStyle(ThemeColors.textSecondary)

            ProgressView(value: result.progressFraction)
                .tint(result.progressFraction >= 1.0 && result.totalChecklistCount > 0 ? ThemeColors.statusClean : ThemeColors.accentPrimary)
        }
        .closetCard(padding: 16, cornerRadius: 18)
    }

    private var emptyPackingCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(ThemeColors.accentTint)
                    .frame(width: 64, height: 64)
                Image(systemName: "suitcase.rolling.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(ThemeColors.accentPrimary)
            }

            Text(L10n.tr("No Packing Lists Yet", locale: locale))
                .font(ClosetTypography.editorialTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            Text(L10n.tr("Select outfits for an upcoming trip and ClosetCraft automatically deduplicates every garment into a clean checklist.", locale: locale))
                .font(.subheadline)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                HapticEngine.impact(.light)
                if storeManager.isPro {
                    showCreateSheet = true
                } else {
                    router.showPaywall = true
                }
            } label: {
                Label(L10n.tr("New Packing List", locale: locale), systemImage: "plus")
            }
            .buttonStyle(ClosetPrimaryButtonStyle())
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .closetCard(padding: 24, cornerRadius: 20)
        .padding(.top, 12)
    }

    private var proPackingBanner: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ThemeColors.proGoldBg)
                    .frame(width: 42, height: 42)
                Image(systemName: "suitcase.rolling.fill")
                    .font(.headline)
                    .foregroundStyle(ThemeColors.proGold)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.tr("Trip Packing Auto-Deduplication", locale: locale))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)
                Text(L10n.tr("Select outfits for an upcoming trip and ClosetCraft automatically deduplicates every garment into a clean checklist.", locale: locale))
                    .font(.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 4)

            Button(L10n.tr("Pro", locale: locale)) {
                router.showPaywall = true
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(Capsule().fill(ThemeColors.proGold))
        }
        .closetCard(padding: 14, cornerRadius: 16, showsShadow: false)
    }

    private func deleteList(_ list: PackingList) {
        modelContext.delete(list)
        try? modelContext.save()
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: true
        )
        HapticEngine.impact(.medium)
    }
}

// MARK: - Trip Packing Detail & Deduplicated Checklist

struct TripPackingDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(ClosetStoreManager.self) private var storeManager

    @Query(sort: \OutfitCombination.updatedAt, order: .reverse) private var allOutfits: [OutfitCombination]
    @Query(sort: \ClothingItem.createdAt, order: .reverse) private var allItems: [ClothingItem]

    @Bindable var packingList: PackingList

    @State private var newExtraTitle = ""
    @State private var showOutfitSelector = false
    @State private var shareChecklistText: String? = nil
    @FocusState private var isExtraFieldFocused: Bool

    private var deduplicated: PackingDeduplicationResult {
        WardrobeAnalyticsService.deduplicatedPackingItems(
            for: packingList,
            outfits: allOutfits,
            allItems: allItems
        )
    }

    private var selectedOutfits: [OutfitCombination] {
        let idSet = Set(packingList.outfitIDs)
        return allOutfits.filter { idSet.contains($0.id) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                progressHeroCard
                tripOutfitsCard
                deduplicatedGarmentsCard
                extraEssentialsCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(ThemeColors.bgPrimary.ignoresSafeArea())
        .navigationTitle(packingList.tripName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    shareChecklistText = buildShareChecklist()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel(L10n.tr("Share", locale: locale))
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(L10n.tr("Done", locale: locale)) {
                    isExtraFieldFocused = false
                }
                .fontWeight(.semibold)
            }
        }
        .sheet(isPresented: $showOutfitSelector) {
            TripOutfitSelectorSheet(
                allOutfits: allOutfits,
                selectedIDs: Set(packingList.outfitIDs)
            ) { chosenIDs in
                packingList.outfitIDs = chosenIDs
                try? modelContext.save()
                syncCloset()
            }
            .environment(\.locale, locale)
        }
        .sheet(isPresented: Binding(
            get: { shareChecklistText != nil },
            set: { if !$0 { shareChecklistText = nil } }
        )) {
            if let text = shareChecklistText {
                ActivityShareSheet(items: [text])
            }
        }
    }

    private var progressHeroCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    if !packingList.destination.isEmpty {
                        Label(packingList.destination, systemImage: "mappin.and.ellipse")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ThemeColors.accentPrimary)
                    }
                    Text("\(packingList.startDate.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale))) – \(packingList.endDate.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale)))")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }

                Spacer()

                Text(L10n.tr("%lld days", locale: locale, arguments: [Int64(packingList.tripDaysCount)]))
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(ThemeColors.accentPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(ThemeColors.accentTint))
            }

            ProgressView(value: deduplicated.progressFraction)
                .tint(deduplicated.progressFraction >= 1.0 && deduplicated.totalChecklistCount > 0 ? ThemeColors.statusClean : ThemeColors.accentPrimary)

            Text(
                L10n.tr(
                    "%lld of %lld packed",
                    locale: locale,
                    arguments: [Int64(deduplicated.totalPackedCount), Int64(deduplicated.totalChecklistCount)]
                )
            )
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(ThemeColors.textSecondary)
        }
        .closetCard(padding: 16, cornerRadius: 18)
    }

    private var tripOutfitsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.tr("Select Outfits for This Trip", locale: locale))
                    .font(ClosetTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Button(L10n.tr("Edit", locale: locale)) {
                    HapticEngine.selection()
                    showOutfitSelector = true
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(ThemeColors.accentPrimary)
            }

            if selectedOutfits.isEmpty {
                Text(L10n.tr("Select outfits for an upcoming trip and ClosetCraft automatically deduplicates every garment into a clean checklist.", locale: locale))
                    .font(.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
            } else {
                FlowLayout(spacing: 8) {
                    ForEach(selectedOutfits) { outfit in
                        HStack(spacing: 5) {
                            Image(systemName: outfit.occasion.symbolName)
                                .font(.caption2)
                            Text(outfit.name)
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(ThemeColors.accentPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(ThemeColors.accentTint))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .closetCard(padding: 15, cornerRadius: 16, showsShadow: false)
    }

    private var deduplicatedGarmentsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.tr("Deduplicated Garments", locale: locale))
                    .font(ClosetTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Text(L10n.tr("%lld items", locale: locale, arguments: [Int64(deduplicated.entries.count)]))
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            if deduplicated.entries.isEmpty {
                Text(L10n.tr("No Outfits Yet", locale: locale))
                    .font(.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
            } else {
                VStack(spacing: 10) {
                    ForEach(deduplicated.entries) { entry in
                        Button {
                            HapticEngine.selection()
                            packingList.togglePacked(itemID: entry.item.id)
                            try? modelContext.save()
                            syncCloset()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: entry.isPacked ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(entry.isPacked ? ThemeColors.statusClean : ThemeColors.textTertiary)

                                GarmentImageView(
                                    item: entry.item,
                                    preferThumbnail: true,
                                    contentMode: .fit,
                                    cornerRadius: 10,
                                    showsStageBackground: true
                                )
                                .frame(width: 44, height: 44)
                                .opacity(entry.isPacked ? 0.55 : 1.0)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.item.name)
                                        .font(.subheadline.weight(.semibold))
                                        .strikethrough(entry.isPacked)
                                        .foregroundStyle(entry.isPacked ? ThemeColors.textTertiary : ThemeColors.textPrimary)
                                        .lineLimit(1)

                                    HStack(spacing: 6) {
                                        Text(entry.item.category.localizedTitle(locale: locale))
                                            .font(.caption)
                                            .foregroundStyle(ThemeColors.textSecondary)
                                        if entry.outfitUsageCount > 1 {
                                            Text(L10n.tr("Used in %lld outfits", locale: locale, arguments: [Int64(entry.outfitUsageCount)]))
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(ThemeColors.statusClean)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Capsule().fill(ThemeColors.statusCleanBg))
                                        }
                                    }
                                }

                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .closetCard(padding: 15, cornerRadius: 18)
    }

    private var extraEssentialsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.tr("Extra Travel Essentials", locale: locale))
                .font(ClosetTypography.cardTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            ForEach(packingList.extraChecklistItems) { extra in
                HStack(spacing: 10) {
                    Button {
                        HapticEngine.selection()
                        packingList.toggleExtraItem(id: extra.id)
                        try? modelContext.save()
                        syncCloset()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: extra.isPacked ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(extra.isPacked ? ThemeColors.statusClean : ThemeColors.textTertiary)
                            Text(extra.title)
                                .font(.subheadline)
                                .strikethrough(extra.isPacked)
                                .foregroundStyle(extra.isPacked ? ThemeColors.textTertiary : ThemeColors.textPrimary)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        HapticEngine.selection()
                        packingList.removeExtraItem(id: extra.id)
                        try? modelContext.save()
                        syncCloset()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(ThemeColors.textTertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.tr("Remove %@", locale: locale, arguments: [extra.title]))
                }
            }

            HStack(spacing: 8) {
                TextField(
                    L10n.tr("Add travel item (e.g. Passport, Charger)", locale: locale),
                    text: $newExtraTitle
                )
                .focused($isExtraFieldFocused)
                .submitLabel(.done)
                .onSubmit { addExtraEssential() }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(ThemeColors.bgSubtle)
                )

                Button(L10n.tr("Add", locale: locale)) {
                    addExtraEssential()
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(newExtraTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              ? ThemeColors.textTertiary.opacity(0.4)
                              : ThemeColors.accentPrimary)
                )
                .disabled(newExtraTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .closetCard(padding: 15, cornerRadius: 18)
    }

    private func addExtraEssential() {
        let trimmed = newExtraTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        packingList.addExtraItem(title: trimmed)
        try? modelContext.save()
        syncCloset()
        newExtraTitle = ""
        HapticEngine.selection()
    }

    private func syncCloset() {
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: true
        )
    }

    private func buildShareChecklist() -> String {
        var lines: [String] = ["\(packingList.tripName)"]
        if !packingList.destination.isEmpty {
            lines.append(packingList.destination)
        }
        lines.append("")
        for entry in deduplicated.entries {
            let mark = entry.isPacked ? "[x]" : "[ ]"
            lines.append("\(mark) \(entry.item.name)")
        }
        for extra in packingList.extraChecklistItems {
            let mark = extra.isPacked ? "[x]" : "[ ]"
            lines.append("\(mark) \(extra.title)")
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Create Packing List Sheet

private struct CreatePackingListSheet: View {
    private enum Field: Hashable {
        case tripName
        case destination
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    let allOutfits: [OutfitCombination]
    let onCreate: (PackingList) -> Void

    @State private var tripName = ""
    @State private var destination = ""
    @State private var startDate = Date()
    @State private var endDate = Date().addingTimeInterval(3 * 86_400)
    @State private var selectedOutfitIDs: Set<UUID> = []
    @FocusState private var focusedField: Field?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L10n.tr("Trip Name", locale: locale), text: $tripName)
                        .focused($focusedField, equals: .tripName)
                    TextField(L10n.tr("Destination", locale: locale), text: $destination)
                        .focused($focusedField, equals: .destination)
                    DatePicker(L10n.tr("Start Date", locale: locale), selection: $startDate, displayedComponents: [.date])
                    DatePicker(L10n.tr("End Date", locale: locale), selection: $endDate, in: startDate..., displayedComponents: [.date])
                }

                Section(L10n.tr("Select Outfits for This Trip", locale: locale)) {
                    if allOutfits.isEmpty {
                        Text(L10n.tr("No Outfits Yet", locale: locale))
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    } else {
                        ForEach(allOutfits) { outfit in
                            let isSelected = selectedOutfitIDs.contains(outfit.id)
                            Button {
                                HapticEngine.selection()
                                if isSelected {
                                    selectedOutfitIDs.remove(outfit.id)
                                } else {
                                    selectedOutfitIDs.insert(outfit.id)
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(outfit.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(ThemeColors.textPrimary)
                                        Text(L10n.tr("%lld items", locale: locale, arguments: [Int64(outfit.itemIDs.count)]))
                                            .font(.caption)
                                            .foregroundStyle(ThemeColors.textSecondary)
                                    }
                                    Spacer()
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(isSelected ? ThemeColors.accentPrimary : ThemeColors.textTertiary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(L10n.tr("New Packing List", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) {
                        let created = PackingList(
                            tripName: tripName.trimmingCharacters(in: .whitespacesAndNewlines),
                            destination: destination.trimmingCharacters(in: .whitespacesAndNewlines),
                            startDate: startDate,
                            endDate: max(startDate, endDate),
                            outfitIDs: Array(selectedOutfitIDs),
                            extraChecklistItems: [
                                PackingExtraItem(title: L10n.tr("Passport & Travel Documents", locale: locale)),
                                PackingExtraItem(title: L10n.tr("USB-C Charger & Adapter", locale: locale))
                            ]
                        )
                        onCreate(created)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(tripName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L10n.tr("Done", locale: locale)) {
                        focusedField = nil
                    }
                    .fontWeight(.semibold)
                }
            }
            .onChange(of: startDate) { _, newStart in
                if endDate < newStart {
                    endDate = newStart
                }
            }
        }
    }
}

private struct TripOutfitSelectorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    let allOutfits: [OutfitCombination]
    @State private var selectedIDs: Set<UUID>
    let onApply: ([UUID]) -> Void

    init(allOutfits: [OutfitCombination], selectedIDs: Set<UUID>, onApply: @escaping ([UUID]) -> Void) {
        self.allOutfits = allOutfits
        self._selectedIDs = State(initialValue: selectedIDs)
        self.onApply = onApply
    }

    var body: some View {
        NavigationStack {
            List(allOutfits) { outfit in
                let isSelected = selectedIDs.contains(outfit.id)
                Button {
                    HapticEngine.selection()
                    if isSelected {
                        selectedIDs.remove(outfit.id)
                    } else {
                        selectedIDs.insert(outfit.id)
                    }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(outfit.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text(L10n.tr("%lld items", locale: locale, arguments: [Int64(outfit.itemIDs.count)]))
                                .font(.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Spacer()
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(isSelected ? ThemeColors.accentPrimary : ThemeColors.textTertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .navigationTitle(L10n.tr("Select Outfits for This Trip", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Apply", locale: locale)) {
                        let ordered = allOutfits.map(\.id).filter { selectedIDs.contains($0) }
                        onApply(ordered)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}
