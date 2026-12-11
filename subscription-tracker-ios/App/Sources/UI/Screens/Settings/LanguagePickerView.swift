import SwiftData
import SwiftUI

/// Searchable in-app language switcher supporting System Default + all 23 SubWard locales.
/// Selecting a language persists immediately and re-renders the entire UI,
/// StoreKit/RevenueCat fallback copy, notifications, and Home/Lock Screen widgets live.
struct LanguagePickerView: View {
    @Environment(\.locale) private var locale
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

        let systemLocalized = L10n.tr("System Default", locale: locale).lowercased()
        let systemSubtitleLocalized = L10n.tr("Follows your iPhone language", locale: locale).lowercased()
        return AppLanguages.all.filter { option in
            if option.isSystemDefault {
                return systemLocalized.contains(query)
                    || systemSubtitleLocalized.contains(query)
                    || option.englishName.lowercased().contains(query)
                    || option.nativeName.lowercased().contains(query)
            }
            let localizedInActive = locale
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
                                .accessibilityHidden(true)
                            Text(L10n.tr("No matching languages", locale: locale))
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
                    Text(L10n.tr("Changes apply immediately across SubWard—no restart required.", locale: locale))
                }

                Section {
                    ForEach(explicitLanguages) { option in
                        languageRow(option)
                    }
                } header: {
                    Text(L10n.tr("Languages", locale: locale))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(ThemeColors.bgPrimary)
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: Text(L10n.tr("Search languages", locale: locale))
        )
        .navigationTitle(L10n.tr("App Language", locale: locale))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func languageRow(_ option: AppLanguageOption) -> some View {
        let isSelected = preferences.selectedLanguageCode == option.code

        return Button {
            selectLanguage(option)
        } label: {
            HStack(spacing: 12) {
                Group {
                    if option.isSystemDefault {
                        Image(systemName: "globe")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ThemeColors.brandPrimary)
                    } else {
                        Text(option.flag)
                            .font(.title3)
                    }
                }
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(ThemeColors.bgSubtle)
                )
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    if option.isSystemDefault {
                        Text(L10n.tr("System Default", locale: locale))
                            .font(.body.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(ThemeColors.textPrimary)
                        Text(L10n.tr("Follows your iPhone language", locale: locale))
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
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func selectLanguage(_ option: AppLanguageOption) {
        guard preferences.selectedLanguageCode != option.code else { return }
        HapticEngine.selection()
        preferences.selectedLanguageCode = option.code
        let updatedLocale = preferences.effectiveLocale
        revenueCat.refreshLocalizedCopy(locale: updatedLocale)
        SubWardSyncService.syncAll(
            items: allItems,
            preferences: preferences,
            isPro: revenueCat.isPro,
            modelContext: modelContext
        )
    }
}
