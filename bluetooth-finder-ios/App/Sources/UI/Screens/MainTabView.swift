import SwiftData
import SwiftUI

public struct MainTabView: View {
    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router

    public init() {}

    public var body: some View {
        @Bindable var bindableRouter = router

        TabView(selection: $bindableRouter.selectedTab) {
            RadarScanView()
                .tabItem {
                    Label(L10n.tr("Radar", locale: locale), systemImage: "dot.radiowaves.left.and.right")
                }
                .tag(AppRouter.Tab.radar)

            SavedDevicesView()
                .tabItem {
                    Label(L10n.tr("Saved", locale: locale), systemImage: "bookmark.fill")
                }
                .tag(AppRouter.Tab.saved)

            DeviceInspectorView()
                .tabItem {
                    Label(L10n.tr("Inspector", locale: locale), systemImage: "waveform.path.ecg")
                }
                .tag(AppRouter.Tab.inspector)

            SettingsView()
                .tabItem {
                    Label(L10n.tr("Settings", locale: locale), systemImage: "gearshape.fill")
                }
                .tag(AppRouter.Tab.settings)
        }
        .sheet(item: $bindableRouter.presentedFinderTarget, onDismiss: {
            if router.pendingPaywallAfterSheetDismiss {
                router.pendingPaywallAfterSheetDismiss = false
                router.showPaywall = true
            }
        }) { target in
            NavigationStack {
                DeviceFinderView(
                    peripheralUUID: target.peripheralUUID,
                    fallbackName: target.fallbackName,
                    fallbackCategory: target.fallbackCategory,
                    fallbackManufacturer: target.fallbackManufacturer,
                    txPowerCalibration: target.txPowerCalibration,
                    isSimulatedHint: target.isSimulated,
                    isPresentedInSheet: true
                )
            }
        }
        .sheet(isPresented: $bindableRouter.showPaywall) {
            PaywallView()
        }
    }
}
