import SwiftData
import SwiftUI

public struct MainTabView: View {
    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router

    public init() {}

    public var body: some View {
        @Bindable var bindableRouter = router

        TabView(selection: $bindableRouter.selectedTab) {
            MixerView()
                .tabItem {
                    Label(L10n.tr("Mixer", locale: locale), systemImage: "slider.vertical.3")
                }
                .tag(AppRouter.Tab.mixer)

            PresetsView()
                .tabItem {
                    Label(L10n.tr("Presets", locale: locale), systemImage: "moon.stars.fill")
                }
                .tag(AppRouter.Tab.presets)

            SleepTimerView()
                .tabItem {
                    Label(L10n.tr("Timer", locale: locale), systemImage: "timer")
                }
                .tag(AppRouter.Tab.timer)

            SettingsView()
                .tabItem {
                    Label(L10n.tr("Settings", locale: locale), systemImage: "gearshape.fill")
                }
                .tag(AppRouter.Tab.settings)
        }
        .sheet(item: $bindableRouter.mixEditorRequest, onDismiss: {
            if router.pendingPaywallAfterSheetDismiss {
                router.pendingPaywallAfterSheetDismiss = false
                router.showPaywall = true
            }
        }) { request in
            SaveMixSheetView(request: request)
        }
        .sheet(isPresented: $bindableRouter.showPaywall) {
            PaywallView()
        }
    }
}
