import SwiftUI

/// Calm elevated clinical card surface with continuous corners and subtle 1pt hairline border.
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
                        radius: showsShadow ? 10 : 0,
                        x: 0,
                        y: showsShadow ? 4 : 0
                    )
            )
    }
}

/// Gentle spring press feedback for tappable clinical cards and chips.
struct PulseCardPressStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.98

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.82), value: configuration.isPressed)
    }
}

/// Primary prominent CTA button with >= 48pt vertical height and multi-line support for Vietnamese copy.
struct PulsePrimaryButtonStyle: ButtonStyle {
    var backgroundColor: Color = ThemeColors.brandPrimary
    var foregroundColor: Color = .white

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.84)
            .foregroundStyle(foregroundColor)
            .frame(maxWidth: .infinity, minHeight: 24)
            .padding(.horizontal, 20)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isEnabled ? backgroundColor : ThemeColors.bgSubtle)
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : (isEnabled ? 1.0 : 0.58))
            .animation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.84), value: configuration.isPressed)
    }
}

/// Secondary subtle tinted CTA button style.
struct PulseSecondaryButtonStyle: ButtonStyle {
    var tint: Color = ThemeColors.brandPrimary
    var background: Color = ThemeColors.brandTint

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.84)
            .foregroundStyle(isEnabled ? tint : ThemeColors.textTertiary)
            .frame(maxWidth: .infinity, minHeight: 22)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(isEnabled ? background : ThemeColors.bgSubtle)
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(tint.opacity(isEnabled ? 0.20 : 0.08), lineWidth: 1)
                    )
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1.0)
            .opacity(configuration.isPressed ? 0.86 : 1.0)
            .animation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.84), value: configuration.isPressed)
    }
}

/// Frosted sticky footer chrome bar for modal sheets (Log Reading, Paywall, Onboarding).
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

extension View {
    func pulseCard(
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
