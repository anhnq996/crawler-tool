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

    public let request: MixEditorRequest

    @State private var title: String = ""
    @State private var subtitle: String = ""
    @State private var category: PresetCategory = .custom
    @State private var defaultTimerMinutes: Int = AppConstants.defaultTimerMinutes
    @State private var masterVolume: Double = 0.75
    @State private var fadeOutSeconds: Double = AppConstants.defaultFadeOutSeconds
    @State private var markFavorite: Bool = true
    @State private var draftLayers: [SoundLayerConfig] = [SoundLayerConfig(soundType: .pinkNoise)]
    @State private var didInitialize = false
    @State private var showDeleteConfirmation = false

    public init(request: MixEditorRequest = MixEditorRequest(mode: .createFromMixer)) {
        self.request = request
    }

    private var editingMix: SavedSoundMix? {
        if case .edit(let mix) = request.mode {
            return mix
        }
        return nil
    }

    private var navigationTitleText: String {
        switch request.mode {
        case .createFromMixer:
            return L10n.tr("Save Custom Mix", locale: locale)
        case .createNew, .duplicate:
            return L10n.tr("New Custom Mix", locale: locale)
        case .edit:
            return L10n.tr("Edit Mix", locale: locale)
        }
    }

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

                if let editingMix, editingMix.isBuiltInPreset {
                    Section {
                        Label(
                            L10n.tr("Customize preset sounds and timer. Saving converts it to your editable mix.", locale: locale),
                            systemImage: "sparkles"
                        )
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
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

                    Toggle(L10n.tr("Pin to Favorites", locale: locale), isOn: $markFavorite)
                }

                Section {
                    ForEach($draftLayers) { $layer in
                        let accent = ThemeColors.color(for: layer.soundType)
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(accent.opacity(0.16))
                                        .frame(width: 30, height: 30)
                                    Image(systemName: layer.soundType.sfSymbol)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(accent)
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(layer.soundType.localizedTitle(locale: locale))
                                        .font(AppTypography.captionBold)
                                        .foregroundStyle(ThemeColors.textPrimary)
                                    Text(layer.soundType.spectralTag(locale: locale))
                                        .font(AppTypography.badge)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }

                                Spacer()

                                let isLayerAuditioning = audioEngine.isAuditioning(sound: layer.soundType)
                                Button {
                                    HapticEngine.impact(.light)
                                    audioEngine.startAudition(sound: layer.soundType)
                                } label: {
                                    Image(systemName: isLayerAuditioning ? "stop.fill" : "play.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(isLayerAuditioning ? .white : accent)
                                        .frame(width: 30, height: 30)
                                        .background(
                                            isLayerAuditioning ? accent : ThemeColors.elevatedSurface,
                                            in: Circle()
                                        )
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel(
                                    isLayerAuditioning
                                        ? L10n.tr("Stop %@", locale: locale, arguments: [layer.soundType.localizedTitle(locale: locale)])
                                        : L10n.tr("Preview %@", locale: locale, arguments: [layer.soundType.localizedTitle(locale: locale)])
                                )

                                Text("\(Int((layer.volume * 100).rounded()))%")
                                    .font(AppTypography.monoDigit)
                                    .foregroundStyle(ThemeColors.textSecondary)
                                    .monospacedDigit()

                                if draftLayers.count > 1 {
                                    Button {
                                        HapticEngine.impact(.light)
                                        removeLayer(id: layer.id)
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                            .foregroundStyle(ThemeColors.statusDanger)
                                            .font(.body)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(L10n.tr("Delete", locale: locale))
                                }
                            }

                            Slider(value: $layer.volume, in: 0.05...1.0, step: 0.05)
                                .tint(accent)
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { offsets in
                        guard draftLayers.count > 1 else { return }
                        var updated = draftLayers
                        updated.remove(atOffsets: offsets)
                        if !updated.isEmpty {
                            draftLayers = updated
                        }
                    }

                    Button {
                        HapticEngine.impact(.light)
                        audioEngine.startAudition(draftLayers: draftLayers, masterVolume: masterVolume)
                    } label: {
                        HStack(spacing: 8) {
                            Label(
                                audioEngine.isAuditioningDraftMix
                                    ? L10n.tr("Stop Preview", locale: locale)
                                    : L10n.tr("Preview Mix", locale: locale),
                                systemImage: audioEngine.isAuditioningDraftMix ? "stop.circle.fill" : "play.circle.fill"
                            )
                            .font(AppTypography.captionBold)
                            .foregroundStyle(
                                audioEngine.isAuditioningDraftMix ? ThemeColors.statusWarning : ThemeColors.brandTint
                            )

                            Spacer()

                            if audioEngine.isAuditioningDraftMix, let rem = audioEngine.auditionRemainingSeconds {
                                Text(
                                    L10n.tr(
                                        "%llds",
                                        locale: locale,
                                        arguments: [Int64(max(1, Int(ceil(rem))))]
                                    )
                                )
                                .font(AppTypography.badge)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(ThemeColors.statusWarning, in: Capsule())
                                .monospacedDigit()
                            }
                        }
                    }
                    .buttonStyle(.borderless)
                    .disabled(draftLayers.isEmpty)

                    NavigationLink {
                        MixSoundPickerView(selectedLayers: $draftLayers)
                    } label: {
                        Label(
                            draftLayers.count < storeManager.maxActiveLayers
                                ? L10n.tr("Add or Change Sounds", locale: locale)
                                : L10n.tr("Change Sounds", locale: locale),
                            systemImage: "plus.circle.fill"
                        )
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.brandTint)
                    }
                } header: {
                    Text(
                        L10n.tr(
                            "Sounds (%lld/%lld)",
                            locale: locale,
                            arguments: [Int64(draftLayers.count), Int64(storeManager.maxActiveLayers)]
                        )
                    )
                }

                Section(L10n.tr("Timer Duration", locale: locale)) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) {
                        ForEach(SleepTimerPreset.allCases) { preset in
                            let presetMinutes = preset.minutes ?? 0
                            let isSelected = defaultTimerMinutes == presetMinutes
                            Button {
                                HapticEngine.selection()
                                defaultTimerMinutes = presetMinutes
                            } label: {
                                Text(preset.localizedTitle(locale: locale))
                                    .font(AppTypography.captionBold)
                                    .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.78)
                                    .frame(maxWidth: .infinity)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 9)
                                    .background(
                                        isSelected ? ThemeColors.brandPrimary : ThemeColors.elevatedSurface,
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)

                    if defaultTimerMinutes > 0 {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(L10n.tr("Custom Duration", locale: locale))
                                    .font(AppTypography.captionBold)
                                    .foregroundStyle(ThemeColors.textSecondary)
                                Spacer()
                                Text(L10n.tr("%lld min", locale: locale, arguments: [Int64(defaultTimerMinutes)]))
                                    .font(AppTypography.monoDigit)
                                    .foregroundStyle(ThemeColors.brandTint)
                                    .monospacedDigit()
                            }

                            Slider(
                                value: Binding(
                                    get: {
                                        Double(
                                            max(
                                                AppConstants.minCustomTimerMinutes,
                                                min(AppConstants.maxCustomTimerMinutes, defaultTimerMinutes)
                                            )
                                        )
                                    },
                                    set: { defaultTimerMinutes = Int($0.rounded()) }
                                ),
                                in: Double(AppConstants.minCustomTimerMinutes)...Double(AppConstants.maxCustomTimerMinutes),
                                step: 5
                            )
                            .tint(ThemeColors.brandPrimary)
                        }
                        .padding(.vertical, 2)

                        Stepper(
                            L10n.tr("%lld min", locale: locale, arguments: [Int64(defaultTimerMinutes)]),
                            value: $defaultTimerMinutes,
                            in: 1...AppConstants.maxCustomTimerMinutes,
                            step: 1
                        )
                    } else {
                        HStack {
                            Text(L10n.tr("Continuous Playback", locale: locale))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                            Spacer()
                            Button(L10n.tr("Set Timer Duration", locale: locale)) {
                                HapticEngine.selection()
                                defaultTimerMinutes = AppConstants.defaultTimerMinutes
                            }
                            .font(AppTypography.captionBold)
                        }
                    }
                }

                if let editingMix, !editingMix.isBuiltInPreset {
                    Section {
                        Button(role: .destructive) {
                            HapticEngine.impact(.light)
                            showDeleteConfirmation = true
                        } label: {
                            Label(L10n.tr("Delete Mix", locale: locale), systemImage: "trash")
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(navigationTitleText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        audioEngine.stopAudition(restorePrevious: true)
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Save", locale: locale)) {
                        saveMix()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave || draftLayers.isEmpty)
                }
            }
            .confirmationDialog(
                L10n.tr("Delete \"%@\"?", locale: locale, arguments: [title]),
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button(L10n.tr("Delete Mix", locale: locale), role: .destructive) {
                    deleteEditingMix()
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("This custom mix will be permanently removed.", locale: locale))
            }
            .onAppear {
                initializeDraftIfNeeded()
            }
            .onDisappear {
                audioEngine.stopAudition(restorePrevious: true)
            }
            .onChange(of: draftLayers) { _, updated in
                if audioEngine.isAuditioningDraftMix {
                    audioEngine.updateDraftMixAudition(layers: updated, masterVolume: masterVolume)
                }
            }
            .onChange(of: masterVolume) { _, updatedVolume in
                if audioEngine.isAuditioningDraftMix {
                    audioEngine.updateDraftMixAudition(layers: draftLayers, masterVolume: updatedVolume)
                }
            }
        }
    }

    private func initializeDraftIfNeeded() {
        guard !didInitialize else { return }
        didInitialize = true

        switch request.mode {
        case .createFromMixer:
            title = audioEngine.activeMixTitle
            subtitle = ""
            category = .custom
            masterVolume = audioEngine.masterVolume
            fadeOutSeconds = audioEngine.fadeOutSeconds
            draftLayers = audioEngine.layers.isEmpty
                ? [SoundLayerConfig(soundType: .pinkNoise)]
                : audioEngine.layers
            if let total = audioEngine.timerTotalSeconds {
                defaultTimerMinutes = max(1, min(AppConstants.maxCustomTimerMinutes, Int((total / 60.0).rounded())))
            } else {
                defaultTimerMinutes = 0
            }
            markFavorite = true

        case .createNew:
            title = ""
            subtitle = ""
            category = .custom
            masterVolume = audioEngine.masterVolume
            fadeOutSeconds = audioEngine.fadeOutSeconds
            let fallbackLayer = audioEngine.layers.first ?? SoundLayerConfig(soundType: .pinkNoise)
            draftLayers = [SoundLayerConfig(soundType: fallbackLayer.soundType, volume: fallbackLayer.volume)]
            defaultTimerMinutes = AppConstants.defaultTimerMinutes
            markFavorite = true

        case .edit(let mix):
            title = mix.title
            subtitle = mix.subtitle
            category = mix.category
            masterVolume = mix.masterVolume
            fadeOutSeconds = mix.fadeOutSeconds
            draftLayers = mix.layers
            defaultTimerMinutes = mix.defaultTimerMinutes
            markFavorite = mix.isFavorite

        case .duplicate(let mix):
            title = "\(mix.title) 2"
            subtitle = mix.subtitle
            category = mix.category == .custom ? .custom : mix.category
            masterVolume = mix.masterVolume
            fadeOutSeconds = mix.fadeOutSeconds
            draftLayers = mix.layers.map {
                SoundLayerConfig(
                    soundType: $0.soundType,
                    volume: $0.volume,
                    isMuted: $0.isMuted,
                    lowGainDB: $0.lowGainDB,
                    midGainDB: $0.midGainDB,
                    highGainDB: $0.highGainDB
                )
            }
            defaultTimerMinutes = mix.defaultTimerMinutes
            markFavorite = false
        }
    }

    private func removeLayer(id: UUID) {
        guard draftLayers.count > 1 else { return }
        draftLayers.removeAll { $0.id == id }
    }

    @MainActor
    private func saveMix() {
        audioEngine.stopAudition(restorePrevious: true)
        let normalizedLayers = draftLayers.isEmpty
            ? [SoundLayerConfig(soundType: .pinkNoise)]
            : Array(draftLayers.prefix(storeManager.maxActiveLayers))
        let isProOnly = normalizedLayers.count > 1
            || category.isProCategory
            || normalizedLayers.contains(where: { $0.soundType.isProOnly || $0.hasCustomEQ })
        let sanitizedTitle = SavedSoundMix.sanitizeTitle(title, fallbackCategory: category, locale: locale)

        switch request.mode {
        case .edit(let existingMix):
            existingMix.title = sanitizedTitle
            existingMix.subtitle = subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
            existingMix.category = category
            existingMix.masterVolume = min(1.0, max(0.0, masterVolume))
            existingMix.defaultTimerMinutes = max(0, min(AppConstants.maxCustomTimerMinutes, defaultTimerMinutes))
            existingMix.fadeOutSeconds = min(AppConstants.maxFadeOutSeconds, max(AppConstants.minFadeOutSeconds, fadeOutSeconds))
            existingMix.layers = normalizedLayers
            existingMix.isBuiltInPreset = false
            existingMix.isFavorite = markFavorite
            existingMix.isProOnly = isProOnly
            existingMix.updatedAt = Date()
            try? modelContext.save()

            if audioEngine.activeMixID == existingMix.id {
                _ = audioEngine.loadMix(existingMix, startPlayback: audioEngine.isPlaying)
            }

        case .createFromMixer, .createNew, .duplicate:
            let mix = SavedSoundMix(
                title: sanitizedTitle,
                subtitle: subtitle,
                category: category,
                masterVolume: masterVolume,
                defaultTimerMinutes: defaultTimerMinutes,
                fadeOutSeconds: fadeOutSeconds,
                layers: normalizedLayers,
                isBuiltInPreset: false,
                isFavorite: markFavorite,
                isProOnly: isProOnly
            )
            modelContext.insert(mix)
            try? modelContext.save()

            if case .createFromMixer = request.mode {
                audioEngine.activeMixID = mix.id
                audioEngine.activeMixTitle = mix.title
            }
        }

        HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
        HapticEngine.success()
        dismiss()
    }

    @MainActor
    private func deleteEditingMix() {
        guard case .edit(let existingMix) = request.mode, !existingMix.isBuiltInPreset else { return }
        audioEngine.stopAudition(restorePrevious: true)
        if audioEngine.activeMixID == existingMix.id {
            audioEngine.activeMixID = nil
        }
        modelContext.delete(existingMix)
        try? modelContext.save()
        HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
        HapticEngine.impact(.light)
        dismiss()
    }
}

private struct MixSoundPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router
    @Environment(HDStoreManager.self) private var storeManager
    @Environment(SleepAudioEngine.self) private var audioEngine

    @Binding var selectedLayers: [SoundLayerConfig]

    @State private var selectedCategory: SoundCategory? = nil
    @State private var searchText: String = ""
    @State private var showMaxLayersAlert = false

    private var filteredSounds: [ProceduralSoundType] {
        let byCategory = selectedCategory == nil
            ? ProceduralSoundType.allCases
            : ProceduralSoundType.allCases.filter { $0.category == selectedCategory }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return byCategory }
        return byCategory.filter {
            $0.localizedTitle(locale: locale).lowercased().contains(query)
                || $0.spectralTag(locale: locale).lowercased().contains(query)
                || $0.category.localizedTitle(locale: locale).lowercased().contains(query)
        }
    }

    var body: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        categoryChip(title: L10n.tr("All", locale: locale), category: nil)
                        ForEach(SoundCategory.allCases) { category in
                            categoryChip(title: category.localizedTitle(locale: locale), category: category)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            }

            Section {
                ForEach(filteredSounds) { sound in
                    let isSelected = selectedLayers.contains(where: { $0.soundType == sound })
                    let isUnlocked = storeManager.canUseSound(sound)
                    let isAuditioning = audioEngine.isAuditioning(sound: sound)
                    let accent = ThemeColors.color(for: sound)

                    HStack(spacing: 12) {
                        Button {
                            handleTap(sound: sound, isSelected: isSelected, isUnlocked: isUnlocked)
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(accent.opacity(isAuditioning ? 0.28 : 0.16))
                                        .frame(width: 32, height: 32)
                                    Image(systemName: sound.sfSymbol)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(accent)
                                }

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sound.localizedTitle(locale: locale))
                                        .font(AppTypography.captionBold)
                                        .foregroundStyle(ThemeColors.textPrimary)
                                    Text(sound.spectralTag(locale: locale))
                                        .font(AppTypography.badge)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }

                                Spacer()

                                if !isUnlocked {
                                    ProBadgePill()
                                } else if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(ThemeColors.brandPrimary)
                                } else {
                                    Image(systemName: "circle")
                                        .font(.title3)
                                        .foregroundStyle(ThemeColors.textSecondary.opacity(0.5))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)

                        Button {
                            HapticEngine.impact(.light)
                            audioEngine.startAudition(sound: sound)
                        } label: {
                            if isAuditioning, let rem = audioEngine.auditionRemainingSeconds {
                                HStack(spacing: 4) {
                                    Image(systemName: "stop.fill")
                                        .font(.caption2.weight(.bold))
                                    Text(
                                        L10n.tr(
                                            "%llds",
                                            locale: locale,
                                            arguments: [Int64(max(1, Int(ceil(rem))))]
                                        )
                                    )
                                    .font(AppTypography.badge)
                                    .monospacedDigit()
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 7)
                                .background(ThemeColors.statusWarning, in: Capsule())
                            } else {
                                Image(systemName: isAuditioning ? "stop.fill" : "play.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(isAuditioning ? .white : accent)
                                    .frame(width: 34, height: 34)
                                    .background(
                                        isAuditioning ? accent : ThemeColors.elevatedSurface,
                                        in: Circle()
                                    )
                            }
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(
                            isAuditioning
                                ? L10n.tr("Stop %@", locale: locale, arguments: [sound.localizedTitle(locale: locale)])
                                : L10n.tr("Preview %@", locale: locale, arguments: [sound.localizedTitle(locale: locale)])
                        )
                    }
                    .listRowBackground(isAuditioning ? accent.opacity(0.08) : nil)
                }
            } header: {
                Text(
                    L10n.tr(
                        "Selected: %lld/%lld",
                        locale: locale,
                        arguments: [Int64(selectedLayers.count), Int64(storeManager.maxActiveLayers)]
                    )
                )
            }
        }
        .navigationTitle(L10n.tr("Choose Sounds", locale: locale))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: L10n.tr("Search sounds", locale: locale))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(L10n.tr("Done", locale: locale)) {
                    if case .singleSound = audioEngine.activeAudition {
                        audioEngine.stopAudition(restorePrevious: true)
                    }
                    dismiss()
                }
                .fontWeight(.semibold)
            }
        }
        .onDisappear {
            if case .singleSound = audioEngine.activeAudition {
                audioEngine.stopAudition(restorePrevious: true)
            }
        }
        .alert(AppConstants.appName, isPresented: $showMaxLayersAlert) {
            Button(L10n.tr("OK", locale: locale), role: .cancel) {}
        } message: {
            Text(L10n.tr("You can mix up to 6 simultaneous channels at once. Remove or mute an active channel first.", locale: locale))
        }
    }

    private func categoryChip(title: String, category: SoundCategory?) -> some View {
        let isSelected = selectedCategory == category
        return Button {
            HapticEngine.selection()
            selectedCategory = category
        } label: {
            HStack(spacing: 5) {
                if let category {
                    Image(systemName: category.sfSymbol)
                        .font(.caption2.weight(.bold))
                }
                Text(title)
                    .font(AppTypography.captionBold)
            }
            .foregroundStyle(isSelected ? .white : ThemeColors.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isSelected ? ThemeColors.brandPrimary : ThemeColors.elevatedSurface, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    @MainActor
    private func handleTap(sound: ProceduralSoundType, isSelected: Bool, isUnlocked: Bool) {
        if !isUnlocked {
            HapticEngine.impact(.light)
            router.presentPaywallSafely()
            return
        }

        if isSelected {
            if selectedLayers.count > 1 {
                HapticEngine.selection()
                selectedLayers.removeAll { $0.soundType == sound }
            }
            return
        }

        if !storeManager.isPro {
            HapticEngine.selection()
            selectedLayers = [SoundLayerConfig(soundType: sound)]
            return
        }

        if selectedLayers.count < storeManager.maxActiveLayers {
            HapticEngine.selection()
            selectedLayers.append(SoundLayerConfig(soundType: sound))
        } else {
            HapticEngine.impact(.light)
            showMaxLayersAlert = true
        }
    }
}
