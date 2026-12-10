import SwiftUI

/// Editorial elevated card surface with continuous corners and subtle 1pt warm hairline border.
struct CardSurfaceModifier: ViewModifier {
    var padding: CGFloat = 16
    var cornerRadius: CGFloat = 16
    var fillColor: Color = ThemeColors.bgElevated
    var borderColor: Color = ThemeColors.hairlineBorder
    var showsShadow: Bool = true

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fillColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(borderColor, lineWidth: 1)
                    )
                    .shadow(
                        color: colorScheme == .dark
                            ? Color.black.opacity(0.30)
                            : Color(hex: "#1C1917", alpha: 0.05),
                        radius: showsShadow ? 12 : 0,
                        x: 0,
                        y: showsShadow ? 4 : 0
                    )
            )
    }
}

/// Tactile press scale button style for editorial garment cards and action chips.
struct ClosetCardPressStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.98

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.82), value: configuration.isPressed)
    }
}

/// Primary prominent pill CTA button style safe for EN & VI translations.
struct ClosetPrimaryButtonStyle: ButtonStyle {
    var backgroundColor: Color = ThemeColors.accentPrimary
    var foregroundColor: Color = .white

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.82)
            .foregroundStyle(foregroundColor)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 20)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isEnabled ? backgroundColor : ThemeColors.bgSubtle)
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : (isEnabled ? 1.0 : 0.6))
            .animation(.spring(response: 0.28, dampingFraction: 0.84), value: configuration.isPressed)
    }
}

/// Secondary subtle tinted CTA button style.
struct ClosetSecondaryButtonStyle: ButtonStyle {
    var tint: Color = ThemeColors.accentPrimary
    var background: Color = ThemeColors.accentTint

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.82)
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(background)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(tint.opacity(0.20), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1.0)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.84), value: configuration.isPressed)
    }
}

/// Frosted sticky bottom chrome bar for sheets and paywall footers.
struct GlassChromeBar<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            Divider()
                .overlay(ThemeColors.hairlineBorder)
            content
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 16)
        }
        .background(.ultraThinMaterial)
    }
}

/// Clean wrapping flow layout for custom garment tags, season chips, and occasion chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var totalWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && (currentX + size.width) > maxWidth {
                currentX = 0
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            totalWidth = max(totalWidth, currentX + size.width)
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: min(maxWidth, totalWidth), height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && (currentX + size.width) > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

extension View {
    func closetCard(
        padding: CGFloat = 16,
        cornerRadius: CGFloat = 16,
        fill: Color = ThemeColors.bgElevated,
        border: Color = ThemeColors.hairlineBorder,
        showsShadow: Bool = true
    ) -> some View {
        modifier(CardSurfaceModifier(
            padding: padding,
            cornerRadius: cornerRadius,
            fillColor: fill,
            borderColor: border,
            showsShadow: showsShadow
        ))
    }
}
