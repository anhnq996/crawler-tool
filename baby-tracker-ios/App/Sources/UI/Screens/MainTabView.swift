import SwiftData
import SwiftUI

public struct MainTabView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    @Query(sort: \BabyProfile.createdAt, order: .forward) private var babies: [BabyProfile]

    public init() {}

    public var body: some View {
        @Bindable var bindableRouter = router

        TabView(selection: $bindableRouter.selectedTab) {
            DashboardView()
                .tabItem {
                    Label(L10n.tr("Today", locale: locale), systemImage: "sun.max.fill")
                }
                .tag(AppRouter.Tab.dashboard)

            TimelineLogView()
                .tabItem {
                    Label(L10n.tr("Timeline", locale: locale), systemImage: "list.bullet.rectangle.portrait")
                }
                .tag(AppRouter.Tab.timeline)

            TrendsGrowthView()
                .tabItem {
                    Label(L10n.tr("Growth", locale: locale), systemImage: "chart.xyaxis.line")
                }
                .tag(AppRouter.Tab.trends)

            SettingsView()
                .tabItem {
                    Label(L10n.tr("Settings", locale: locale), systemImage: "gearshape.fill")
                }
                .tag(AppRouter.Tab.settings)
        }
        .sheet(isPresented: $bindableRouter.showPaywall) {
            PaywallView()
        }
        .sheet(isPresented: $bindableRouter.showAddBabySheet, onDismiss: {
            if router.pendingPaywallAfterSheetDismiss {
                router.pendingPaywallAfterSheetDismiss = false
                router.showPaywall = true
            }
        }) {
            AddEditBabySheet(existingBaby: nil)
        }
        .onAppear {
            ensureActiveBabySelected()
        }
        .onChange(of: babies.count) { _, _ in
            ensureActiveBabySelected()
        }
    }

    @MainActor
    private func ensureActiveBabySelected() {
        if babies.isEmpty {
            let starter = BabyProfile(name: L10n.tr("Baby", locale: locale), isPrimary: true)
            modelContext.insert(starter)
            try? modelContext.save()
            preferences.activeBabyID = starter.id
            CNSyncService.syncAll(
                preferences: preferences,
                isPro: storeManager.isPro,
                modelContext: modelContext,
                timerEngine: timerEngine
            )
            return
        }
        if let active = BabySelectorHelper.resolveActiveBaby(babies: babies, preferredID: preferences.activeBabyID),
           preferences.activeBabyID != active.id {
            preferences.activeBabyID = active.id
        }
    }
}

public struct AddEditBabySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    let existingBaby: BabyProfile?

    @State private var name: String = ""
    @State private var birthDate: Date = Date()
    @State private var sex: BabySex = .unspecified
    @State private var avatarTheme: BabyAvatarTheme = .sage
    @State private var notes: String = ""

    public init(existingBaby: BabyProfile?) {
        self.existingBaby = existingBaby
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section(L10n.tr("Baby Details", locale: locale)) {
                    TextField(L10n.tr("Baby Name", locale: locale), text: $name)
                    DatePicker(
                        L10n.tr("Birth Date", locale: locale),
                        selection: $birthDate,
                        in: ...Date(),
                        displayedComponents: .date
                    )
                    Picker(L10n.tr("WHO Growth Reference", locale: locale), selection: $sex) {
                        ForEach(BabySex.allCases) { item in
                            Text(item.localizedTitle(locale: locale)).tag(item)
                        }
                    }
                }

                Section(L10n.tr("Profile Color", locale: locale)) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 46))], spacing: 12) {
                        ForEach(BabyAvatarTheme.allCases) { theme in
                            let color = ThemeColors.fromHex(theme.hex)
                            Button {
                                HapticEngine.selection()
                                avatarTheme = theme
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(color)
                                        .frame(width: 38, height: 38)
                                    if avatarTheme == theme {
                                        Image(systemName: "checkmark")
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(.white)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(theme.localizedTitle(locale: locale))
                            .accessibilityAddTraits(avatarTheme == theme ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(L10n.tr("Notes", locale: locale)) {
                    TextField(L10n.tr("Allergies, pediatrician notes (optional)", locale: locale), text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(existingBaby == nil ? L10n.tr("Add Baby", locale: locale) : L10n.tr("Edit Baby", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) {
                        saveBaby()
                    }
                }
            }
            .onAppear {
                if let existingBaby {
                    name = existingBaby.name
                    birthDate = existingBaby.birthDate
                    sex = existingBaby.sex
                    avatarTheme = existingBaby.avatarTheme
                    notes = existingBaby.notes
                }
            }
        }
    }

    @MainActor
    private func saveBaby() {
        let cleanName = BabyProfile.sanitizeName(name, locale: locale)
        if let existingBaby {
            existingBaby.name = cleanName
            existingBaby.birthDate = min(birthDate, Date())
            existingBaby.sex = sex
            existingBaby.avatarTheme = avatarTheme
            existingBaby.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            existingBaby.updatedAt = Date()
        } else {
            let newBaby = BabyProfile(
                name: cleanName,
                birthDate: min(birthDate, Date()),
                sex: sex,
                avatarTheme: avatarTheme,
                isPrimary: false,
                notes: notes
            )
            modelContext.insert(newBaby)
            preferences.activeBabyID = newBaby.id
        }
        try? modelContext.save()
        HapticEngine.success()
        CNSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            modelContext: modelContext,
            timerEngine: timerEngine
        )
        dismiss()
    }
}
