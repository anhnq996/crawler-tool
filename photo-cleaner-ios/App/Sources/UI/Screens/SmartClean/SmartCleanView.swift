import SwiftUI

private struct InspectedSelection: Identifiable {
    let id: String
    let items: [PhotoAssetItem]
    let initialItemID: String
    let bestShotID: String?
}

public struct SmartCleanView: View {
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CleanerStoreManager.self) private var storeManager
    @Environment(PhotoLibraryScanner.self) private var scanner

    @State private var inspectedSelection: InspectedSelection? = nil
    @State private var compressionItem: PhotoAssetItem? = nil
    @State private var screenshotAgeFilter: ScreenshotAgeFilter = .all

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    categoryPickerBar
                    contentForSelectedCategory
                }
            }
            .navigationTitle(L10n.tr("Smart Clean"))
            .sheet(item: $inspectedSelection, onDismiss: {
                if router.pendingPaywallAfterDetailDismiss {
                    router.pendingPaywallAfterDetailDismiss = false
                    router.showPaywall = true
                }
            }) { selection in
                FullResComparisonSheetView(
                    items: selection.items,
                    initialItemID: selection.initialItemID,
                    bestShotID: selection.bestShotID
                )
            }
            .sheet(item: $compressionItem, onDismiss: {
                if router.pendingPaywallAfterDetailDismiss {
                    router.pendingPaywallAfterDetailDismiss = false
                    router.showPaywall = true
                }
            }) { item in
                VideoCompressionSheetView(item: item)
            }
        }
    }

    private var categoryPickerBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CleanerCategory.allCases) { category in
                    let isSelected = router.selectedCleanCategory == category
                    let count = scanner.count(for: category)
                    let accent = ThemeColors.color(for: category)

                    Button {
                        HapticEngine.impact(.light)
                        router.selectedCleanCategory = category
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: category.sfSymbol)
                                .font(.caption)
                            Text(category.localizedTitle)
                                .font(AppTypography.cardTitle)
                            if count > 0 {
                                Text("\(count)")
                                    .font(AppTypography.badge)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        isSelected ? Color.white.opacity(0.24) : accent.opacity(0.16),
                                        in: Capsule()
                                    )
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(
                            isSelected ? accent : ThemeColors.cardBackground,
                            in: Capsule()
                        )
                        .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                        .overlay(
                            Capsule()
                                .strokeBorder(isSelected ? Color.clear : ThemeColors.subtleBorder, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    @ViewBuilder
    private var contentForSelectedCategory: some View {
        switch router.selectedCleanCategory {
        case .exactDuplicates:
            clustersListView(clusters: scanner.exactClusters, category: .exactDuplicates)
        case .similarBursts:
            clustersListView(clusters: scanner.similarClusters, category: .similarBursts)
        case .blurryPhotos:
            blurryGridView
        case .screenshots:
            screenshotsGridView
        case .largeVideos:
            largeVideosListView
        }
    }

    private func clustersListView(clusters: [PhotoCluster], category: CleanerCategory) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                if clusters.isEmpty {
                    emptyStateCard(
                        icon: "checkmark.seal.fill",
                        title: L10n.tr("No %@ Found", category.localizedLongTitle),
                        subtitle: L10n.tr("Your library looks clean in this category. Try rescanning or adjusting sensitivity in Settings.")
                    )
                } else {
                    autoMarkBanner(clusters: clusters, category: category)

                    ForEach(clusters) { cluster in
                        clusterCard(cluster)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, scanner.stagedCount > 0 ? 84 : 24)
        }
    }

    private func autoMarkBanner(clusters: [PhotoCluster], category: CleanerCategory) -> some View {
        let totalExtra = clusters.reduce(0) { $0 + max(0, $1.items.count - 1) }
        let totalBytes = clusters.reduce(Int64(0)) { $0 + $1.reclaimableBytesIfKeepBest }

        return CardSurface(padding: 14, cornerRadius: 18) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("%d clusters · %d redundant", clusters.count, totalExtra))
                        .font(AppTypography.cardTitle)
                    Text(L10n.tr("Potential savings: %@", ByteFormatting.formatCompactMB(totalBytes)))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.keepEmerald)
                }
                Spacer()
                Button {
                    HapticEngine.impact(.medium)
                    if storeManager.canAutoMarkAllClusters() {
                        _ = scanner.autoMarkAllClusters(
                            category: category,
                            protectFavorites: preferences.protectFavorites
                        )
                        HapticEngine.success()
                    } else {
                        router.showPaywall = true
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: storeManager.canAutoMarkAllClusters() ? "wand.and.stars" : "lock.fill")
                            .font(.caption)
                        Text(L10n.tr("Auto-Mark All"))
                            .font(AppTypography.cardTitle)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(ThemeColors.brandPrimary, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func clusterCard(_ cluster: PhotoCluster) -> some View {
        CardSurface(padding: 14, cornerRadius: 20) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("%d Photos · Save %@", cluster.items.count, ByteFormatting.formatCompactMB(cluster.reclaimableBytesIfKeepBest)))
                            .font(AppTypography.cardTitle)
                        Text(L10n.tr("Tap any photo for full-res inspection"))
                            .font(.caption2)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()

                    Menu {
                        Button {
                            HapticEngine.impact(.light)
                            scanner.stageKeepBest(cluster: cluster, protectFavorites: preferences.protectFavorites)
                        } label: {
                            Label(L10n.tr("Keep Best & Stage Rest"), systemImage: "checkmark.shield")
                        }

                        Button(role: .destructive) {
                            HapticEngine.impact(.medium)
                            scanner.stageAll(cluster: cluster)
                        } label: {
                            Label(L10n.tr("Stage All Versions"), systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(cluster.items) { item in
                            clusterPhotoTile(item: item, cluster: cluster)
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        HapticEngine.impact(.light)
                        scanner.stageKeepBest(cluster: cluster, protectFavorites: preferences.protectFavorites)
                    } label: {
                        Label(L10n.tr("Keep Best"), systemImage: "checkmark.shield.fill")
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.keepEmerald)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(ThemeColors.keepEmerald.opacity(0.12), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        HapticEngine.impact(.medium)
                        scanner.stageAll(cluster: cluster)
                    } label: {
                        Label(L10n.tr("Stage All"), systemImage: "trash")
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.stageCoral)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(ThemeColors.stageCoral.opacity(0.12), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func clusterPhotoTile(item: PhotoAssetItem, cluster: PhotoCluster) -> some View {
        let isBest = item.id == cluster.bestShotID
        let isStaged = scanner.isStaged(item.id)

        return VStack(spacing: 6) {
            Button {
                inspectedSelection = InspectedSelection(
                    id: item.id,
                    items: cluster.items,
                    initialItemID: item.id,
                    bestShotID: cluster.bestShotID
                )
            } label: {
                ZStack(alignment: .topLeading) {
                    AssetThumbnailView(item: item, targetSize: CGSize(width: 300, height: 300))
                        .frame(width: 152, height: 176)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(
                                    isStaged ? ThemeColors.stageCoral : (isBest ? ThemeColors.keepEmerald : Color.clear),
                                    lineWidth: isStaged || isBest ? 2.5 : 0
                                )
                        )

                    HStack(spacing: 4) {
                        if isBest {
                            Label(L10n.tr("Best"), systemImage: "sparkles")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(ThemeColors.keepEmerald, in: Capsule())
                                .foregroundStyle(.white)
                        }
                        if item.isFavorite {
                            Image(systemName: "heart.fill")
                                .font(.caption2)
                                .padding(4)
                                .background(.black.opacity(0.55), in: Circle())
                                .foregroundStyle(ThemeColors.stageCoral)
                        }
                    }
                    .padding(7)

                    VStack {
                        Spacer()
                        HStack {
                            Text(item.formattedSize)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(.black.opacity(0.62), in: Capsule())
                                .foregroundStyle(.white)
                            Spacer()
                        }
                        .padding(7)
                    }
                }
            }
            .buttonStyle(.plain)

            Button {
                HapticEngine.impact(.light)
                scanner.toggleStage(assetID: item.id)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: isStaged ? "trash.fill" : "checkmark.circle.fill")
                    Text(isStaged ? L10n.tr("Staged") : L10n.tr("Keep"))
                }
                .font(AppTypography.badge)
                .foregroundStyle(isStaged ? .white : ThemeColors.keepEmerald)
                .frame(width: 152)
                .padding(.vertical, 7)
                .background(
                    isStaged ? ThemeColors.stageCoral : ThemeColors.keepEmerald.opacity(0.14),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var blurryGridView: some View {
        ScrollView {
            VStack(spacing: 14) {
                if scanner.blurryPhotos.isEmpty {
                    emptyStateCard(
                        icon: "camera.aperture",
                        title: L10n.tr("No Blurry Photos Detected"),
                        subtitle: L10n.tr("All scanned photos passed the sharpness threshold.")
                    )
                } else {
                    let bytes = scanner.blurryPhotos.reduce(Int64(0)) { $0 + $1.fileSizeBytes }
                    CardSurface(padding: 14, cornerRadius: 18) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.tr("%d Blurry Shots", scanner.blurryPhotos.count))
                                    .font(AppTypography.cardTitle)
                                Text(L10n.tr("Save %@", ByteFormatting.formatCompactMB(bytes)))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.warningAmber)
                            }
                            Spacer()
                            Button {
                                HapticEngine.impact(.medium)
                                scanner.stage(assetIDs: Set(scanner.blurryPhotos.map(\.id)))
                            } label: {
                                Text(L10n.tr("Stage All"))
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(ThemeColors.stageCoral, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    photoGrid(items: scanner.blurryPhotos, showSharpness: true)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, scanner.stagedCount > 0 ? 84 : 24)
        }
    }

    private var filteredScreenshots: [PhotoAssetItem] {
        let now = Date()
        return scanner.screenshots.filter { item in
            switch screenshotAgeFilter {
            case .all:
                return true
            case .olderThan30Days:
                return now.timeIntervalSince(item.creationDate) >= 30 * 86_400
            case .olderThan90Days:
                return now.timeIntervalSince(item.creationDate) >= 90 * 86_400
            }
        }
    }

    private var screenshotsGridView: some View {
        ScrollView {
            VStack(spacing: 14) {
                Picker(L10n.tr("Screenshot Age"), selection: $screenshotAgeFilter) {
                    ForEach(ScreenshotAgeFilter.allCases) { filter in
                        Text(filter.localizedTitle).tag(filter)
                    }
                }
                .pickerStyle(.segmented)

                let list = filteredScreenshots
                if list.isEmpty {
                    emptyStateCard(
                        icon: "iphone",
                        title: L10n.tr("No Screenshots Match Filter"),
                        subtitle: L10n.tr("Switch the age filter above or rescan your library.")
                    )
                } else {
                    let bytes = list.reduce(Int64(0)) { $0 + $1.fileSizeBytes }
                    CardSurface(padding: 14, cornerRadius: 18) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.tr("%d Screenshots", list.count))
                                    .font(AppTypography.cardTitle)
                                Text(L10n.tr("Save %@", ByteFormatting.formatCompactMB(bytes)))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.skyBlue)
                            }
                            Spacer()
                            Button {
                                HapticEngine.impact(.medium)
                                scanner.stage(assetIDs: Set(list.map(\.id)))
                            } label: {
                                Text(L10n.tr("Stage Filtered"))
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(ThemeColors.stageCoral, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    photoGrid(items: list, showSharpness: false)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, scanner.stagedCount > 0 ? 84 : 24)
        }
    }

    private func photoGrid(items: [PhotoAssetItem], showSharpness: Bool) -> some View {
        let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        return LazyVGrid(columns: columns, spacing: 12) {
            ForEach(items) { item in
                let isStaged = scanner.isStaged(item.id)
                CardSurface(padding: 8, cornerRadius: 16, borderColor: isStaged ? ThemeColors.stageCoral : nil) {
                    VStack(spacing: 8) {
                        Button {
                            inspectedSelection = InspectedSelection(
                                id: item.id,
                                items: items,
                                initialItemID: item.id,
                                bestShotID: nil
                            )
                        } label: {
                            ZStack(alignment: .topTrailing) {
                                AssetThumbnailView(item: item, targetSize: CGSize(width: 280, height: 280))
                                    .frame(height: 150)
                                    .frame(maxWidth: .infinity)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                Text(item.formattedSize)
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(.black.opacity(0.65), in: Capsule())
                                    .foregroundStyle(.white)
                                    .padding(6)
                            }
                        }
                        .buttonStyle(.plain)

                        HStack {
                            Text(
                                showSharpness
                                    ? L10n.tr("Sharp %d%%", Int(item.sharpnessScore.rounded()))
                                    : item.creationDate.formatted(date: .abbreviated, time: .omitted)
                            )
                            .font(.caption2)
                            .foregroundStyle(ThemeColors.textSecondary)
                            Spacer()
                        }

                        Button {
                            HapticEngine.impact(.light)
                            scanner.toggleStage(assetID: item.id)
                        } label: {
                            Text(isStaged ? L10n.tr("Staged") : L10n.tr("Stage"))
                                .font(AppTypography.badge)
                                .foregroundStyle(isStaged ? .white : ThemeColors.stageCoral)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    isStaged ? ThemeColors.stageCoral : ThemeColors.stageCoral.opacity(0.14),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var largeVideosListView: some View {
        ScrollView {
            VStack(spacing: 12) {
                if scanner.largeVideos.isEmpty {
                    emptyStateCard(
                        icon: "video.fill",
                        title: L10n.tr("No Large Videos (≥ 20 MB)"),
                        subtitle: L10n.tr("No oversized videos were found during your last scan.")
                    )
                } else {
                    ForEach(scanner.largeVideos) { item in
                        let isStaged = scanner.isStaged(item.id)
                        CardSurface(padding: 12, cornerRadius: 18, borderColor: isStaged ? ThemeColors.stageCoral : nil) {
                            HStack(spacing: 12) {
                                ZStack(alignment: .bottomTrailing) {
                                    AssetThumbnailView(item: item, targetSize: CGSize(width: 180, height: 180))
                                        .frame(width: 92, height: 92)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                    Text(item.formattedDuration)
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(.black.opacity(0.72), in: Capsule())
                                        .foregroundStyle(.white)
                                        .padding(5)
                                }

                                VStack(alignment: .leading, spacing: 6) {
                                    Text(item.title)
                                        .font(AppTypography.cardTitle)
                                        .lineLimit(1)

                                    HStack(spacing: 8) {
                                        Text(item.formattedSize)
                                            .font(AppTypography.monoMetric)
                                            .foregroundStyle(ThemeColors.stageCoral)
                                        Text(item.resolutionLabel)
                                            .font(.caption2)
                                            .foregroundStyle(ThemeColors.textSecondary)
                                    }

                                    HStack(spacing: 8) {
                                        Button {
                                            HapticEngine.impact(.light)
                                            if storeManager.canCompressVideos() {
                                                compressionItem = item
                                            } else {
                                                router.showPaywall = true
                                            }
                                        } label: {
                                            HStack(spacing: 4) {
                                                if !storeManager.canCompressVideos() {
                                                    Image(systemName: "lock.fill")
                                                }
                                                Text(L10n.tr("Compress"))
                                            }
                                            .font(AppTypography.badge)
                                            .foregroundStyle(ThemeColors.brandPrimary)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                                        }
                                        .buttonStyle(.plain)

                                        Button {
                                            HapticEngine.impact(.light)
                                            scanner.toggleStage(assetID: item.id)
                                        } label: {
                                            Text(isStaged ? L10n.tr("Staged") : L10n.tr("Stage"))
                                                .font(AppTypography.badge)
                                                .foregroundStyle(isStaged ? .white : ThemeColors.stageCoral)
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 6)
                                                .background(
                                                    isStaged ? ThemeColors.stageCoral : ThemeColors.stageCoral.opacity(0.14),
                                                    in: Capsule()
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, scanner.stagedCount > 0 ? 84 : 24)
        }
    }

    private func emptyStateCard(icon: String, title: String, subtitle: String) -> some View {
        CardSurface(padding: 24, cornerRadius: 20) {
            VStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 36))
                    .foregroundStyle(ThemeColors.keepEmerald)
                Text(title)
                    .font(AppTypography.sectionHeader)
                    .multilineTextAlignment(.center)
                Text(subtitle)
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
