import SwiftData
import SwiftUI

public struct SleepTimerView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(HDStoreManager.self) private var storeManager
    @Environment(SleepAudioEngine.self) private var audioEngine

    @Query(sort: \SleepTimerSession.startedAt, order: .reverse)
    private var sessions: [SleepTimerSession]

    @State private var customMinutes: Double = 45

    public init() {}

    private var timerProgress: Double {
        guard let total = audioEngine.timerTotalSeconds, total > 0,
              let remaining = audioEngine.timerRemainingSeconds else {
            return audioEngine.isPlaying ? 1.0 : 0.0
        }
        return min(1.0, max(0.0, remaining / total))
    }

    public var body: some View {
        @Bindable var bindablePrefs = preferences

        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        countdownHeroCard
                        quickPresetsCard
                        fadeBehaviorCard(prefs: $bindablePrefs)
                        recentSessionsSection
                    }
                    .padding(16)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L10n.tr("Sleep Timer", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if let total = audioEngine.timerTotalSeconds {
                    customMinutes = max(5, min(480, (total / 60.0).rounded()))
                }
            }
        }
    }

    private var countdownHeroCard: some View {
        CardSurface(padding: 20, cornerRadius: 24) {
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(ThemeColors.elevatedSurface, lineWidth: 14)
                        .frame(width: 176, height: 176)

                    Circle()
                        .trim(from: 0, to: timerProgress)
                        .stroke(
                            audioEngine.isFadingOut ? ThemeColors.statusWarning : ThemeColors.brandPrimary,
                            style: StrokeStyle(lineWidth: 14, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 176, height: 176)
                        .animation(.easeInOut(duration: 0.25), value: timerProgress)

                    VStack(spacing: 4) {
                        Text(SleepTimeFormatting.countdownString(seconds: audioEngine.timerRemainingSeconds))
                            .font(AppTypography.timerHero)
                            .foregroundStyle(ThemeColors.textPrimary)

                        Text(
                            audioEngine.isFadingOut
                                ? L10n.tr("Fading Out...", locale: locale)
                                : (audioEngine.timerRemainingSeconds == nil
                                    ? L10n.tr("Continuous Playback", locale: locale)
                                    : L10n.tr("Until Gentle Fade", locale: locale))
                        )
                        .font(AppTypography.caption)
                        .foregroundStyle(audioEngine.isFadingOut ? ThemeColors.statusWarning : ThemeColors.textSecondary)
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        HapticEngine.impact(.medium)
                        audioEngine.togglePlayPause()
                        HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                    } label: {
                        Label(
                            audioEngine.isPlaying ? L10n.tr("Pause", locale: locale) : L10n.tr("Start Timer", locale: locale),
                            systemImage: audioEngine.isPlaying ? "pause.fill" : "play.fill"
                        )
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    if audioEngine.timerRemainingSeconds != nil {
                        Button {
                            HapticEngine.impact(.light)
                            audioEngine.addMinutesToTimer(15)
                            HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                        } label: {
                            Text(L10n.tr("+15 min", locale: locale))
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(ThemeColors.brandPrimary)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 13)
                                .background(ThemeColors.brandPrimary.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private var quickPresetsCard: some View {
        CardSurface(padding: 16, cornerRadius: 20) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.tr("Timer Duration", locale: locale))
                    .font(AppTypography.sectionHeader)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) {
                    ForEach(SleepTimerPreset.allCases) { preset in
                        let isSelected = isPresetSelected(preset)
                        Button {
                            HapticEngine.selection()
                            audioEngine.setSleepTimer(preset: preset)
                            if let mins = preset.minutes {
                                customMinutes = Double(mins)
                                preferences.defaultSleepTimerMinutes = mins
                            } else {
                                preferences.defaultSleepTimerMinutes = 0
                            }
                            HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                        } label: {
                            Text(preset.localizedTitle(locale: locale))
                                .font(AppTypography.captionBold)
                                .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    isSelected ? ThemeColors.brandPrimary : ThemeColors.elevatedSurface,
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(L10n.tr("Custom Duration", locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.textSecondary)
                        Spacer()
                        Text(L10n.tr("%lld min", locale: locale, arguments: [Int(customMinutes.rounded())]))
                            .font(AppTypography.monoDigit)
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }

                    Slider(
                        value: $customMinutes,
                        in: Double(AppConstants.minCustomTimerMinutes)...Double(AppConstants.maxCustomTimerMinutes),
                        step: 5,
                        onEditingChanged: { editing in
                            if !editing {
                                let mins = Int(customMinutes.rounded())
                                audioEngine.setSleepTimer(seconds: TimeInterval(mins * 60))
                                preferences.defaultSleepTimerMinutes = mins
                                HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                            }
                        }
                    )
                    .tint(ThemeColors.brandAccent)
                }
            }
        }
    }

    private func fadeBehaviorCard(prefs: Bindable<AppPreferences>) -> some View {
        CardSurface(padding: 16, cornerRadius: 20) {
            VStack(alignment: .leading, spacing: 14) {
                Text(L10n.tr("Fade-In & Fade-Out Envelope", locale: locale))
                    .font(AppTypography.sectionHeader)

                VStack(spacing: 4) {
                    HStack {
                        Text(L10n.tr("Gentle Fade-In", locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.textSecondary)
                        Spacer()
                        Text(SleepTimeFormatting.fadeDurationLabel(seconds: preferences.defaultFadeInSeconds, locale: locale))
                            .font(AppTypography.monoDigit)
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }
                    Slider(
                        value: prefs.defaultFadeInSeconds,
                        in: AppConstants.minFadeInSeconds...AppConstants.maxFadeInSeconds,
                        step: 1
                    )
                    .tint(ThemeColors.statusActive)
                }

                VStack(spacing: 4) {
                    HStack {
                        Text(L10n.tr("Sleep Fade-Out", locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.textSecondary)
                        Spacer()
                        Text(SleepTimeFormatting.fadeDurationLabel(seconds: preferences.defaultFadeOutSeconds, locale: locale))
                            .font(AppTypography.monoDigit)
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }
                    Slider(
                        value: prefs.defaultFadeOutSeconds,
                        in: AppConstants.minFadeOutSeconds...AppConstants.maxFadeOutSeconds,
                        step: 1
                    )
                    .tint(ThemeColors.brandPrimary)
                }

                Picker(L10n.tr("Fade Curve", locale: locale), selection: prefs.fadeCurve) {
                    ForEach(SleepFadeCurve.allCases) { curve in
                        Text(curve.localizedTitle(locale: locale)).tag(curve)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private var recentSessionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.tr("Sleep History Log", locale: locale))
                .font(AppTypography.sectionHeader)
                .foregroundStyle(ThemeColors.textPrimary)

            if sessions.isEmpty {
                CardSurface(padding: 18, cornerRadius: 18) {
                    Text(L10n.tr("Completed timed soundscape sessions will appear here automatically.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                ForEach(sessions.prefix(15)) { session in
                    CardSurface(padding: 14, cornerRadius: 16) {
                        HStack(spacing: 12) {
                            Image(systemName: session.completedNaturally ? "checkmark.circle.fill" : "pause.circle.fill")
                                .font(.title3)
                                .foregroundStyle(session.completedNaturally ? ThemeColors.statusActive : ThemeColors.statusWarning)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(session.mixTitle)
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                    .lineLimit(1)

                                Text(session.layerSummary.isEmpty ? session.category.localizedTitle(locale: locale) : session.layerSummary)
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                                    .lineLimit(1)

                                Text(session.startedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale)))
                                    .font(AppTypography.badge)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 4) {
                                Text(session.formattedActualDuration(locale: locale))
                                    .font(AppTypography.monoDigit)
                                    .foregroundStyle(ThemeColors.brandPrimary)

                                Button(role: .destructive) {
                                    modelContext.delete(session)
                                    try? modelContext.save()
                                    HDSyncService.syncAll(engine: audioEngine, isPro: storeManager.isPro, modelContext: modelContext)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(L10n.tr("Delete sleep session", locale: locale))
                            }
                        }
                    }
                }
            }
        }
    }

    @MainActor
    private func isPresetSelected(_ preset: SleepTimerPreset) -> Bool {
        if let presetSecs = preset.durationSeconds {
            guard let activeTotal = audioEngine.timerTotalSeconds else { return false }
            return abs(activeTotal - presetSecs) < 1.0
        }
        return audioEngine.timerTotalSeconds == nil
    }
}
