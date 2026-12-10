import SwiftData
import SwiftUI

/// Primary 4-tab container: Closet, Outfits (Studio + Suggester), Plan (Wear Calendar + Packing Lists),
/// and Insights (Analytics + Settings access), plus centralized deep-link sheets.
struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(ClosetStoreManager.self) private var storeManager

    @Query(sort: \ClothingItem.createdAt, order: .reverse) private var allItems: [ClothingItem]
    @Query(sort: \OutfitCombination.updatedAt, order: .reverse) private var allOutfits: [OutfitCombination]

    private func resolveGarment(id: UUID) -> ClothingItem? {
        if let found = allItems.first(where: { $0.id == id }) {
            return found
        }
        let descriptor = FetchDescriptor<ClothingItem>(predicate: #Predicate { $0.id == id })
        return try? modelContext.fetch(descriptor).first
    }

    private func resolveOutfit(id: UUID) -> OutfitCombination? {
        if let found = allOutfits.first(where: { $0.id == id }) {
            return found
        }
        let descriptor = FetchDescriptor<OutfitCombination>(predicate: #Predicate { $0.id == id })
        return try? modelContext.fetch(descriptor).first
    }

    var body: some View {
        @Bindable var bindableRouter = router
        let activeLocale = preferences.effectiveLocale

        TabView(selection: $bindableRouter.selectedTab) {
            ClosetGridView()
                .tabItem {
                    Label(L10n.tr("Closet", locale: activeLocale), systemImage: "tshirt.fill")
                }
                .tag(AppRouter.Tab.closet)

            OutfitStudioView()
                .tabItem {
                    Label(L10n.tr("Outfits", locale: activeLocale), systemImage: "square.stack.3d.up.fill")
                }
                .tag(AppRouter.Tab.outfits)

            OutfitCalendarView()
                .tabItem {
                    Label(L10n.tr("Plan", locale: activeLocale), systemImage: "calendar")
                }
                .tag(AppRouter.Tab.plan)

            WardrobeInsightsView()
                .tabItem {
                    Label(L10n.tr("Insights", locale: activeLocale), systemImage: "chart.bar.fill")
                }
                .tag(AppRouter.Tab.insights)
        }
        .tint(ThemeColors.accentPrimary)
        .sheet(item: $bindableRouter.activeSheet) { sheet in
            Group {
                switch sheet {
                case .addGarment:
                    AddEditGarmentView(editingItem: nil)
                case .editGarment(let itemID):
                    if let item = resolveGarment(id: itemID) {
                        AddEditGarmentView(editingItem: item)
                    } else {
                        missingEntityFallbackView(locale: activeLocale)
                    }
                case .editOutfit(let outfitID):
                    if let outfitID {
                        if let outfit = resolveOutfit(id: outfitID) {
                            OutfitCanvasEditorView(editingOutfit: outfit)
                        } else {
                            missingEntityFallbackView(locale: activeLocale)
                        }
                    } else {
                        OutfitCanvasEditorView(editingOutfit: nil)
                    }
                case .paywall:
                    PaywallView()
                case .settings:
                    NavigationStack {
                        SettingsView(showsDismissButton: true)
                    }
                }
            }
            .environment(\.locale, activeLocale)
        }
        .onChange(of: storeManager.isPro) { _, _ in
            ClosetSyncService.syncAll(
                modelContext: modelContext,
                preferences: preferences,
                isPro: storeManager.isPro
            )
        }
        .onChange(of: preferences.currencyCode) { _, _ in
            ClosetSyncService.syncAll(
                modelContext: modelContext,
                preferences: preferences,
                isPro: storeManager.isPro
            )
        }
    }

    private func missingEntityFallbackView(locale: Locale) -> some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "tshirt")
                    .font(.largeTitle)
                    .foregroundStyle(ThemeColors.textTertiary)
                Text(L10n.tr("No Matching Garments", locale: locale))
                    .font(.headline)
                    .foregroundStyle(ThemeColors.textPrimary)
                Button(L10n.tr("Done", locale: locale)) {
                    router.activeSheet = nil
                }
                .buttonStyle(ClosetPrimaryButtonStyle())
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
}
