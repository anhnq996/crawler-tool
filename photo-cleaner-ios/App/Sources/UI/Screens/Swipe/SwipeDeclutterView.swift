import SwiftUI

public struct SwipeDeclutterView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router
    @Environment(PhotoLibraryScanner.self) private var scanner

    @State private var selectedFilter: SwipeDeckFilter = .all
    @State private var selectedMonth: String = "all"
    @State private var dragOffset: CGSize = .zero
    @State private var isAnimatingSwipe: Bool = false
    @State private var inspectedItem: PhotoAssetItem? = nil

    public init() {}

    private var availableMonths: [String] {
        let keys = Set(scanner.allAssets.filter { !$0.isVideo }.map(\.monthKey))
        return keys.sorted(by: >)
    }

    private var deckItems: [PhotoAssetItem] {
        let duplicateOrSimilarIDs = Set(
            scanner.exactClusters.flatMap { $0.items.map(\.id) }
            + scanner.similarClusters.flatMap { $0.items.map(\.id) }
        )
        let blurryIDs = Set(scanner.blurryPhotos.map(\.id))

        return scanner.allAssets.filter { item in
            guard !item.isVideo else { return false }
            guard !scanner.stagedAssetIDs.contains(item.id) else { return false }
            guard !scanner.keptSwipeIDs.contains(item.id) else { return false }

            if selectedMonth != "all" && item.monthKey != selectedMonth {
                return false
            }

            switch selectedFilter {
            case .all:
                return true
            case .duplicatesAndSimilar:
                return duplicateOrSimilarIDs.contains(item.id)
            case .blurry:
                return blurryIDs.contains(item.id)
            case .screenshots:
                return item.isScreenshot
            }
        }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                VStack(spacing: 12) {
                    filterBar
                    liveCounterStrip

                    if let topCard = deckItems.first {
                        cardStackArea(topCard: topCard, nextCard: deckItems.dropFirst().first)
                        actionButtons(for: topCard)
                    } else {
                        finishedDeckState
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, scanner.stagedCount > 0 ? 78 : 16)
            }
            .navigationTitle(L10n.tr("Swipe Declutter", locale: locale))
            .sheet(item: $inspectedItem) { item in
                SwipeCardInfoSheet(item: item)
            }
        }
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach(SwipeDeckFilter.allCases) { filter in
                    Button {
                        selectedFilter = filter
                    } label: {
                        HStack {
                            Text(filter.localizedTitle(locale: locale))
                            if selectedFilter == filter {
                                Image(systemName: "checkmark")
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "line.3.horizontal.decrease.circle.fill")
                        .accessibilityHidden(true)
                    Text(selectedFilter.localizedTitle(locale: locale))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                        .accessibilityHidden(true)
                }
                .font(AppTypography.cardTitle)
                .foregroundStyle(ThemeColors.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(ThemeColors.cardBackground, in: Capsule())
                .overlay(Capsule().strokeBorder(ThemeColors.subtleBorder, lineWidth: 1))
            }

            Menu {
                Button {
                    selectedMonth = "all"
                } label: {
                    HStack {
                        Text(L10n.tr("All Months", locale: locale))
                        if selectedMonth == "all" {
                            Image(systemName: "checkmark")
                                .accessibilityHidden(true)
                        }
                    }
                }
                ForEach(availableMonths, id: \.self) { month in
                    Button {
                        selectedMonth = month
                    } label: {
                        HStack {
                            Text(month)
                            if selectedMonth == month {
                                Image(systemName: "checkmark")
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .accessibilityHidden(true)
                    Text(selectedMonth == "all" ? L10n.tr("All Months", locale: locale) : selectedMonth)
                        .lineLimit(1)
                }
                .font(AppTypography.cardTitle)
                .foregroundStyle(ThemeColors.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(ThemeColors.cardBackground, in: Capsule())
                .overlay(Capsule().strokeBorder(ThemeColors.subtleBorder, lineWidth: 1))
            }

            Spacer()

            Text(L10n.tr("%lld left", locale: locale, arguments: [deckItems.count]))
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
        }
    }

    private var liveCounterStrip: some View {
        HStack {
            Label(
                L10n.tr(
                    "%lld staged (%@)",
                    locale: locale,
                    arguments: [scanner.stagedCount, ByteFormatting.formatCompactMB(scanner.stagedBytes)]
                ),
                systemImage: "trash.circle.fill"
            )
            .font(AppTypography.caption)
            .foregroundStyle(scanner.stagedCount > 0 ? ThemeColors.stageCoral : ThemeColors.textSecondary)

            Spacer()

            Text(L10n.tr("Swipe ← Stage · → Keep", locale: locale))
                .font(.caption2)
                .foregroundStyle(ThemeColors.textSecondary)
        }
        .padding(.horizontal, 4)
    }

    private func cardStackArea(topCard: PhotoAssetItem, nextCard: PhotoAssetItem?) -> some View {
        ZStack {
            if let nextCard {
                swipeCardView(item: nextCard, isInteractive: false)
                    .scaleEffect(0.95)
                    .offset(y: 10)
                    .opacity(0.65)
            }

            swipeCardView(item: topCard, isInteractive: true)
                .id(topCard.id)
                .offset(x: dragOffset.width, y: dragOffset.height * 0.22)
                .rotationEffect(.degrees(reduceMotion ? 0 : Double(dragOffset.width) / 22.0))
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            dragOffset = value.translation
                        }
                        .onEnded { value in
                            handleDragEnd(translation: value.translation, item: topCard)
                        }
                )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(!isAnimatingSwipe)
    }

    private func swipeCardView(item: PhotoAssetItem, isInteractive: Bool) -> some View {
        let keepAlpha = isInteractive ? min(1.0, max(0.0, dragOffset.width / 110.0)) : 0.0
        let stageAlpha = isInteractive ? min(1.0, max(0.0, -dragOffset.width / 110.0)) : 0.0

        return ZStack(alignment: .bottomLeading) {
            AssetThumbnailView(item: item, contentMode: .fill, fullResolution: true)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(ThemeColors.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            // Subtle bottom gradient for readable photo metadata
            LinearGradient(
                colors: [.clear, .black.opacity(0.72)],
                startPoint: .center,
                endPoint: .bottom
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            // KEEP stamp
            if keepAlpha > 0.05 {
                VStack {
                    HStack {
                        Text(L10n.tr("KEEP", locale: locale))
                            .font(.system(.title2, design: .rounded).weight(.heavy))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .foregroundStyle(ThemeColors.keepEmerald)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(ThemeColors.keepEmerald, lineWidth: 3)
                            )
                            .rotationEffect(.degrees(-12))
                            .opacity(keepAlpha)
                        Spacer()
                    }
                    Spacer()
                }
                .padding(22)
            }

            // STAGE stamp
            if stageAlpha > 0.05 {
                VStack {
                    HStack {
                        Spacer()
                        Text(L10n.tr("STAGE", locale: locale))
                            .font(.system(.title2, design: .rounded).weight(.heavy))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .foregroundStyle(ThemeColors.stageCoral)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(ThemeColors.stageCoral, lineWidth: 3)
                            )
                            .rotationEffect(.degrees(12))
                            .opacity(stageAlpha)
                    }
                    Spacer()
                }
                .padding(22)
            }

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(item.title)
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if item.isFavorite {
                            Image(systemName: "heart.fill")
                                .foregroundStyle(ThemeColors.stageCoral)
                                .accessibilityHidden(true)
                        }
                    }

                    let formattedDate = item.creationDate.formatted(
                        Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale)
                    )
                    Text("\(item.formattedSize) · \(item.resolutionLabel) · \(formattedDate)")
                        .font(AppTypography.caption)
                        .foregroundStyle(.white.opacity(0.85))
                }

                Spacer()

                Button {
                    HapticEngine.impact(.light)
                    inspectedItem = item
                } label: {
                    Image(systemName: "info.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.tr("Photo Details", locale: locale))
            }
            .padding(18)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.14), radius: 14, x: 0, y: 6)
        .onTapGesture {
            if isInteractive {
                inspectedItem = item
            }
        }
    }

    private func actionButtons(for topCard: PhotoAssetItem) -> some View {
        HStack(spacing: 22) {
            Button {
                commitSwipe(item: topCard, stageForDeletion: true)
            } label: {
                Image(systemName: "trash.fill")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 62, height: 62)
                    .background(ThemeColors.stageCoral, in: Circle())
                    .shadow(color: ThemeColors.stageCoral.opacity(0.28), radius: 8, y: 4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.tr("Stage to Review Bin", locale: locale))

            Button {
                HapticEngine.impact(.light)
                _ = scanner.undoLastSwipe()
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(scanner.swipeUndoStack.isEmpty ? ThemeColors.textSecondary.opacity(0.4) : ThemeColors.textPrimary)
                    .frame(width: 48, height: 48)
                    .background(ThemeColors.cardBackground, in: Circle())
                    .overlay(Circle().strokeBorder(ThemeColors.subtleBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(scanner.swipeUndoStack.isEmpty)
            .accessibilityLabel(L10n.tr("Undo Last Swipe", locale: locale))

            Button {
                commitSwipe(item: topCard, stageForDeletion: false)
            } label: {
                Image(systemName: "checkmark")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 62, height: 62)
                    .background(ThemeColors.keepEmerald, in: Circle())
                    .shadow(color: ThemeColors.keepEmerald.opacity(0.28), radius: 8, y: 4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.tr("Keep Photo", locale: locale))
        }
        .padding(.vertical, 6)
        .disabled(isAnimatingSwipe)
    }

    private var finishedDeckState: some View {
        CardSurface(padding: 24, cornerRadius: 24) {
            VStack(spacing: 14) {
                Image(systemName: "sparkles")
                    .font(.largeTitle)
                    .foregroundStyle(ThemeColors.keepEmerald)
                    .accessibilityHidden(true)

                Text(L10n.tr("Deck Complete", locale: locale))
                    .font(AppTypography.screenTitle)

                Text(
                    scanner.stagedCount > 0
                        ? L10n.tr(
                            "You staged %lld item(s) (%@) safely in your Review Bin.",
                            locale: locale,
                            arguments: [scanner.stagedCount, ByteFormatting.formatCompactMB(scanner.stagedBytes)]
                        )
                        : L10n.tr("No remaining photos match this filter.", locale: locale)
                )
                .font(AppTypography.body)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)

                if scanner.stagedCount > 0 {
                    Button {
                        router.showReviewBin = true
                    } label: {
                        Text(L10n.tr("Open Safe Review Bin", locale: locale))
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(ThemeColors.stageCoral, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                if !scanner.keptSwipeIDs.isEmpty {
                    Button(L10n.tr("Review Kept Photos Again", locale: locale)) {
                        scanner.resetSwipeDeckDecisions()
                    }
                    .font(AppTypography.cardTitle)
                    .buttonStyle(.bordered)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxHeight: .infinity)
    }

    private func handleDragEnd(translation: CGSize, item: PhotoAssetItem) {
        guard !isAnimatingSwipe else { return }
        if translation.width > 90 {
            commitSwipe(item: item, stageForDeletion: false)
        } else if translation.width < -90 {
            commitSwipe(item: item, stageForDeletion: true)
        } else if reduceMotion {
            dragOffset = .zero
        } else {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                dragOffset = .zero
            }
        }
    }

    private func commitSwipe(item: PhotoAssetItem, stageForDeletion: Bool) {
        guard !isAnimatingSwipe else { return }
        HapticEngine.impact(stageForDeletion ? .medium : .light)
        if reduceMotion {
            dragOffset = .zero
            scanner.recordSwipeDecision(assetID: item.id, stageForDeletion: stageForDeletion)
            return
        }
        isAnimatingSwipe = true
        withAnimation(.easeOut(duration: 0.18)) {
            dragOffset = CGSize(width: stageForDeletion ? -420 : 420, height: 20)
        }
        Task { @MainActor in
            defer { isAnimatingSwipe = false }
            try? await Task.sleep(for: .milliseconds(160))
            dragOffset = .zero
            scanner.recordSwipeDecision(assetID: item.id, stageForDeletion: stageForDeletion)
        }
    }
}

private struct SwipeCardInfoSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(PhotoLibraryScanner.self) private var scanner

    let item: PhotoAssetItem

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    AssetThumbnailView(item: item, contentMode: .fit, fullResolution: true)
                        .frame(maxHeight: 340)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                    CardSurface(padding: 16, cornerRadius: 18) {
                        VStack(alignment: .leading, spacing: 10) {
                            infoRow(L10n.tr("File Name", locale: locale), item.title)
                            Divider()
                            infoRow(L10n.tr("Size", locale: locale), item.formattedSize)
                            Divider()
                            infoRow(L10n.tr("Resolution", locale: locale), item.resolutionLabel)
                            Divider()
                            infoRow(L10n.tr("Sharpness", locale: locale), "\(Int(item.sharpnessScore.rounded()))%")
                            Divider()
                            infoRow(
                                L10n.tr("Captured", locale: locale),
                                item.creationDate.formatted(
                                    Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale)
                                )
                            )
                        }
                    }

                    Button {
                        HapticEngine.impact(.medium)
                        scanner.toggleStage(assetID: item.id)
                        dismiss()
                    } label: {
                        let isStaged = scanner.isStaged(item.id)
                        Label(
                            isStaged ? L10n.tr("Rescue from Review Bin", locale: locale) : L10n.tr("Stage to Review Bin", locale: locale),
                            systemImage: isStaged ? "arrow.uturn.backward" : "trash.fill"
                        )
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            isStaged ? ThemeColors.keepEmerald : ThemeColors.stageCoral,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(20)
            }
            .navigationTitle(L10n.tr("Photo Details", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
            Spacer()
            Text(value)
                .font(AppTypography.cardTitle)
        }
    }
}
