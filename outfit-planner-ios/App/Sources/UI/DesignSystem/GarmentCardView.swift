import SwiftUI
import UIKit

/// In-memory cache over `ClosetImageStorage.shared` so scrolling the 2-column closet grid
/// and dragging layers on the outfit canvas stay smooth at 60fps.
@MainActor
final class GarmentImageMemoryCache {
    static let shared = GarmentImageMemoryCache()

    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 160
    }

    func image(for filename: String?) -> UIImage? {
        guard let filename, !filename.isEmpty else { return nil }
        let key = filename as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard let loaded = ClosetImageStorage.shared.loadImage(named: filename) else {
            return nil
        }
        cache.setObject(loaded, forKey: key)
        return loaded
    }

    func invalidate(filename: String?) {
        guard let filename, !filename.isEmpty else { return }
        cache.removeObject(forKey: filename as NSString)
    }

    func clearAll() {
        cache.removeAllObjects()
    }
}

/// Safely renders a garment's local cutout PNG from `ClosetImageStorage`, falling back gracefully
/// to a warm color-tinted SF Symbol badge when no image file is available.
struct GarmentImageView: View {
    let filename: String?
    let fallbackFilename: String?
    let colorHex: String
    let symbolName: String
    var contentMode: ContentMode = .fit
    var cornerRadius: CGFloat = 12
    var showsStageBackground: Bool = true
    var accessibilityLabelText: String? = nil

    init(
        item: ClothingItem,
        preferThumbnail: Bool = true,
        contentMode: ContentMode = .fit,
        cornerRadius: CGFloat = 12,
        showsStageBackground: Bool = true,
        accessibilityLabelText: String? = nil
    ) {
        self.filename = preferThumbnail ? (item.thumbnailFilename ?? item.imageFilename) : (item.imageFilename ?? item.thumbnailFilename)
        self.fallbackFilename = preferThumbnail ? item.imageFilename : item.thumbnailFilename
        self.colorHex = item.colorHex
        self.symbolName = item.symbolName
        self.contentMode = contentMode
        self.cornerRadius = cornerRadius
        self.showsStageBackground = showsStageBackground
        self.accessibilityLabelText = accessibilityLabelText
    }

    init(
        filename: String?,
        fallbackFilename: String? = nil,
        colorHex: String,
        symbolName: String,
        contentMode: ContentMode = .fit,
        cornerRadius: CGFloat = 12,
        showsStageBackground: Bool = true,
        accessibilityLabelText: String? = nil
    ) {
        self.filename = filename
        self.fallbackFilename = fallbackFilename
        self.colorHex = colorHex
        self.symbolName = symbolName
        self.contentMode = contentMode
        self.cornerRadius = cornerRadius
        self.showsStageBackground = showsStageBackground
        self.accessibilityLabelText = accessibilityLabelText
    }

    private var loadedImage: UIImage? {
        GarmentImageMemoryCache.shared.image(for: filename)
            ?? GarmentImageMemoryCache.shared.image(for: fallbackFilename)
    }

    private var resolvedSymbol: String {
        if !symbolName.isEmpty, UIImage(systemName: symbolName) != nil {
            return symbolName
        }
        return "tshirt.fill"
    }

    var body: some View {
        ZStack {
            if showsStageBackground {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(ThemeColors.bgSubtle)
            }

            if let uiImage = loadedImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .padding(showsStageBackground ? 8 : 0)
                    .accessibilityLabel(accessibilityLabelText ?? "")
                    .accessibilityHidden(accessibilityLabelText == nil)
            } else {
                fallbackSilhouette
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var fallbackSilhouette: some View {
        let swatch = WardrobeColor.from(hex: colorHex)
        let rgb = swatch.rgb
        let luminance = 0.299 * rgb.r + 0.587 * rgb.g + 0.114 * rgb.b
        let iconColor: Color = luminance > 0.68 ? Color(hex: "#2B2825") : Color(hex: "#FAF8F5")

        return ZStack {
            RoundedRectangle(cornerRadius: max(10, cornerRadius), style: .continuous)
                .fill(Color(hex: colorHex))
                .overlay(
                    RoundedRectangle(cornerRadius: max(10, cornerRadius), style: .continuous)
                        .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                )
                .padding(showsStageBackground ? 14 : 4)

            Image(systemName: resolvedSymbol)
                .font(.title.weight(.medium))
                .foregroundStyle(iconColor)
        }
    }
}

/// Editorial 2-column garment tile for `ClosetGridView` with crisp cutout display,
/// quick laundry status toggle, wear badge, and cost-per-wear hint.
struct GarmentCardView: View {
    @Environment(\.locale) private var locale

    let item: ClothingItem
    let currencyCode: String
    let onToggleLaundry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ZStack(alignment: .topTrailing) {
                GarmentImageView(
                    item: item,
                    preferThumbnail: true,
                    contentMode: .fit,
                    cornerRadius: 14,
                    showsStageBackground: true
                )
                .frame(height: 148)
                .frame(maxWidth: .infinity)
                .opacity(item.isInLaundry ? 0.58 : 1.0)

                // Top overlay controls: Favorite dot + Quick Laundry toggle
                HStack(spacing: 6) {
                    if item.isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(ThemeColors.accentPrimary)
                            .padding(6)
                            .background(Circle().fill(ThemeColors.bgElevated.opacity(0.92)))
                    }

                    Spacer()

                    Button {
                        HapticEngine.selection()
                        onToggleLaundry()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: item.isInLaundry ? "washer.fill" : "checkmark.circle.fill")
                                .font(.caption2.weight(.bold))
                            if item.isInLaundry {
                                Text(L10n.tr("Laundry", locale: locale))
                                    .font(.caption2.weight(.bold))
                                    .lineLimit(1)
                            }
                        }
                        .foregroundStyle(item.isInLaundry ? ThemeColors.statusLaundry : ThemeColors.statusClean)
                        .padding(.horizontal, item.isInLaundry ? 7 : 6)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(item.isInLaundry ? ThemeColors.statusLaundryBg : ThemeColors.bgElevated.opacity(0.92))
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        item.isInLaundry
                            ? L10n.tr("Mark Clean", locale: locale)
                            : L10n.tr("Send to Laundry", locale: locale)
                    )
                }
                .padding(8)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.name)
                    .font(ClosetTypography.garmentTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Circle()
                        .fill(Color(hex: item.colorHex))
                        .frame(width: 9, height: 9)
                        .overlay(
                            Circle()
                                .strokeBorder(ThemeColors.textPrimary.opacity(0.18), lineWidth: 0.6)
                        )

                    Text(subtitleText)
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    Text(L10n.tr("%lld wears", locale: locale, arguments: [Int64(item.wearCount)]))
                        .font(ClosetTypography.microBadge)
                        .monospacedDigit()
                        .foregroundStyle(item.wearCount == 0 ? ThemeColors.statusUnworn : ThemeColors.textTertiary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if let cpw = item.costPerWear {
                        Text(CurrencyFormatting.format(cpw, currencyCode: item.currencyCode.isEmpty ? currencyCode : item.currencyCode, locale: locale))
                            .font(ClosetTypography.microBadge)
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.statusClean)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    } else if item.purchasePrice > 0 {
                        Text(CurrencyFormatting.format(item.purchasePrice, currencyCode: item.currencyCode.isEmpty ? currencyCode : item.currencyCode, locale: locale))
                            .font(ClosetTypography.microBadge)
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
                .padding(.top, 1)
            }
            .padding(.horizontal, 2)
        }
        .closetCard(padding: 10, cornerRadius: 18)
    }

    private var subtitleText: String {
        if !item.brand.isEmpty {
            return item.brand
        }
        if item.category == .accessories, let acc = item.accessoryType {
            return acc.localizedTitle(locale: locale)
        }
        return item.category.localizedTitle(locale: locale)
    }
}
