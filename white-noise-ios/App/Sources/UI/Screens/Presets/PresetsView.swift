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

                ScrollView {
                    VStack(spacing: 14) {
                        categoryChipsBar

                        if filteredMixes.isEmpty {
                            emptyStateCard
                        } else {
                            ForEach(filteredMixes) { mix in
                                presetCard(mix)
                            }
                        }
                    }
                    .padding(16)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L10n.tr("Soundscape Presets", locale: locale))
            .searchable(text: $searchText, prompt: L10n.tr("Search presets or sounds", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        HapticEngine.impact(.light)
                        router.showSaveMixSheet = true
                    } label: {
                        Label(L10n.tr("Save Mix", locale: locale), systemImage: "plus")
                    }
                }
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

                    Button {
                        HapticEngine.selection()
                        mix.isFavorite.toggle()
                        try? modelContext.save()
                        HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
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
                                "%lld layers · %lld min",
                                locale: locale,
                                arguments: [Int64(mix.layerCount), Int64(mix.defaultTimerMinutes)]
                            )
                        )
                        .font(AppTypography.badge)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 8) {
                        if !mix.isBuiltInPreset {
                            Button(role: .destructive) {
                                HapticEngine.impact(.light)
                                if audioEngine.activeMixID == mix.id {
                                    audioEngine.activeMixID = nil
                                }
                                modelContext.delete(mix)
                                try? modelContext.save()
                                HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.statusDanger)
                                    .frame(width: 32, height: 32)
                                    .background(ThemeColors.statusDanger.opacity(0.12), in: Circle())
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L10n.tr("Delete %@", locale: locale, arguments: [mix.title]))
                        }

                        Button {
                            HapticEngine.impact(.medium)
                            if audioEngine.loadMix(mix, startPlayback: true) {
                                try? modelContext.save()
                                HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                                router.selectedTab = .mixer
                            } else {
                                router.presentPaywallSafely()
                            }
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
