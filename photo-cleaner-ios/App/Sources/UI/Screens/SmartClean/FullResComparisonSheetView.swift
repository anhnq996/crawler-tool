import SwiftUI

public struct FullResComparisonSheetView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router
    @Environment(CleanerStoreManager.self) private var storeManager
    @Environment(PhotoLibraryScanner.self) private var scanner

    public let items: [PhotoAssetItem]
    public let bestShotID: String?

    @State private var primaryID: String
    @State private var secondaryID: String?
    @State private var isSideBySideMode = false
    @State private var zoomScale: CGFloat = 1.0
    @State private var lastZoomScale: CGFloat = 1.0

    public init(items: [PhotoAssetItem], initialItemID: String, bestShotID: String?) {
        self.items = items
        self.bestShotID = bestShotID
        _primaryID = State(initialValue: initialItemID)
        let fallbackSecond = items.first(where: { $0.id != initialItemID })?.id
        _secondaryID = State(initialValue: fallbackSecond)
    }

    private var primaryItem: PhotoAssetItem? {
        items.first(where: { $0.id == primaryID }) ?? items.first
    }

    private var secondaryItem: PhotoAssetItem? {
        guard let secondaryID else { return nil }
        return items.first(where: { $0.id == secondaryID })
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                VStack(spacing: 12) {
                    if items.count >= 2 {
                        modeToggleHeader
                    }

                    if isSideBySideMode, let left = primaryItem, let right = secondaryItem {
                        sideBySideComparison(left: left, right: right)
                    } else if let current = primaryItem {
                        singleFullView(item: current)
                    }

                    if items.count > 1 {
                        thumbnailStrip
                    }
                }
                .padding(.vertical, 12)
            }
            .navigationTitle(L10n.tr("Inspect Photos", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if zoomScale > 1.01 {
                        Button(L10n.tr("Reset Zoom", locale: locale)) {
                            if reduceMotion {
                                zoomScale = 1.0
                                lastZoomScale = 1.0
                            } else {
                                withAnimation(.spring()) {
                                    zoomScale = 1.0
                                    lastZoomScale = 1.0
                                }
                            }
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }

    private var modeToggleHeader: some View {
        HStack(spacing: 10) {
            Button {
                HapticEngine.impact(.light)
                isSideBySideMode = false
            } label: {
                Label(L10n.tr("Full View", locale: locale), systemImage: "photo")
                    .font(AppTypography.cardTitle)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        !isSideBySideMode ? ThemeColors.brandPrimary : ThemeColors.cardBackground,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                    .foregroundStyle(!isSideBySideMode ? .white : ThemeColors.textPrimary)
            }
            .buttonStyle(.plain)

            Button {
                HapticEngine.impact(.light)
                if storeManager.canUseFullResLoupe() {
                    if secondaryID == nil || secondaryID == primaryID {
                        secondaryID = items.first(where: { $0.id != primaryID })?.id
                    }
                    isSideBySideMode = true
                } else {
                    router.pendingPaywallAfterDetailDismiss = true
                    dismiss()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "rectangle.split.2x1.fill")
                        .accessibilityHidden(true)
                    Text(L10n.tr("Side-by-Side Loupe", locale: locale))
                    if !storeManager.canUseFullResLoupe() {
                        Image(systemName: "lock.fill")
                            .font(.caption2)
                            .accessibilityHidden(true)
                    }
                }
                .font(AppTypography.cardTitle)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(
                    isSideBySideMode ? ThemeColors.brandPrimary : ThemeColors.cardBackground,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .foregroundStyle(isSideBySideMode ? .white : ThemeColors.textPrimary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
    }

    private func singleFullView(item: PhotoAssetItem) -> some View {
        VStack(spacing: 12) {
            AssetThumbnailView(item: item, contentMode: .fit, fullResolution: true)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .scaleEffect(zoomScale)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .gesture(
                    MagnificationGesture()
                        .onChanged { value in
                            zoomScale = min(4.0, max(1.0, lastZoomScale * value))
                        }
                        .onEnded { _ in
                            lastZoomScale = zoomScale
                        }
                )
                .onTapGesture(count: 2) {
                    let applyZoom = {
                        if zoomScale > 1.2 {
                            zoomScale = 1.0
                            lastZoomScale = 1.0
                        } else {
                            zoomScale = 2.4
                            lastZoomScale = 2.4
                        }
                    }
                    if reduceMotion {
                        applyZoom()
                    } else {
                        withAnimation(.spring()) {
                            applyZoom()
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 16)

            metadataAndStageCard(for: item)
                .padding(.horizontal, 16)
        }
    }

    private func sideBySideComparison(left: PhotoAssetItem, right: PhotoAssetItem) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                loupePane(item: left, label: L10n.tr("Left", locale: locale))
                loupePane(item: right, label: L10n.tr("Right", locale: locale))
            }
            .padding(.horizontal, 16)
            .gesture(
                MagnificationGesture()
                    .onChanged { value in
                        zoomScale = min(4.0, max(1.0, lastZoomScale * value))
                    }
                    .onEnded { _ in
                        lastZoomScale = zoomScale
                    }
            )

            Text(L10n.tr("Pinch to zoom both photos together · Tap below to swap Right slot", locale: locale))
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
        }
    }

    private func loupePane(item: PhotoAssetItem, label: String) -> some View {
        let isStaged = scanner.isStaged(item.id)
        let isBest = item.id == bestShotID

        return VStack(spacing: 8) {
            ZStack(alignment: .topLeading) {
                AssetThumbnailView(item: item, contentMode: .fill, fullResolution: true)
                    .frame(maxWidth: .infinity)
                    .frame(height: 280)
                    .scaleEffect(zoomScale)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                HStack(spacing: 4) {
                    Text(label)
                        .font(AppTypography.badge)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(.black.opacity(0.65), in: Capsule())
                        .foregroundStyle(.white)

                    if isBest {
                        Text(L10n.tr("Best", locale: locale))
                            .font(AppTypography.badge)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(ThemeColors.keepEmerald, in: Capsule())
                            .foregroundStyle(.white)
                    }
                }
                .padding(8)
            }

            VStack(spacing: 2) {
                Text(item.formattedSize)
                    .font(AppTypography.monoMetric)
                Text(L10n.tr("Sharpness %lld%%", locale: locale, arguments: [Int(item.sharpnessScore.rounded())]))
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            Button {
                HapticEngine.impact(.light)
                scanner.toggleStage(assetID: item.id)
            } label: {
                Text(isStaged ? L10n.tr("Rescue", locale: locale) : L10n.tr("Stage", locale: locale))
                    .font(AppTypography.badge)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        isStaged ? ThemeColors.keepEmerald : ThemeColors.stageCoral,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
        }
    }

    private func metadataAndStageCard(for item: PhotoAssetItem) -> some View {
        let isStaged = scanner.isStaged(item.id)
        let isBest = item.id == bestShotID

        return CardSurface(padding: 14, cornerRadius: 18) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(item.title)
                            .font(AppTypography.cardTitle)
                            .lineLimit(1)
                        if isBest {
                            Text(L10n.tr("Best Shot", locale: locale))
                                .font(AppTypography.badge)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(ThemeColors.keepEmerald.opacity(0.16), in: Capsule())
                                .foregroundStyle(ThemeColors.keepEmerald)
                        }
                        if item.isFavorite {
                            Image(systemName: "heart.fill")
                                .font(.caption)
                                .foregroundStyle(ThemeColors.stageCoral)
                                .accessibilityHidden(true)
                        }
                    }

                    Text(
                        "\(item.formattedSize) · \(item.resolutionLabel) · "
                        + L10n.tr("Sharpness %lld%%", locale: locale, arguments: [Int(item.sharpnessScore.rounded())])
                    )
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                }

                Spacer()

                Button {
                    HapticEngine.impact(.medium)
                    scanner.toggleStage(assetID: item.id)
                } label: {
                    Label(
                        isStaged ? L10n.tr("Rescue", locale: locale) : L10n.tr("Stage", locale: locale),
                        systemImage: isStaged ? "arrow.uturn.backward" : "trash.fill"
                    )
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        isStaged ? ThemeColors.keepEmerald : ThemeColors.stageCoral,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var thumbnailStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(items) { item in
                    let isSelected = item.id == primaryID || (isSideBySideMode && item.id == secondaryID)
                    let isStaged = scanner.isStaged(item.id)

                    Button {
                        HapticEngine.impact(.light)
                        if isSideBySideMode {
                            if item.id != primaryID {
                                secondaryID = item.id
                            }
                        } else {
                            primaryID = item.id
                            zoomScale = 1.0
                            lastZoomScale = 1.0
                        }
                    } label: {
                        ZStack(alignment: .bottomTrailing) {
                            AssetThumbnailView(item: item, targetSize: CGSize(width: 120, height: 120))
                                .frame(width: 66, height: 66)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? ThemeColors.brandPrimary : Color.clear,
                                            lineWidth: 2.5
                                        )
                                )

                            if isStaged {
                                Image(systemName: "trash.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.stageCoral)
                                    .background(Circle().fill(.white))
                                    .padding(3)
                                    .accessibilityHidden(true)
                            } else if item.id == bestShotID {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.keepEmerald)
                                    .background(Circle().fill(.white))
                                    .padding(3)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.title)
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
            .padding(.horizontal, 16)
        }
    }
}
