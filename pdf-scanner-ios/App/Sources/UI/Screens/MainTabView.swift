import SwiftData
import SwiftUI

public struct MainTabView: View {
    @Environment(AppRouter.self) private var router
    @Environment(VaultStoreManager.self) private var storeManager

    public init() {}

    public var body: some View {
        @Bindable var bindableRouter = router

        TabView(selection: $bindableRouter.selectedTab) {
            DocumentLibraryView()
                .tabItem {
                    Label(L10n.tr("Library"), systemImage: "doc.viewfinder.fill")
                }
                .tag(AppRouter.Tab.library)

            FoldersTagsView()
                .tabItem {
                    Label(L10n.tr("Folders"), systemImage: "folder.fill")
                }
                .tag(AppRouter.Tab.folders)

            OCRSearchView()
                .tabItem {
                    Label(L10n.tr("Search"), systemImage: "doc.text.magnifyingglass")
                }
                .tag(AppRouter.Tab.search)

            SettingsView()
                .tabItem {
                    Label(L10n.tr("Settings"), systemImage: "gearshape.fill")
                }
                .tag(AppRouter.Tab.settings)
        }
        .sheet(isPresented: $bindableRouter.showPaywall) {
            PaywallView()
        }
    }
}
