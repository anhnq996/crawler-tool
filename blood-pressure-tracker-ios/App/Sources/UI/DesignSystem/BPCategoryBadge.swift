import SwiftUI

/// High-contrast AHA / ACC category badge pairing color, SF Symbol icon, and localized text
/// so classification is always accessible and never relies on color alone.
struct BPCategoryBadge: View {
    let category: BPCategory
    var compact: Bool = false

    @Environment(\.locale) private var locale

    private var labelText: String {
        let key = compact ? category.localizedShortTitleKey : category.localizedTitleKey
        return L10n.tr(key, locale: locale)
    }

    var body: some View {
        HStack(spacing: compact ? 4 : 6) {
            Image(systemName: category.sfSymbol)
                .font(compact ? .caption2.weight(.bold) : .caption.weight(.bold))
            Text(labelText)
                .font(compact ? .caption2.weight(.bold) : .caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .foregroundStyle(ThemeColors.foreground(for: category))
        .padding(.horizontal, compact ? 8 : 11)
        .padding(.vertical, compact ? 4 : 6)
        .background(
            Capsule(style: .continuous)
                .fill(ThemeColors.background(for: category))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(ThemeColors.foreground(for: category).opacity(0.24), lineWidth: 1)
                )
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.tr(category.localizedTitleKey, locale: locale))
    }
}

/// Secondary informational pill for readings below 90/60 mmHg.
struct LowBPBadge: View {
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.caption2.weight(.bold))
            Text(L10n.tr("Low BP Notice", locale: locale))
                .font(.caption2.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .foregroundStyle(ThemeColors.lowBP)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            Capsule(style: .continuous)
                .fill(ThemeColors.lowBPBg)
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(ThemeColors.lowBP.opacity(0.24), lineWidth: 1)
                )
        )
    }
}
