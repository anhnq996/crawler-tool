import SwiftData
import SwiftUI

/// Primary 4-tab container (Today, Trends, History, Settings) with global deep-link sheet handling
/// and live in-app locale propagation across all tabs and modal sheets.
struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(BPStoreManager.self) private var storeManager

    private func fetchReading(by id: UUID) -> BPReading? {
        let targetID = id
        let descriptor = FetchDescriptor<BPReading>(
            predicate: #Predicate<BPReading> { $0.id == targetID }
        )
        return try? modelContext.fetch(descriptor).first
    }

    var body: some View {
        @Bindable var bindableRouter = router
        let activeLocale = preferences.effectiveLocale

        TabView(selection: $bindableRouter.selectedTab) {
            DashboardView()
                .tabItem {
                    Label(L10n.tr("Today", locale: activeLocale), systemImage: "heart.text.square.fill")
                }
                .tag(AppRouter.Tab.dashboard)

            TrendsView()
                .tabItem {
                    Label(L10n.tr("Trends", locale: activeLocale), systemImage: "chart.xyaxis.line")
                }
                .tag(AppRouter.Tab.trends)

            HistoryExportView()
                .tabItem {
                    Label(L10n.tr("History", locale: activeLocale), systemImage: "list.bullet.clipboard.fill")
                }
                .tag(AppRouter.Tab.history)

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
                case .log(let mode):
                    LogReadingSheetView(initialMode: mode, editingReading: nil) {
                        syncAfterMutation()
                    }
                case .editReading(let readingID):
                    if let reading = fetchReading(by: readingID) {
                        LogReadingSheetView(initialMode: .manual, editingReading: reading) {
                            syncAfterMutation()
                        }
                    } else {
                        missingReadingFallbackView(locale: activeLocale)
                    }
                case .readingDetail(let readingID):
                    if let reading = fetchReading(by: readingID) {
                        ReadingDetailSheetView(
                            reading: reading,
                            onEdit: {
                                let targetID = reading.id
                                router.activeSheet = nil
                                Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(350))
                                    router.presentEditReading(targetID)
                                }
                            },
                            onDeleted: {
                                syncAfterMutation()
                            }
                        )
                    } else {
                        missingReadingFallbackView(locale: activeLocale)
                    }
                case .paywall:
                    PaywallView()
                }
            }
            .environment(\.locale, activeLocale)
        }
        .onChange(of: storeManager.isPro) { _, _ in
            syncAfterMutation()
        }
    }

    private func missingReadingFallbackView(locale: Locale) -> some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "doc.questionmark")
                    .font(.largeTitle)
                    .foregroundStyle(ThemeColors.textTertiary)
                Text(L10n.tr("Reading Not Found", locale: locale))
                    .font(.headline)
                    .foregroundStyle(ThemeColors.textPrimary)
                Text(L10n.tr("This reading may have been deleted.", locale: locale))
                    .font(.subheadline)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)
                Button(L10n.tr("Done", locale: locale)) {
                    router.activeSheet = nil
                }
                .buttonStyle(PulsePrimaryButtonStyle())
                .padding(.top, 8)
            }
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Done", locale: locale)) {
                        router.activeSheet = nil
                    }
                }
            }
        }
    }

    private func syncAfterMutation() {
        BPSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            modelContext: modelContext
        )
    }
}
