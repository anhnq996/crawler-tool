import SwiftData
import SwiftUI

public struct MainTabView: View {
    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router
    @Environment(DMStoreManager.self) private var storeManager

    public init() {}

    public var body: some View {
        @Bindable var bindableRouter = router

        TabView(selection: $bindableRouter.selectedTab) {
            LiveMeterView()
                .tabItem {
                    Label(L10n.tr("Live Meter", locale: locale), systemImage: "gauge.with.dots.needle.67percent")
                }
                .tag(AppRouter.Tab.meter)

            RoomMonitorView()
                .tabItem {
                    Label(L10n.tr("Monitor", locale: locale), systemImage: "waveform.path.ecg")
                }
                .tag(AppRouter.Tab.monitor)

            SessionHistoryView()
                .tabItem {
                    Label(L10n.tr("History", locale: locale), systemImage: "clock.arrow.circlepath")
                }
                .tag(AppRouter.Tab.history)

            SettingsView()
                .tabItem {
                    Label(L10n.tr("Settings", locale: locale), systemImage: "gearshape.fill")
                }
                .tag(AppRouter.Tab.settings)
        }
        .sheet(isPresented: $bindableRouter.showSaveSessionSheet, onDismiss: {
            if router.pendingPaywallAfterSheetDismiss {
                router.pendingPaywallAfterSheetDismiss = false
                router.showPaywall = true
            }
        }) {
            SaveSessionSheetView()
        }
        .sheet(isPresented: $bindableRouter.showPaywall) {
            PaywallView()
        }
    }
}
