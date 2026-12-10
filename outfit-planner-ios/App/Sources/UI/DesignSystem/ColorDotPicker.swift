import SwiftUI

/// Interactive 16-swatch wardrobe color dot picker supporting both required selection (Garment Form)
/// and optional filter selection (Closet Grid).
struct ColorDotPicker: View {
    @Environment(\.locale) private var locale

    @Binding var selectedColor: WardrobeColor
    var showsLabel: Bool = true

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 8)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if showsLabel {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color(hex: selectedColor.hex))
                        .frame(width: 14, height: 14)
                        .overlay(
                            Circle()
                                .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                        )
                    Text(selectedColor.localizedTitle(locale: locale))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                }
            }

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(WardrobeColor.allCases) { color in
                    let isSelected = color == selectedColor
                    Button {
                        HapticEngine.selection()
                        selectedColor = color
                    } label: {
                        ZStack {
                            Circle()
                                .fill(Color(hex: color.hex))
                                .frame(width: 30, height: 30)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            isLightSwatch(color)
                                                ? ThemeColors.textPrimary.opacity(0.22)
                                                : Color.white.opacity(0.16),
                                            lineWidth: 1
                                        )
                                )

                            if isSelected {
                                Circle()
                                    .strokeBorder(ThemeColors.accentPrimary, lineWidth: 2.5)
                                    .frame(width: 38, height: 38)
                            }
                        }
                        .frame(width: 40, height: 40)
                        .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(color.localizedTitle(locale: locale))
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
        }
    }

    private func isLightSwatch(_ color: WardrobeColor) -> Bool {
        let rgb = color.rgb
        let luminance = 0.299 * rgb.r + 0.587 * rgb.g + 0.114 * rgb.b
        return luminance > 0.72
    }
}

/// Horizontal scrollable optional color filter dots for the Closet Grid.
struct ColorFilterStrip: View {
    @Environment(\.locale) private var locale

    @Binding var selectedColor: WardrobeColor?
    let availableColors: [WardrobeColor]

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                Button {
                    HapticEngine.selection()
                    selectedColor = nil
                } label: {
                    Text(L10n.tr("All", locale: locale))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(selectedColor == nil ? .white : ThemeColors.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Capsule(style: .continuous)
                                .fill(selectedColor == nil ? ThemeColors.accentPrimary : ThemeColors.bgSubtle)
                        )
                }
                .buttonStyle(.plain)

                ForEach(availableColors) { color in
                    let isSelected = selectedColor == color
                    Button {
                        HapticEngine.selection()
                        selectedColor = isSelected ? nil : color
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Color(hex: color.hex))
                                .frame(width: 14, height: 14)
                                .overlay(
                                    Circle()
                                        .strokeBorder(ThemeColors.textPrimary.opacity(0.20), lineWidth: 0.8)
                                )
                            Text(color.localizedTitle(locale: locale))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(isSelected ? ThemeColors.accentPrimary : ThemeColors.textSecondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? ThemeColors.accentTint : ThemeColors.bgSubtle)
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(isSelected ? ThemeColors.accentPrimary : Color.clear, lineWidth: 1.2)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}
