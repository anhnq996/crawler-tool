import SwiftData
import SwiftUI

public struct PresetsView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppRouter.self) private var router
    @Environment(HDStoreManager.self) private var storeManager
    @Environment(SleepAudioEngine.self) private var audioEngine

    @Query(sort: \SavedSoundMix.createdAt, order: .reverse)
    private var mixes: [SavedSoundMix]

    @State private var selectedCategory: PresetCategory? = nil
    @State private var searchText: String = ""
    @State private var mixPendingDelete: SavedSoundMix? = nil

    public init() {}

    private var filteredMixes: [SavedSoundMix] {
        let byCategory = mixes.filter { mix in
            guard let selectedCategory else { return true }
            return mix.category == selectedCategory
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = query.isEmpty
            ? byCategory
            : byCategory.filter {
                $0.title.lowercased().contains(query)
                    || $0.subtitle.lowercased().contains(query)
                    || $0.layerSummaryText(locale: locale).lowercased().contains(query)
            }

        return filtered.sorted { lhs, rhs in
            if lhs.isFavorite != rhs.isFavorite {
                return lhs.isFavorite && !rhs.isFavorite
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                List {
                    categoryChipsBar
                        .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 8, trailing: 16))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)

                    if filteredMixes.isEmpty {
                        emptyStateCard
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 16, trailing: 16))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    } else {
                        ForEach(filteredMixes) { mix in
                            presetCard(mix)
                                .listRowInsets(EdgeInsets(top: 7, leading: 16, bottom: 7, trailing: 16))
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    if !mix.isBuiltInPreset {
                                        Button(role: .destructive) {
                                            HapticEngine.impact(.light)
                                            mixPendingDelete = mix
                                        } label: {
                                            Label(L10n.tr("Delete", locale: locale), systemImage: "trash.fill")
                                        }
                                    }

                                    Button {
                                        HapticEngine.impact(.light)
                                        router.presentEditMixSheet(mix)
                                    } label: {
                                        Label(L10n.tr("Edit", locale: locale), systemImage: "pencil")
                                    }
                                    .tint(ThemeColors.brandPrimary)
                                }
                                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                    Button {
                                        toggleFavorite(mix)
                                    } label: {
                                        Label(
                                            mix.isFavorite
                                                ? L10n.tr("Unfavorite", locale: locale)
                                                : L10n.tr("Favorite", locale: locale),
                                            systemImage: mix.isFavorite ? "star.slash.fill" : "star.fill"
                                        )
                                    }
                                    .tint(ThemeColors.statusWarning)
                                }
                                .contextMenu {
                                    Button {
                                        playMix(mix)
                                    } label: {
                                        Label(L10n.tr("Play Mix", locale: locale), systemImage: "play.fill")
                                    }

                                    Button {
                                        HapticEngine.impact(.light)
                                        router.presentEditMixSheet(mix)
                                    } label: {
                                        Label(L10n.tr("Edit Mix", locale: locale), systemImage: "pencil")
                                    }

                                    Button {
                                        toggleFavorite(mix)
                                    } label: {
                                        Label(
                                            mix.isFavorite
                                                ? L10n.tr("Unfavorite", locale: locale)
                                                : L10n.tr("Favorite", locale: locale),
                                            systemImage: mix.isFavorite ? "star.slash" : "star.fill"
                                        )
                                    }

                                    Button {
                                        HapticEngine.impact(.light)
                                        router.presentDuplicateMixSheet(mix)
                                    } label: {
                                        Label(L10n.tr("Duplicate", locale: locale), systemImage: "doc.on.doc")
                                    }

                                    if !mix.isBuiltInPreset {
                                        Divider()
                                        Button(role: .destructive) {
                                            HapticEngine.impact(.light)
                                            mixPendingDelete = mix
                                        } label: {
                                            Label(L10n.tr("Delete Mix", locale: locale), systemImage: "trash")
                                        }
                                    }
                                }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L10n.tr("Soundscape Presets", locale: locale))
            .searchable(text: $searchText, prompt: L10n.tr("Search presets or sounds", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        HapticEngine.impact(.light)
                        router.presentNewMixSheet()
                    } label: {
                        Label(L10n.tr("New Mix", locale: locale), systemImage: "plus")
                    }
                }
            }
            .confirmationDialog(
                mixPendingDelete.map { L10n.tr("Delete \"%@\"?", locale: locale, arguments: [$0.title]) } ?? "",
                isPresented: Binding(
                    get: { mixPendingDelete != nil },
                    set: { if !$0 { mixPendingDelete = nil } }
                ),
                titleVisibility: .visible,
                presenting: mixPendingDelete
            ) { targetMix in
                Button(L10n.tr("Delete Mix", locale: locale), role: .destructive) {
                    deleteMix(targetMix)
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {
                    mixPendingDelete = nil
                }
            } message: { _ in
                Text(L10n.tr("This custom mix will be permanently removed.", locale: locale))
            }
        }
    }

    private var categoryChipsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: L10n.tr("All", locale: locale), category: nil)
                ForEach(PresetCategory.allCases) { category in
                    filterChip(title: category.localizedTitle(locale: locale), category: category)
                }
            }
        }
    }

    @MainActor
    private func filterChip(title: String, category: PresetCategory?) -> some View {
        let isSelected = selectedCategory == category
        return Button {
            HapticEngine.selection()
            selectedCategory = category
        } label: {
            HStack(spacing: 5) {
                if let category {
                    Image(systemName: category.sfSymbol)
                        .font(.caption2.weight(.bold))
                }
                Text(title)
                    .font(AppTypography.captionBold)
                if let category, category.isProCategory && !storeManager.isPro {
                    Image(systemName: "lock.fill")
                        .font(.caption2)
                }
            }
            .foregroundStyle(isSelected ? .white : ThemeColors.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isSelected ? ThemeColors.brandPrimary : ThemeColors.elevatedSurface, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    @MainActor
    private func presetCard(_ mix: SavedSoundMix) -> some View {
        let isAllowed = storeManager.canUsePreset(
            category: mix.category,
            layerCount: mix.layerCount,
            isProOnly: mix.isProOnly,
            sounds: mix.layers.map(\.soundType)
        )
        let isCurrentlyLoaded = audioEngine.activeMixID == mix.id && audioEngine.isPlaying
        let accent = ThemeColors.color(for: mix.primarySound)
        let readableAccent = ThemeColors.readableColor(for: mix.primarySound)
        let timerLabel: String = mix.defaultTimerMinutes == 0
            ? L10n.tr("All Night", locale: locale)
            : L10n.tr("%lld min", locale: locale, arguments: [Int64(mix.defaultTimerMinutes)])

        return CardSurface(
            padding: 15,
            cornerRadius: 18,
            borderColor: isCurrentlyLoaded ? accent : nil
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(accent.opacity(0.16))
                            .frame(width: 44, height: 44)
                        Image(systemName: mix.primarySound.sfSymbol)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(accent)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(mix.title)
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(ThemeColors.textPrimary)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)

                            if !isAllowed {
                                ProBadgePill()
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                        }

                        Text(mix.layerSummaryText(locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(readableAccent)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 4) {
                        Button {
                            toggleFavorite(mix)
                        } label: {
                            Image(systemName: mix.isFavorite ? "star.fill" : "star")
                                .foregroundStyle(mix.isFavorite ? ThemeColors.statusWarning : ThemeColors.textSecondary)
                                .frame(width: 32, height: 32)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            mix.isFavorite
                                ? L10n.tr("Remove from favorites", locale: locale)
                                : L10n.tr("Add to favorites", locale: locale)
                        )

                        Menu {
                            Button {
                                HapticEngine.impact(.light)
                                router.presentEditMixSheet(mix)
                            } label: {
                                Label(L10n.tr("Edit Mix", locale: locale), systemImage: "pencil")
                            }

                            Button {
                                HapticEngine.impact(.light)
                                router.presentDuplicateMixSheet(mix)
                            } label: {
                                Label(L10n.tr("Duplicate", locale: locale), systemImage: "doc.on.doc")
                            }

                            if !mix.isBuiltInPreset {
                                Divider()
                                Button(role: .destructive) {
                                    HapticEngine.impact(.light)
                                    mixPendingDelete = mix
                                } label: {
                                    Label(L10n.tr("Delete Mix", locale: locale), systemImage: "trash")
                                }
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ThemeColors.textSecondary)
                                .frame(width: 32, height: 32)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel(L10n.tr("More actions", locale: locale))
                    }
                }

                if !mix.subtitle.isEmpty {
                    Text(mix.subtitle)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(2)
                }

                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(mix.category.localizedTitle(locale: locale), systemImage: mix.category.sfSymbol)
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(ThemeColors.elevatedSurface, in: Capsule())

                        Text(
                            L10n.tr(
                                "%lld layers · %@",
                                locale: locale,
                                arguments: [Int64(mix.layerCount), timerLabel]
                            )
                        )
                        .font(AppTypography.badge)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 8) {
                        Button {
                            HapticEngine.impact(.light)
                            router.presentEditMixSheet(mix)
                        } label: {
                            Image(systemName: "pencil")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ThemeColors.textSecondary)
                                .frame(width: 32, height: 32)
                                .background(ThemeColors.elevatedSurface, in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L10n.tr("Edit Mix", locale: locale))

                        Button {
                            playMix(mix)
                        } label: {
                            Label(
                                isCurrentlyLoaded ? L10n.tr("Playing", locale: locale) : L10n.tr("Play Mix", locale: locale),
                                systemImage: isCurrentlyLoaded ? "waveform" : (isAllowed ? "play.fill" : "lock.fill")
                            )
                            .font(AppTypography.captionBold)
                            .foregroundStyle(isAllowed ? .white : ThemeColors.textPrimary)
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                isCurrentlyLoaded
                                    ? ThemeColors.statusActiveButton
                                    : (isAllowed ? ThemeColors.brandPrimary : ThemeColors.elevatedSurface),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(isAllowed ? .clear : ThemeColors.subtleBorder, lineWidth: 1)
                            )
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
        }
    }

    @MainActor
    private func playMix(_ mix: SavedSoundMix) {
        HapticEngine.impact(.medium)
        if audioEngine.loadMix(mix, startPlayback: true) {
            try? modelContext.save()
            HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
            router.selectedTab = .mixer
        } else {
            router.presentPaywallSafely()
        }
    }

    @MainActor
    private func toggleFavorite(_ mix: SavedSoundMix) {
        HapticEngine.selection()
        mix.isFavorite.toggle()
        try? modelContext.save()
        HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
    }

    @MainActor
    private func deleteMix(_ mix: SavedSoundMix) {
        HapticEngine.impact(.light)
        if audioEngine.activeMixID == mix.id {
            audioEngine.activeMixID = nil
        }
        modelContext.delete(mix)
        try? modelContext.save()
        mixPendingDelete = nil
        HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
    }

    private var emptyStateCard: some View {
        CardSurface(padding: 24, cornerRadius: 20) {
            VStack(spacing: 10) {
                Image(systemName: "moon.zzz")
                    .font(.largeTitle)
                    .foregroundStyle(ThemeColors.brandTint)
                Text(L10n.tr("No Matching Presets", locale: locale))
                    .font(AppTypography.sectionHeader)
                Text(L10n.tr("Try another category filter or save your current mixer layers as a custom preset.", locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
