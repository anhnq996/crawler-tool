import SwiftUI

public struct RemoteTactileButtonStyle: ButtonStyle {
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
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

public struct RemoteCircleButtonStyle: ButtonStyle {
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
            .scaleEffect(configuration.isPressed ? 0.93 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
