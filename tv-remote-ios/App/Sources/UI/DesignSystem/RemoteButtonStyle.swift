import SwiftUI

public struct RemoteTactileButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let cornerRadius: CGFloat
    private let fillColor: Color

    public init(cornerRadius: CGFloat = 18, fillColor: Color = ThemeColors.remoteKeySurface) {
        self.cornerRadius = cornerRadius
        self.fillColor = fillColor
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(configuration.isPressed ? ThemeColors.remoteKeyPressed : fillColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
            )
            .scaleEffect(reduceMotion ? 1.0 : (configuration.isPressed ? 0.94 : 1.0))
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

public struct RemoteCircleButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let fillColor: Color

    public init(fillColor: Color = ThemeColors.remoteKeySurface) {
        self.fillColor = fillColor
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                Circle()
                    .fill(configuration.isPressed ? ThemeColors.remoteKeyPressed : fillColor)
            )
            .overlay(
                Circle()
                    .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
            )
            .scaleEffect(reduceMotion ? 1.0 : (configuration.isPressed ? 0.93 : 1.0))
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
