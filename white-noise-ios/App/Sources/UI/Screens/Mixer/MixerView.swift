import SwiftData
import SwiftUI

public struct MixerView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(HDStoreManager.self) private var storeManager
    @Environment(SleepAudioEngine.self) private var audioEngine

    @State private var expandedEQChannelID: UUID? = nil
    @State private var selectedCategory: SoundCategory? = nil
    @State private var stackLayerMode = false
    @State private var showMaxLayersAlert = false

    public init() {}

    private var filteredSounds: [ProceduralSoundType] {
        guard let selectedCategory else {
            return ProceduralSoundType.allCases
        }
        return ProceduralSoundType.allCases.filter { $0.category == selectedCategory }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollViewReader { scrollProxy in
                    ScrollView {
                        VStack(spacing: 18) {
                            nowPlayingHeroCard
                            if audioEngine.showProPreviewEndedBanner && !storeManager.isPro {
                                previewEndedBannerCard
                            }
                            activeLayersSection
                            soundPaletteSection
                                .id("soundPaletteSection")
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                    .scrollIndicators(.hidden)
                    .onChange(of: stackLayerMode) { _, isAdding in
                        guard isAdding else { return }
                        if reduceMotion {
                            scrollProxy.scrollTo("soundPaletteSection", anchor: .top)
                        } else {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                scrollProxy.scrollTo("soundPaletteSection", anchor: .top)
                            }
                        }
                    }
                }
            }
            .navigationTitle(AppConstants.appName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        HapticEngine.impact(.light)
                        router.selectedTab = .timer
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: audioEngine.timerRemainingSeconds == nil ? "infinity" : "timer")
                                .font(.caption.weight(.bold))
                            Text(SleepTimeFormatting.countdownString(seconds: audioEngine.timerRemainingSeconds))
                                .font(AppTypography.captionBold)
                                .monospacedDigit()
                        }
                        .foregroundStyle(ThemeColors.brandTint)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(ThemeColors.elevatedSurface, in: Capsule())
                    }
                    .accessibilityLabel(
                        L10n.tr("Sleep Timer", locale: locale) + ": " + (
                            audioEngine.timerRemainingSeconds == nil
                                ? L10n.tr("All Night", locale: locale)
                                : SleepTimeFormatting.countdownString(seconds: audioEngine.timerRemainingSeconds)
                        )
                    )
                }

                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 10) {
                        Button {
                            HapticEngine.impact(.light)
                            router.presentSaveCurrentMixSheet()
                        } label: {
                            Image(systemName: "bookmark.fill")
                                .font(.subheadline.weight(.semibold))
                        }
                        .accessibilityLabel(L10n.tr("Save Mix", locale: locale))

                        if !storeManager.isPro {
                            Button {
                                HapticEngine.impact(.light)
                                router.presentPaywallSafely()
                            } label: {
                                ProBadgePill()
                            }
                        }
                    }
                }
            }
            .alert(AppConstants.appName, isPresented: $showMaxLayersAlert) {
                Button(L10n.tr("OK", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("You can mix up to 6 simultaneous channels at once. Remove or mute an active channel first.", locale: locale))
            }
        }
    }

    // MARK: - Hero Sanctuary Card

    private var nowPlayingHeroCard: some View {
        CardSurface(padding: 18, cornerRadius: 24) {
            VStack(spacing: 16) {
                HStack(spacing: 14) {
                    DriftSanctuaryOrb(
                        isPlaying: audioEngine.isPlaying,
                        isFadingOut: audioEngine.isFadingOut,
                        level: audioEngine.liveLevelNormalized,
                        dimmed: preferences.dimBedsideVisualizer || reduceMotion
                    )
                    .frame(width: 72, height: 72)

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Text(audioEngine.previewingProSound != nil
                                 ? L10n.tr("15s Pro Preview", locale: locale)
                                 : (audioEngine.isFadingOut
                                    ? L10n.tr("Fading Out Gently", locale: locale)
                                    : (audioEngine.isPlaying
                                       ? L10n.tr("Playing Live", locale: locale)
                                       : L10n.tr("Ready to Drift", locale: locale))))
                                .font(AppTypography.badge)
                                .foregroundStyle(
                                    audioEngine.previewingProSound != nil || audioEngine.isFadingOut
                                        ? ThemeColors.statusWarning
                                        : (audioEngine.isPlaying ? ThemeColors.statusActive : ThemeColors.textSecondary)
                                )
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)

                            Spacer(minLength: 4)

                            Text(
                                L10n.tr(
                                    "%lld/%lld ch",
                                    locale: locale,
                                    arguments: [Int64(audioEngine.layers.count), Int64(audioEngine.maxAllowedLayers)]
                                )
                            )
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.brandTint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                            .fixedSize(horizontal: true, vertical: false)
                        }

                        Text(audioEngine.activeMixTitle)
                            .font(AppTypography.screenTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(L10n.tr("50 sounds (12 DSP + 38 real recordings) · 100% offline", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if let previewSound = audioEngine.previewingProSound, !storeManager.isPro {
                    livePreviewBanner(sound: previewSound)
                }

                if let error = audioEngine.lastErrorMessage {
                    Text(error)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.statusWarning)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                // Master Volume Control
                VStack(spacing: 6) {
                    HStack {
                        Label(L10n.tr("Master Output", locale: locale), systemImage: "speaker.wave.2.fill")
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.textSecondary)
                        Spacer()
                        Text("\(Int((audioEngine.masterVolume * 100).rounded()))%")
                            .font(AppTypography.monoDigit)
                            .foregroundStyle(ThemeColors.brandTint)
                            .monospacedDigit()
                    }

                    Slider(
                        value: Binding(
                            get: { audioEngine.masterVolume },
                            set: { audioEngine.setMasterVolume($0) }
                        ),
                        in: AppConstants.minMasterVolume...AppConstants.maxMasterVolume
                    )
                    .tint(ThemeColors.brandPrimary)
                }

                // Transport Controls
                HStack(spacing: 12) {
                    Button {
                        HapticEngine.impact(.medium)
                        audioEngine.togglePlayPause()
                        HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: audioEngine.isPlaying ? "pause.fill" : "play.fill")
                                .contentTransition(.symbolEffect(.replace))
                            Text(audioEngine.isPlaying ? L10n.tr("Pause", locale: locale) : L10n.tr("Play Soundscape", locale: locale))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            audioEngine.isPlaying ? ThemeColors.statusActiveButton : ThemeColors.brandPrimary,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: audioEngine.isPlaying)
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    if audioEngine.isPlaying {
                        Button {
                            HapticEngine.impact(.light)
                            audioEngine.pauseWithFade(duration: audioEngine.fadeOutSeconds, recordSession: true)
                        } label: {
                            VStack(spacing: 2) {
                                Image(systemName: "moon.zzz.fill")
                                    .font(.subheadline)
                                Text(L10n.tr("Fade Out", locale: locale))
                                    .font(AppTypography.badge)
                                    .lineLimit(1)
                            }
                            .foregroundStyle(ThemeColors.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .opacity(audioEngine.isFadingOut ? 0.55 : 1.0)
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .disabled(audioEngine.isFadingOut)
                    }
                }
            }
        }
    }

    // MARK: - Pro Preview Banners

    private func livePreviewBanner(sound: ProceduralSoundType) -> some View {
        let secsLeft = Int64(max(1, Int(ceil(audioEngine.previewRemainingSeconds))))
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "clock.badge.checkmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ThemeColors.statusWarning)
                Text(
                    L10n.tr(
                        "Previewing %@ · %llds left",
                        locale: locale,
                        arguments: [sound.localizedTitle(locale: locale), secsLeft]
                    )
                )
                .font(AppTypography.captionBold)
                .foregroundStyle(ThemeColors.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                Spacer(minLength: 6)
                Button {
                    HapticEngine.impact(.light)
                    router.presentPaywallSafely()
                } label: {
                    Text(L10n.tr("Unlock Pro", locale: locale))
                        .font(AppTypography.badge)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(ThemeColors.brandPrimary, in: Capsule())
                }
                .buttonStyle(.plain)
                .fixedSize(horizontal: true, vertical: false)
            }

            ProgressView(
                value: min(AppConstants.proPreviewDurationSeconds, max(0.0, audioEngine.previewRemainingSeconds)),
                total: AppConstants.proPreviewDurationSeconds
            )
            .tint(ThemeColors.statusWarning)
        }
        .padding(10)
        .background(ThemeColors.statusWarning.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(ThemeColors.statusWarning.opacity(0.35), lineWidth: 1)
        )
    }

    private var previewEndedBannerCard: some View {
        CardSurface(padding: 14, cornerRadius: 18, borderColor: ThemeColors.brandPrimary.opacity(0.45)) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(ThemeColors.brandTint)
                    Text(L10n.tr("15s preview ended", locale: locale))
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    Button {
                        audioEngine.dismissProPreviewEndedBanner()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(ThemeColors.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(ThemeColors.elevatedSurface, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.tr("Dismiss preview notice", locale: locale))
                }

                Text(L10n.tr("Start your 7-day free trial or unlock Lifetime Pro to listen to all 50 sounds all night.", locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)

                Button {
                    HapticEngine.impact(.medium)
                    router.presentPaywallSafely()
                } label: {
                    Text(L10n.tr("Start 7-Day Free Trial", locale: locale))
                        .font(AppTypography.captionBold)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
    }

    // MARK: - Active Channels Deck

    private var activeLayersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.tr("Active Channels", locale: locale))
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(ThemeColors.textPrimary)

                Spacer()

                if storeManager.isPro {
                    if audioEngine.layers.count < AppConstants.proMaxActiveLayers {
                        Button {
                            HapticEngine.impact(.light)
                            stackLayerMode.toggle()
                        } label: {
                            Label(
                                stackLayerMode ? L10n.tr("Done Adding", locale: locale) : L10n.tr("Add Layer", locale: locale),
                                systemImage: stackLayerMode ? "checkmark.circle.fill" : "plus.circle.fill"
                            )
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.brandTint)
                        }
                    }
                } else {
                    Button {
                        HapticEngine.impact(.light)
                        router.presentPaywallSafely()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus.circle.fill")
                            Text(L10n.tr("Mix Up to 6 Layers", locale: locale))
                        }
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.brandTint)
                    }
                }
            }

            ForEach(audioEngine.layers) { layer in
                ActiveLayerCard(
                    layer: layer,
                    canRemove: audioEngine.layers.count > 1,
                    isEQExpanded: expandedEQChannelID == layer.id,
                    isPro: storeManager.isPro,
                    locale: locale,
                    onVolumeChange: { newVal in
                        audioEngine.setLayerVolume(id: layer.id, volume: newVal)
                    },
                    onToggleMute: {
                        HapticEngine.impact(.light)
                        audioEngine.toggleLayerMute(id: layer.id)
                    },
                    onRemove: {
                        HapticEngine.impact(.light)
                        if expandedEQChannelID == layer.id {
                            expandedEQChannelID = nil
                        }
                        audioEngine.removeLayer(id: layer.id)
                    },
                    onToggleEQ: {
                        HapticEngine.impact(.light)
                        if storeManager.canUseToneEQ() {
                            let targetID: UUID? = (expandedEQChannelID == layer.id) ? nil : layer.id
                            if reduceMotion {
                                expandedEQChannelID = targetID
                            } else {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    expandedEQChannelID = targetID
                                }
                            }
                        } else {
                            router.presentPaywallSafely()
                        }
                    },
                    onUpdateEQ: { low, mid, high in
                        audioEngine.updateLayerEQ(id: layer.id, lowGainDB: low, midGainDB: mid, highGainDB: high)
                    },
                    onApplyEQPreset: { preset in
                        HapticEngine.selection()
                        audioEngine.applyEQPreset(id: layer.id, preset: preset)
                    }
                )
            }
        }
    }

    // MARK: - Sound Library Palette

    private var soundPaletteSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    Text(L10n.tr("Sound Library", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer(minLength: 8)
                    Text(
                        storeManager.isPro
                            ? L10n.tr("Tap to layer (up to 6)", locale: locale)
                            : L10n.tr("9 free · Tap locked sounds for 15s preview", locale: locale)
                    )
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Sound Library", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(
                        storeManager.isPro
                            ? L10n.tr("Tap to layer (up to 6)", locale: locale)
                            : L10n.tr("9 free · Tap locked sounds for 15s preview", locale: locale)
                    )
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    categoryFilterPill(title: L10n.tr("All", locale: locale), category: nil)
                    ForEach(SoundCategory.allCases) { category in
                        categoryFilterPill(title: category.localizedTitle(locale: locale), category: category)
                    }
                }
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(filteredSounds) { sound in
                    let isLocked = sound.isProOnly && !storeManager.isPro
                    let isPreviewing = isLocked && audioEngine.previewingProSound == sound && (audioEngine.isPlaying || audioEngine.isFadingOut)
                    let isActive = audioEngine.isSoundActive(sound)
                    let tint = ThemeColors.color(for: sound)
                    let activeTint = isPreviewing ? ThemeColors.statusWarning : tint

                    Button {
                        HapticEngine.impact(.light)
                        let shouldStack = storeManager.isPro && (stackLayerMode || audioEngine.layers.count >= 1)
                        let addedOrToggled = audioEngine.toggleSound(sound, allowStacking: shouldStack)
                        if !addedOrToggled {
                            if storeManager.isPro {
                                showMaxLayersAlert = true
                            } else {
                                router.presentPaywallSafely()
                            }
                        } else {
                            HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                ZStack {
                                    Circle()
                                        .fill(activeTint.opacity(isActive ? 0.28 : 0.14))
                                        .frame(width: 36, height: 36)
                                    Image(systemName: sound.sfSymbol)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(activeTint)
                                }

                                Spacer()

                                if isPreviewing {
                                    Text(
                                        L10n.tr(
                                            "%llds",
                                            locale: locale,
                                            arguments: [Int64(max(1, Int(ceil(audioEngine.previewRemainingSeconds))))]
                                        )
                                    )
                                    .font(AppTypography.badge)
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(ThemeColors.statusWarning, in: Capsule())
                                    .monospacedDigit()
                                } else if isActive {
                                    Image(systemName: "waveform")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(tint)
                                        .padding(6)
                                        .background(tint.opacity(0.15), in: Circle())
                                } else if isLocked {
                                    HStack(spacing: 3) {
                                        Image(systemName: "lock.fill")
                                            .font(.caption2)
                                        Text(L10n.tr("15s", locale: locale))
                                            .font(AppTypography.badge)
                                    }
                                    .foregroundStyle(ThemeColors.textSecondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 4)
                                    .background(ThemeColors.elevatedSurface, in: Capsule())
                                } else if storeManager.isPro {
                                    Image(systemName: "plus")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(stackLayerMode ? ThemeColors.brandTint : ThemeColors.textSecondary)
                                        .padding(6)
                                        .background(
                                            (stackLayerMode ? ThemeColors.brandPrimary.opacity(0.14) : ThemeColors.elevatedSurface),
                                            in: Circle()
                                        )
                                }
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(sound.localizedTitle(locale: locale))
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.85)
                                    .fixedSize(horizontal: false, vertical: true)

                                Text(sound.spectralTag(locale: locale))
                                    .font(AppTypography.badge)
                                    .foregroundStyle(ThemeColors.textSecondary)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.85)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(isActive ? activeTint.opacity(0.10) : ThemeColors.cardBackground)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(isActive ? activeTint : ThemeColors.subtleBorder, lineWidth: isActive ? 1.5 : 1)
                        )
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: isActive)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
        }
    }

    @MainActor
    private func categoryFilterPill(title: String, category: SoundCategory?) -> some View {
        let selected = selectedCategory == category
        return Button {
            HapticEngine.selection()
            selectedCategory = category
        } label: {
            Text(title)
                .font(AppTypography.captionBold)
                .foregroundStyle(selected ? .white : ThemeColors.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    selected ? ThemeColors.brandPrimary : ThemeColors.elevatedSurface,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Subviews

private struct DriftSanctuaryOrb: View {
    let isPlaying: Bool
    let isFadingOut: Bool
    let level: Double
    let dimmed: Bool

    var body: some View {
        if isPlaying && !dimmed {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                let phase = context.date.timeIntervalSinceReferenceDate
                orbCanvas(phase: phase)
            }
        } else {
            orbCanvas(phase: 0)
        }
    }

    private func orbCanvas(phase: TimeInterval) -> some View {
        Canvas { ctx, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let baseRadius = min(size.width, size.height) * 0.34
            let pulse = isPlaying ? (1.0 + 0.08 * sin(phase * 1.8) + level * 0.08) : 1.0
            let opacityScale = dimmed ? 0.45 : 1.0

            let outerColor = (isFadingOut ? ThemeColors.statusWarning : ThemeColors.brandAccent).opacity(0.18 * opacityScale)
            let midColor = ThemeColors.brandPrimary.opacity(0.28 * opacityScale)

            let rOuter = baseRadius * 1.35 * pulse
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - rOuter, y: center.y - rOuter, width: rOuter * 2, height: rOuter * 2)),
                with: .color(outerColor)
            )

            let rMid = baseRadius * 1.06 * pulse
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - rMid, y: center.y - rMid, width: rMid * 2, height: rMid * 2)),
                with: .color(midColor)
            )

            let rCore = baseRadius * 0.72
            ctx.fill(
                Path(ellipseIn: CGRect(x: center.x - rCore, y: center.y - rCore, width: rCore * 2, height: rCore * 2)),
                with: .color(ThemeColors.brandPrimary.opacity(opacityScale))
            )
        }
        .overlay {
            Image(systemName: isPlaying ? "waveform" : "moon.fill")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white.opacity(dimmed ? 0.65 : 0.95))
        }
    }
}

private struct ActiveLayerCard: View {
    @ScaledMetric(relativeTo: .subheadline) private var percentColumnWidth: CGFloat = 48

    let layer: SoundLayerConfig
    let canRemove: Bool
    let isEQExpanded: Bool
    let isPro: Bool
    let locale: Locale

    let onVolumeChange: (Double) -> Void
    let onToggleMute: () -> Void
    let onRemove: () -> Void
    let onToggleEQ: () -> Void
    let onUpdateEQ: (Double, Double, Double) -> Void
    let onApplyEQPreset: (ToneEQPreset) -> Void

    var body: some View {
        let tint = ThemeColors.color(for: layer.soundType)

        CardSurface(padding: 14, cornerRadius: 18) {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: layer.soundType.sfSymbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(tint)
                        .frame(width: 32, height: 32)
                        .background(tint.opacity(0.14), in: Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text(layer.soundType.localizedTitle(locale: locale))
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(layer.isMuted ? ThemeColors.textSecondary : ThemeColors.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                        Text(layer.soundType.spectralTag(locale: locale))
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .lineLimit(1)
                    }
                    .layoutPriority(1)

                    Spacer(minLength: 4)

                    Button(action: onToggleEQ) {
                        HStack(spacing: 4) {
                            Image(systemName: "slider.horizontal.3")
                            Text(L10n.tr("EQ", locale: locale))
                                .lineLimit(1)
                            if !isPro {
                                Image(systemName: "lock.fill")
                                    .font(.caption2)
                            }
                        }
                        .font(AppTypography.badge)
                        .foregroundStyle(isEQExpanded ? .white : ThemeColors.brandTint)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(
                            isEQExpanded ? ThemeColors.brandPrimary : ThemeColors.brandPrimary.opacity(0.14),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                    .fixedSize(horizontal: true, vertical: false)

                    Button(action: onToggleMute) {
                        Image(systemName: layer.isMuted ? "speaker.slash.fill" : "speaker.wave.1.fill")
                            .font(.subheadline)
                            .foregroundStyle(layer.isMuted ? ThemeColors.statusWarning : ThemeColors.textSecondary)
                            .frame(width: 32, height: 32)
                            .background(ThemeColors.elevatedSurface, in: Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        layer.isMuted
                            ? L10n.tr("Unmute %@", locale: locale, arguments: [layer.soundType.localizedTitle(locale: locale)])
                            : L10n.tr("Mute %@", locale: locale, arguments: [layer.soundType.localizedTitle(locale: locale)])
                    )

                    if canRemove {
                        Button(action: onRemove) {
                            Image(systemName: "xmark")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(ThemeColors.textSecondary)
                                .frame(width: 32, height: 32)
                                .background(ThemeColors.elevatedSurface, in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            L10n.tr("Remove %@", locale: locale, arguments: [layer.soundType.localizedTitle(locale: locale)])
                        )
                    }
                }

                HStack(spacing: 10) {
                    Slider(
                        value: Binding(
                            get: { layer.volume },
                            set: { onVolumeChange($0) }
                        ),
                        in: 0.0...1.0
                    )
                    .tint(layer.isMuted ? ThemeColors.textSecondary : tint)
                    .disabled(layer.isMuted)

                    Text("\(Int((layer.volume * 100).rounded()))%")
                        .font(AppTypography.monoDigit)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .monospacedDigit()
                        .frame(minWidth: percentColumnWidth, alignment: .trailing)
                }

                if isEQExpanded && isPro {
                    Divider()

                    VStack(spacing: 10) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(ToneEQPreset.allCases) { preset in
                                    Button {
                                        onApplyEQPreset(preset)
                                    } label: {
                                        Text(preset.localizedTitle(locale: locale))
                                            .font(AppTypography.badge)
                                            .foregroundStyle(ThemeColors.textPrimary)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(ThemeColors.elevatedSurface, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        eqBandSlider(
                            label: L10n.tr("Low (180 Hz)", locale: locale),
                            value: layer.lowGainDB
                        ) { newLow in
                            onUpdateEQ(newLow, layer.midGainDB, layer.highGainDB)
                        }

                        eqBandSlider(
                            label: L10n.tr("Mid (1 kHz)", locale: locale),
                            value: layer.midGainDB
                        ) { newMid in
                            onUpdateEQ(layer.lowGainDB, newMid, layer.highGainDB)
                        }

                        eqBandSlider(
                            label: L10n.tr("High (4.5 kHz)", locale: locale),
                            value: layer.highGainDB
                        ) { newHigh in
                            onUpdateEQ(layer.lowGainDB, layer.midGainDB, newHigh)
                        }
                    }
                }
            }
        }
    }

    private func eqBandSlider(label: String, value: Double, onChange: @escaping (Double) -> Void) -> some View {
        let displayValue = abs(value) < 0.05 ? 0.0 : value
        return VStack(spacing: 2) {
            HStack {
                Text(label)
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                Spacer()
                Text(String(format: "%+.1f dB", locale: locale, displayValue))
                    .font(AppTypography.monoDigit)
                    .foregroundStyle(ThemeColors.brandTint)
                    .monospacedDigit()
            }
            Slider(
                value: Binding(get: { value }, set: { onChange($0) }),
                in: AppConstants.minEQGainDB...AppConstants.maxEQGainDB,
                step: 0.5
            )
            .tint(ThemeColors.brandAccent)
        }
    }
}
