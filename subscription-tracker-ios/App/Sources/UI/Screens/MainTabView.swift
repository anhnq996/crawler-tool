import SwiftData
import SwiftUI

/// Primary 4-tab container with global sheets (Quick Add, Paywall, Deep-linked Detail & Cancel Guide)
/// and contextual notification pre-prompt after the user adds their first item.
struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(RevenueCatManager.self) private var revenueCat

    @Query(sort: \SubscriptionItem.nextRenewalDate) private var items: [SubscriptionItem]

    @State private var showNotificationPrePrompt = false

    private func resolveItem(id: UUID) -> SubscriptionItem? {
        if let found = items.first(where: { $0.id == id }) {
            return found
        }
        let descriptor = FetchDescriptor<SubscriptionItem>(
            predicate: #Predicate { $0.id == id }
        )
        return try? modelContext.fetch(descriptor).first
    }

    var body: some View {
        @Bindable var bindableRouter = router
        let activeLocale = preferences.effectiveLocale

        TabView(selection: $bindableRouter.selectedTab) {
            RadarDashboardView()
                .tabItem {
                    Label(L10n.tr("Radar", locale: activeLocale), systemImage: "dot.radiowaves.left.and.right")
                }
                .tag(AppRouter.Tab.radar)

            RenewalCalendarView()
                .tabItem {
                    Label(L10n.tr("Calendar", locale: activeLocale), systemImage: "calendar")
                }
                .tag(AppRouter.Tab.calendar)

            InsightsView()
                .tabItem {
                    Label(L10n.tr("Insights", locale: activeLocale), systemImage: "chart.pie.fill")
                }
                .tag(AppRouter.Tab.insights)

            SettingsView()
                .tabItem {
                    Label(L10n.tr("Settings", locale: activeLocale), systemImage: "gearshape.fill")
                }
                .tag(AppRouter.Tab.settings)
        }
        .tint(ThemeColors.brandPrimary)
        .sheet(item: $bindableRouter.activeSheet) { sheet in
            Group {
                switch sheet {
                case .quickAdd(let mode):
                    QuickAddSheetView(initialMode: mode) {
                        handleItemSaved()
                    }
                case .paywall:
                    PaywallView()
                case .cancel(let itemID):
                    if let item = resolveItem(id: itemID) {
                        CancelGuideSheetView(item: item)
                    } else {
                        missingItemFallbackView
                    }
                case .detail(let itemID):
                    if let item = resolveItem(id: itemID) {
                        NavigationStack {
                            SubscriptionDetailView(item: item)
                                .toolbar {
                                    ToolbarItem(placement: .cancellationAction) {
                                        Button("Done") { router.activeSheet = nil }
                                    }
                                }
                        }
                    } else {
                        missingItemFallbackView
                    }
                }
            }
            .environment(\.locale, activeLocale)
        }
        .alert("Turn on Trial & Renewal Alerts?", isPresented: $showNotificationPrePrompt) {
            Button("Enable Alerts") {
                Task {
                    let scheduler = NotificationScheduler()
                    _ = await scheduler.requestAuthorization()
                    preferences.hasRequestedNotifications = true
                    SubWardSyncService.syncAll(
                        items: items,
                        preferences: preferences,
                        isPro: revenueCat.isPro,
                        modelContext: modelContext
                    )
                }
            }
            Button("Not Now", role: .cancel) {
                preferences.hasRequestedNotifications = true
            }
        } message: {
            Text("SubWard sends private on-device alerts before free trials convert and before subscriptions renew.")
        }
        .onChange(of: items.count) { _, _ in
            SubWardSyncService.syncAll(
                items: items,
                preferences: preferences,
                isPro: revenueCat.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: preferences.baseCurrencyCode) { _, _ in
            SubWardSyncService.syncAll(
                items: items,
                preferences: preferences,
                isPro: revenueCat.isPro,
                modelContext: modelContext
            )
        }
        .onChange(of: revenueCat.isPro) { _, _ in
            SubWardSyncService.syncAll(
                items: items,
                preferences: preferences,
                isPro: revenueCat.isPro,
                modelContext: modelContext
            )
        }
    }

    private var missingItemFallbackView: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "doc.questionmark")
                    .font(.largeTitle)
                    .foregroundStyle(ThemeColors.textTertiary)
                Text("Subscription Not Found")
                    .font(.headline)
                    .foregroundStyle(ThemeColors.textPrimary)
                Text("This item may have been deleted from your device.")
                    .font(.subheadline)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)
                Button("Done") {
                    router.activeSheet = nil
                }
                .buttonStyle(SubWardPrimaryButtonStyle())
                .padding(.top, 8)
            }
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { router.activeSheet = nil }
                }
            }
        }
    }

    private func handleItemSaved() {
        SubWardSyncService.syncAll(
            items: items,
            preferences: preferences,
            isPro: revenueCat.isPro,
            modelContext: modelContext
        )

        if !preferences.hasRequestedNotifications && !items.isEmpty {
            Task {
                let status = await NotificationScheduler().authorizationStatus()
                if status == .notDetermined {
                    showNotificationPrePrompt = true
                } else {
                    preferences.hasRequestedNotifications = true
                }
            }
        }
    }
}
