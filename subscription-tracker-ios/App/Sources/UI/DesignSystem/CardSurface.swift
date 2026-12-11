import SwiftUI

/// Calm elevated card surface with continuous corners and subtle 1pt hairline border.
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
                            ? Color.black.opacity(0.28)
                            : Color(hex: "#0F172A", alpha: 0.045),
                        radius: showsShadow ? 12 : 0,
                        x: 0,
                        y: showsShadow ? 4 : 0
                    )
            )
    }
}

/// Spring press scale button style for interactive cards and chips.
struct SubWardCardPressStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.98

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.82), value: configuration.isPressed)
    }
}

/// Primary prominent pill CTA button style safe for long translations (+35%).
struct SubWardPrimaryButtonStyle: ButtonStyle {
    var backgroundColor: Color = ThemeColors.brandPrimary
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
struct SubWardSecondaryButtonStyle: ButtonStyle {
    var tint: Color = ThemeColors.brandPrimary
    var background: Color = ThemeColors.brandTint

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
                            .strokeBorder(tint.opacity(0.18), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1.0)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.84), value: configuration.isPressed)
    }
}

/// Frosted bottom chrome bar for sheets and sticky actions.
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

/// Centers primary content within a readable max width on iPad (regular horizontal size class).
struct AdaptiveReadableWidthModifier: ViewModifier {
    var maxWidth: CGFloat = 720

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    func body(content: Content) -> some View {
        if horizontalSizeClass == .regular {
            content
                .frame(maxWidth: maxWidth)
                .frame(maxWidth: .infinity)
        } else {
            content
        }
    }
}

extension View {
    func subWardCard(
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

    func adaptiveReadableWidth(maxWidth: CGFloat = 720) -> some View {
        modifier(AdaptiveReadableWidthModifier(maxWidth: maxWidth))
    }
}
