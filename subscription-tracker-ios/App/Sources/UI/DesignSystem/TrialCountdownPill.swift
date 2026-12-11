import SwiftUI

/// Compact semantic urgency countdown badge for trials and upcoming renewals.
struct TrialCountdownPill: View {
    let urgency: UrgencyLevel
    let isTrial: Bool
    let daysRemaining: Int
    let hoursRemaining: Int
    var compact: Bool = false

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPulsing = false

    private var foreground: Color {
        ThemeColors.foreground(for: urgency)
    }

    private var background: Color {
        ThemeColors.background(for: urgency)
    }

    private var labelText: String {
        if hoursRemaining <= 0 {
            return isTrial
                ? L10n.tr("Cancel today", locale: locale)
                : L10n.tr("Due today", locale: locale)
        } else if hoursRemaining < 24 {
            return L10n.tr("%lldh left", locale: locale, arguments: [Int64(hoursRemaining)])
        } else if daysRemaining == 1 {
            return L10n.tr("1d left", locale: locale)
        } else {
            return L10n.tr("%lldd left", locale: locale, arguments: [Int64(daysRemaining)])
        }
    }

    var body: some View {
        HStack(spacing: compact ? 4 : 5) {
            if urgency == .critical {
                Circle()
                    .fill(foreground)
                    .frame(width: 6, height: 6)
                    .opacity(isPulsing ? 0.35 : 1.0)
                    .onAppear {
                        guard !reduceMotion else { return }
                        withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: true)) {
                            isPulsing = true
                        }
                    }
            } else {
                Image(systemName: isTrial ? "clock.badge.exclamationmark" : "calendar")
                    .font(.system(size: compact ? 9 : 10, weight: .semibold))
            }

            Text(labelText)
                .font(SubWardTypography.microBadge)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, compact ? 7 : 9)
        .padding(.vertical, compact ? 3.5 : 4.5)
        .background(
            Capsule(style: .continuous)
                .fill(background)
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(foreground.opacity(0.22), lineWidth: 0.75)
                )
        )
        .fixedSize(horizontal: true, vertical: false)
    }
}
