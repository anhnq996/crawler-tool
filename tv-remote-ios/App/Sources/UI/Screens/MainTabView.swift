import SwiftData
import SwiftUI

public struct MainTabView: View {
    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router
    @Environment(TVStoreManager.self) private var storeManager

    public init() {}

    public var body: some View {
        @Bindable var bindableRouter = router

        TabView(selection: $bindableRouter.selectedTab) {
            RemoteControlView()
                .tabItem {
                    Label(L10n.tr("Remote", locale: locale), systemImage: "appletvremote.gen4.fill")
                }
                .tag(AppRouter.Tab.remote)

            AppsAndMacrosView()
                .tabItem {
                    Label(L10n.tr("Apps & Macros", locale: locale), systemImage: "square.grid.2x2.fill")
                }
                .tag(AppRouter.Tab.apps)

            DevicesView()
                .tabItem {
                    Label(L10n.tr("Devices", locale: locale), systemImage: "tv.and.hifispeaker.fill")
                }
                .tag(AppRouter.Tab.devices)

            SettingsView()
                .tabItem {
                    Label(L10n.tr("Settings", locale: locale), systemImage: "gearshape.fill")
                }
                .tag(AppRouter.Tab.settings)
        }
        .sheet(isPresented: $bindableRouter.showKeyboardSheet, onDismiss: {
            if router.pendingPaywallAfterKeyboardDismiss {
                router.pendingPaywallAfterKeyboardDismiss = false
                router.showPaywall = true
            }
        }) {
            TVKeyboardSheetView()
        }
        .sheet(isPresented: $bindableRouter.showPaywall) {
            PaywallView()
        }
    }
}
