import SwiftData
import SwiftUI

/// Instant in-app language switcher (`System Default`, `English`, `Tiếng Việt`)
/// that updates SwiftUI views, StoreKit copy, notifications, and Widget timelines live.
struct LanguagePickerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(ClosetStoreManager.self) private var storeManager

    var body: some View {
        List {
            Section {
                ForEach(AppLanguages.all) { option in
                    languageRow(option)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(ThemeColors.bgPrimary)
        .navigationTitle(L10n.tr("Language", locale: locale))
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
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(ThemeColors.bgSubtle)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(option.nativeName)
                        .font(.body.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(ThemeColors.textPrimary)

                    if option.englishName != option.nativeName {
                        Text(option.englishName)
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                Spacer(minLength: 8)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(ThemeColors.accentPrimary)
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
        storeManager.refreshLocalizedCopy()
        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro
        )
    }
}
