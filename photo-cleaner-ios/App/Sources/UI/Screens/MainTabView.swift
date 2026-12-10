import SwiftData
import SwiftUI

public struct MainTabView: View {
    @Environment(AppRouter.self) private var router
    @Environment(PhotoLibraryScanner.self) private var scanner

    public init() {}

    public var body: some View {
        @Bindable var bindableRouter = router

        ZStack(alignment: .bottom) {
            TabView(selection: $bindableRouter.selectedTab) {
                StorageDashboardView()
                    .tabItem {
                        Label(L10n.tr("Dashboard"), systemImage: "chart.pie.fill")
                    }
                    .tag(AppRouter.Tab.dashboard)

                SmartCleanView()
                    .tabItem {
                        Label(L10n.tr("Smart Clean"), systemImage: "sparkles.rectangle.stack.fill")
                    }
                    .tag(AppRouter.Tab.clean)

                SwipeDeclutterView()
                    .tabItem {
                        Label(L10n.tr("Swipe"), systemImage: "hand.draw.fill")
                    }
                    .tag(AppRouter.Tab.swipe)

                SettingsView()
                    .tabItem {
                        Label(L10n.tr("Settings"), systemImage: "gearshape.fill")
                    }
                    .tag(AppRouter.Tab.settings)
            }

            if scanner.stagedCount > 0 && router.selectedTab != .settings {
                floatingReviewBinPill
                    .padding(.bottom, 60)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: scanner.stagedCount > 0)
        .sheet(isPresented: $bindableRouter.showReviewBin, onDismiss: {
            if router.pendingPaywallAfterReviewBinDismiss {
                router.pendingPaywallAfterReviewBinDismiss = false
                router.showPaywall = true
            }
        }) {
            ReviewBinSheetView()
        }
        .sheet(isPresented: $bindableRouter.showPaywall) {
            PaywallView()
        }
    }

    private var floatingReviewBinPill: some View {
        Button {
            HapticEngine.impact(.medium)
            router.showReviewBin = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "trash.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                Text(
                    L10n.tr(
                        "Review Bin · %d (%@)",
                        scanner.stagedCount,
                        ByteFormatting.formatCompactMB(scanner.stagedBytes)
                    )
                )
                .font(AppTypography.cardTitle)
                .foregroundStyle(.white)
                Image(systemName: "chevron.up")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(ThemeColors.stageCoral, in: Capsule())
            .shadow(color: ThemeColors.stageCoral.opacity(0.32), radius: 12, x: 0, y: 6)
        }
        .buttonStyle(.plain)
    }
}
