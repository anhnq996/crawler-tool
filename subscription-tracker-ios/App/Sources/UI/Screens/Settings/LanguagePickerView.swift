import SwiftData
import SwiftUI

/// In-app language switcher supporting System Default + all 23 Kanso locales.
/// Selecting a language persists immediately and re-renders the entire UI,
/// RevenueCat fallback copy, notifications, and Home/Lock Screen widgets live.
struct LanguagePickerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(RevenueCatManager.self) private var revenueCat

    @Query(sort: \SubscriptionItem.nextRenewalDate) private var allItems: [SubscriptionItem]

    @State private var searchText = ""

    private var systemOption: AppLanguageOption {
        AppLanguages.option(for: AppLanguages.systemCode)
    }

    private var explicitLanguages: [AppLanguageOption] {
        AppLanguages.all.filter { !$0.isSystemDefault }
    }

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var filteredLanguages: [AppLanguageOption] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return AppLanguages.all }

        let systemLocalized = L10n.tr("System Default", locale: preferences.effectiveLocale).lowercased()
        return AppLanguages.all.filter { option in
            if option.isSystemDefault {
                return systemLocalized.contains(query)
                    || option.englishName.lowercased().contains(query)
                    || option.nativeName.lowercased().contains(query)
            }
            let localizedInActive = preferences.effectiveLocale
                .localizedString(forIdentifier: option.code)?
                .lowercased() ?? ""
            return option.nativeName.lowercased().contains(query)
                || option.englishName.lowercased().contains(query)
                || option.code.lowercased().contains(query)
                || localizedInActive.contains(query)
        }
    }

    var body: some View {
        List {
            if isSearching {
                if filteredLanguages.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            Image(systemName: "globe")
                                .font(.title2)
                                .foregroundStyle(ThemeColors.textTertiary)
                            Text("No matching languages")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ThemeColors.textPrimary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    }
                } else {
                    Section {
                        ForEach(filteredLanguages) { option in
                            languageRow(option)
                        }
                    }
                }
            } else {
                Section {
                    languageRow(systemOption)
                } footer: {
                    Text("Changes apply immediately across Kanso—no restart required.")
                }

                Section("Languages") {
                    ForEach(explicitLanguages) { option in
                        languageRow(option)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(ThemeColors.bgPrimary)
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: Text("Search languages")
        )
        .navigationTitle("App Language")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func languageRow(_ option: AppLanguageOption) -> some View {
        let isSelected = preferences.selectedLanguageCode == option.code

        return Button {
            selectLanguage(option)
        } label: {
            HStack(spacing: 12) {
                Text(option.flag)
                    .font(.title3)
                    .frame(width: 32, height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(ThemeColors.bgSubtle)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    if option.isSystemDefault {
                        Text("System Default")
                            .font(.body.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(ThemeColors.textPrimary)
                        Text("Follows your iPhone language")
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    } else {
                        Text(option.nativeName)
                            .font(.body.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(ThemeColors.textPrimary)
                        if option.englishName != option.nativeName {
                            Text(option.englishName)
                                .font(.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                }

                Spacer(minLength: 8)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(ThemeColors.brandPrimary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func selectLanguage(_ option: AppLanguageOption) {
        guard preferences.selectedLanguageCode != option.code else { return }
        HapticEngine.selection()
        preferences.selectedLanguageCode = option.code
        revenueCat.refreshLocalizedCopy()
        KansoSyncService.syncAll(
            items: allItems,
            preferences: preferences,
            isPro: revenueCat.isPro,
            modelContext: modelContext
        )
    }
}
