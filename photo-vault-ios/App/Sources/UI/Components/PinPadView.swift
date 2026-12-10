import SwiftUI

public struct PinPadView: View {
    @Environment(\.locale) private var locale

    @Binding public var pin: String
    public let expectedLength: Int
    public let title: String
    public let subtitle: String
    public let errorMessage: String?
    public let showBiometricButton: Bool
    public let biometricSymbolName: String
    public let biometricTitle: String
    public let isDisabled: Bool
    public let onBiometricTap: (() -> Void)?
    public let onComplete: (String) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 18), count: 3)

    public init(
        pin: Binding<String>,
        expectedLength: Int = 4,
        title: String,
        subtitle: String,
        errorMessage: String? = nil,
        showBiometricButton: Bool = false,
        biometricSymbolName: String = "faceid",
        biometricTitle: String = "",
        isDisabled: Bool = false,
        onBiometricTap: (() -> Void)? = nil,
        onComplete: @escaping (String) -> Void
    ) {
        self._pin = pin
        self.expectedLength = expectedLength
        self.title = title
        self.subtitle = subtitle
        self.errorMessage = errorMessage
        self.showBiometricButton = showBiometricButton
        self.biometricSymbolName = biometricSymbolName
        self.biometricTitle = biometricTitle
        self.isDisabled = isDisabled
        self.onBiometricTap = onBiometricTap
        self.onComplete = onComplete
    }

    public var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 8) {
                Text(title)
                    .font(AppTypography.screenTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                    .multilineTextAlignment(.center)

                Text(subtitle)
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
            }

            // PIN Dots
            HStack(spacing: 16) {
                ForEach(0..<expectedLength, id: \.self) { index in
                    let isFilled = index < pin.count
                    Circle()
                        .fill(isFilled ? ThemeColors.brandAccent : ThemeColors.elevatedSurface)
                        .frame(width: 16, height: 16)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    isFilled ? ThemeColors.brandPrimary : ThemeColors.subtleBorder,
                                    lineWidth: 1.5
                                )
                        )
                        .scaleEffect(isFilled ? 1.1 : 1.0)
                        .animation(.easeOut(duration: 0.12), value: pin.count)
                }
            }
            .padding(.vertical, 6)

            if let errorMessage, !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(AppTypography.captionBold)
                    .foregroundStyle(ThemeColors.crimsonAlert)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
            } else {
                Text(" ")
                    .font(AppTypography.captionBold)
                    .opacity(0)
            }

            // Numeric Keypad
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(1...9, id: \.self) { digit in
                    digitButton("\(digit)")
                }

                if showBiometricButton, let onBiometricTap {
                    Button {
                        HapticEngine.impact(.light)
                        onBiometricTap()
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: biometricSymbolName)
                                .font(.title2.weight(.semibold))
                            if !biometricTitle.isEmpty {
                                Text(biometricTitle)
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .lineLimit(1)
                            }
                        }
                        .foregroundStyle(ThemeColors.brandAccent)
                        .frame(width: 72, height: 72)
                        .background(ThemeColors.elevatedSurface.opacity(0.65), in: Circle())
                    }
                    .disabled(isDisabled)
                    .accessibilityLabel(L10n.tr("Unlock with Biometrics", locale: locale))
                } else {
                    Color.clear
                        .frame(width: 72, height: 72)
                }

                digitButton("0")

                Button {
                    HapticEngine.selection()
                    if !pin.isEmpty {
                        pin.removeLast()
                    }
                } label: {
                    Image(systemName: "delete.left.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                        .frame(width: 72, height: 72)
                }
                .disabled(isDisabled || pin.isEmpty)
                .accessibilityLabel(L10n.tr("Delete Digit", locale: locale))
            }
            .frame(maxWidth: 280)
        }
    }

    private func digitButton(_ digit: String) -> some View {
        Button {
            guard !isDisabled, pin.count < expectedLength else { return }
            HapticEngine.impact(.light)
            pin.append(digit)
            if pin.count == expectedLength {
                let completed = pin
                onComplete(completed)
            }
        } label: {
            Text(digit)
                .font(AppTypography.keypadDigit)
                .foregroundStyle(ThemeColors.textPrimary)
                .frame(width: 72, height: 72)
                .background(ThemeColors.cardBackground, in: Circle())
                .overlay(
                    Circle()
                        .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }
}
