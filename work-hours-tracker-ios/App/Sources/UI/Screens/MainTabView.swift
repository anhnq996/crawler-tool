import SwiftData
import SwiftUI

public struct MainTabView: View {
    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router

    public init() {}

    public var body: some View {
        @Bindable var bindableRouter = router

        TabView(selection: $bindableRouter.selectedTab) {
            TimeClockView()
                .tabItem {
                    Label(L10n.tr("Time Clock", locale: locale), systemImage: "clock.badge.checkmark.fill")
                }
                .tag(AppRouter.Tab.clock)

            TimesheetsView()
                .tabItem {
                    Label(L10n.tr("Timesheets", locale: locale), systemImage: "list.bullet.rectangle.portrait.fill")
                }
                .tag(AppRouter.Tab.timesheets)

            PayrollInsightsView()
                .tabItem {
                    Label(L10n.tr("Payroll", locale: locale), systemImage: "banknote.fill")
                }
                .tag(AppRouter.Tab.payroll)

            SettingsView()
                .tabItem {
                    Label(L10n.tr("Settings", locale: locale), systemImage: "gearshape.fill")
                }
                .tag(AppRouter.Tab.settings)
        }
        .sheet(isPresented: $bindableRouter.showClockOutSheet, onDismiss: {
            if router.pendingPaywallAfterSheetDismiss {
                router.pendingPaywallAfterSheetDismiss = false
                router.showPaywall = true
            }
        }) {
            ClockOutSheetView()
        }
        .sheet(isPresented: $bindableRouter.showNewShiftSheet, onDismiss: {
            if router.pendingPaywallAfterSheetDismiss {
                router.pendingPaywallAfterSheetDismiss = false
                router.showPaywall = true
            }
        }) {
            ShiftEditorSheetView(existingShift: nil)
        }
        .sheet(isPresented: $bindableRouter.showPaywall) {
            PaywallView()
        }
    }
}
