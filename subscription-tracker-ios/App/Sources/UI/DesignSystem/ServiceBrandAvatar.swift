import SwiftUI
import UIKit

/// Guideline 5.2.1 compliant brand avatar: continuous rounded squircle with curated brand
/// hex gradient and crisp SF Symbol or 1-2 letter monogram. Zero copyrighted 3rd-party logos.
struct ServiceBrandAvatar: View {
    let brandColorHex: String
    let iconSymbol: String
    let monogram: String
    var size: CGFloat = 44
    var preferMonogram: Bool = false

    private var cornerRadius: CGFloat {
        max(8, size * 0.27)
    }

    private var baseColor: Color {
        Color(hex: brandColorHex)
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            baseColor.opacity(0.92),
                            baseColor
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                )

            if !preferMonogram && !iconSymbol.isEmpty && UIImage(systemName: iconSymbol) != nil {
                Image(systemName: iconSymbol)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: Color.black.opacity(0.15), radius: 2, y: 1)
            } else {
                Text(monogram.prefix(2).uppercased())
                    .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
