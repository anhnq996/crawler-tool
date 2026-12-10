import SwiftData
import SwiftUI

public struct MainTabView: View {
    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router

    public init() {}

    public var body: some View {
        @Bindable var bindableRouter = router

        TabView(selection: $bindableRouter.selectedTab) {
            VaultHomeView()
                .tabItem {
                    Label(L10n.tr("Vault", locale: locale), systemImage: "lock.square.stack.fill")
                }
                .tag(AppRouter.Tab.vault)

            AlbumsView()
                .tabItem {
                    Label(L10n.tr("Albums", locale: locale), systemImage: "folder.fill")
                }
                .tag(AppRouter.Tab.albums)

            SecurityView()
                .tabItem {
                    Label(L10n.tr("Security", locale: locale), systemImage: "checkmark.shield.fill")
                }
                .tag(AppRouter.Tab.security)

            SettingsView()
                .tabItem {
                    Label(L10n.tr("Settings", locale: locale), systemImage: "gearshape.fill")
                }
                .tag(AppRouter.Tab.settings)
        }
        .sheet(isPresented: $bindableRouter.showPaywall) {
            PaywallView()
        }
    }
}
