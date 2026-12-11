import SwiftData
import SwiftUI

public struct SaveMixSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppRouter.self) private var router
    @Environment(HDStoreManager.self) private var storeManager
    @Environment(SleepAudioEngine.self) private var audioEngine

    @Query(filter: #Predicate<SavedSoundMix> { $0.isBuiltInPreset == false })
    private var customMixes: [SavedSoundMix]

    @State private var title: String = ""
    @State private var subtitle: String = ""
    @State private var category: PresetCategory = .custom
    @State private var defaultTimerMinutes: Int = AppConstants.defaultTimerMinutes
    @State private var markFavorite: Bool = true

    public init() {}

    public var body: some View {
        let canSave = storeManager.canSaveCustomMix(currentCustomCount: customMixes.count)

        NavigationStack {
            Form {
                if !canSave {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(L10n.tr("Pro Custom Mixes & Presets", locale: locale))
                                .font(AppTypography.sectionHeader)
                            Text(L10n.tr("Free includes 9 core sounds, 4 single-layer presets, 15s Pro previews, and the full sleep timer. Unlock StillHum Pro to save unlimited custom mixes and backup JSON/CSV.", locale: locale))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)

                            Button(L10n.tr("Upgrade to Pro", locale: locale)) {
                                router.presentPaywallSafely()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section(L10n.tr("Mix Details", locale: locale)) {
                    TextField(L10n.tr("Mix Name (e.g. Cozy Rain & Fan)", locale: locale), text: $title)
                        .submitLabel(.done)
                    TextField(L10n.tr("Optional note", locale: locale), text: $subtitle)
                        .submitLabel(.done)

                    Picker(L10n.tr("Category", locale: locale), selection: $category) {
                        ForEach(PresetCategory.allCases) { item in
                            Text(item.localizedTitle(locale: locale)).tag(item)
                        }
                    }

                    Stepper(
                        L10n.tr("Default Timer: %lld min", locale: locale, arguments: [Int64(defaultTimerMinutes)]),
                        value: $defaultTimerMinutes,
                        in: 5...480,
                        step: 5
                    )

                    Toggle(L10n.tr("Pin to Favorites", locale: locale), isOn: $markFavorite)
                }

                Section(L10n.tr("Active Channels (%lld)", locale: locale, arguments: [Int64(audioEngine.layers.count)])) {
                    ForEach(audioEngine.layers) { layer in
                        HStack {
                            Label(layer.soundType.localizedTitle(locale: locale), systemImage: layer.soundType.sfSymbol)
                            Spacer()
                            Text("\(Int((layer.volume * 100).rounded()))%")
                                .font(AppTypography.monoDigit)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(L10n.tr("Save Custom Mix", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Save", locale: locale)) {
                        saveMix()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
            }
            .onAppear {
                if title.isEmpty {
                    title = audioEngine.activeMixTitle
                }
                if let total = audioEngine.timerTotalSeconds {
                    defaultTimerMinutes = max(5, min(480, Int((total / 60.0).rounded())))
                }
            }
        }
    }

    @MainActor
    private func saveMix() {
        let isMultiOrSpecialized = audioEngine.layers.count > 1
            || category.isProCategory
            || audioEngine.layers.contains(where: \.hasCustomEQ)

        let mix = SavedSoundMix(
            title: SavedSoundMix.sanitizeTitle(title, fallbackCategory: category, locale: locale),
            subtitle: subtitle,
            category: category,
            masterVolume: audioEngine.masterVolume,
            defaultTimerMinutes: defaultTimerMinutes,
            fadeOutSeconds: audioEngine.fadeOutSeconds,
            layers: audioEngine.layers,
            isBuiltInPreset: false,
            isFavorite: markFavorite,
            isProOnly: isMultiOrSpecialized
        )
        modelContext.insert(mix)
        try? modelContext.save()
        audioEngine.activeMixID = mix.id
        audioEngine.activeMixTitle = mix.title
        HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
        HapticEngine.success()
        dismiss()
    }
}
