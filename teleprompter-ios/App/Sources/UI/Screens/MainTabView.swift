import SwiftData
import SwiftUI

public struct MainTabView: View {
    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router
    @Environment(CLStoreManager.self) private var storeManager

    public init() {}

    public var body: some View {
        @Bindable var bindableRouter = router

        TabView(selection: $bindableRouter.selectedTab) {
            ScriptsLibraryView()
                .tabItem {
                    Label(L10n.tr("Scripts", locale: locale), systemImage: "doc.text.fill")
                }
                .tag(AppRouter.Tab.scripts)

            PrompterStudioView()
                .tabItem {
                    Label(L10n.tr("Studio", locale: locale), systemImage: "video.fill")
                }
                .tag(AppRouter.Tab.studio)

            TakesLibraryView()
                .tabItem {
                    Label(L10n.tr("Takes", locale: locale), systemImage: "film.stack.fill")
                }
                .tag(AppRouter.Tab.takes)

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
