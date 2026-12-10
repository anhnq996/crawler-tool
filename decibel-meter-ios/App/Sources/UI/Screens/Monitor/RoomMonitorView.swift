import SwiftData
import SwiftUI

public struct RoomMonitorView: View {
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(DMStoreManager.self) private var storeManager
    @Environment(AudioMeterEngine.self) private var meterEngine

    @Query(sort: \NoiseSession.startedAt, order: .reverse)
    private var sessions: [NoiseSession]

    public init() {}

    private var todayRecordedDosePercent: Double {
        let calendar = Calendar.current
        return sessions
            .filter { calendar.isDateInToday($0.startedAt) }
            .reduce(0.0) { partial, session in
                partial + session.dosePercent(for: preferences.dosimeterStandard)
            }
    }

    private var liveReferenceDB: Double {
        if meterEngine.isRunning && meterEngine.laeqDB > 0 {
            return meterEngine.laeqDB
        }
        if meterEngine.isRunning {
            return meterEngine.currentDB
        }
        return sessions.first?.laeqDB ?? 45.0
    }

    private var projectedEightHourDose: NoiseDoseResult {
        AcousticDSP.calculateNoiseDose(
            averageDB: liveReferenceDB,
            durationSeconds: preferences.dosimeterStandard.referenceHours * 3600.0,
            standard: preferences.dosimeterStandard
        )
    }

    private var allowableSecondsAtCurrent: TimeInterval {
        AcousticDSP.allowableDurationSeconds(
            atDecibels: liveReferenceDB,
            standard: preferences.dosimeterStandard
        )
    }

    private var isCurrentlyExceeded: Bool {
        meterEngine.isRunning && meterEngine.currentDB >= preferences.monitorThresholdDB
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        monitorLiveBanner
                        presetsGridCard
                        thresholdAndAlertsCard
                        dosimeterCard
                        calibrationCard
                        exceedanceLogCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L10n.tr("Room Monitor", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        HapticEngine.impact(.medium)
                        toggleMonitoring()
                    } label: {
                        Label(
                            meterEngine.isRunning ? L10n.tr("Pause", locale: locale) : L10n.tr("Monitor", locale: locale),
                            systemImage: meterEngine.isRunning ? "pause.circle.fill" : "play.circle.fill"
                        )
                        .font(AppTypography.captionBold)
                    }
                }
            }
            .onChange(of: meterEngine.exceedanceEvents.first?.id) { _, newEventID in
                guard newEventID != nil,
                      storeManager.canUseRoomMonitorAlerts(),
                      preferences.monitorAlertHapticsEnabled else { return }
                HapticEngine.warning()
            }
        }
    }

    // MARK: - Live Monitor Status Banner

    private var monitorLiveBanner: some View {
        let zoneColor = ThemeColors.color(for: meterEngine.currentZone)

        return CardSurface(
            padding: 16,
            cornerRadius: 18,
            borderColor: isCurrentlyExceeded ? ThemeColors.zoneExtreme.opacity(0.75) : nil
        ) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill((isCurrentlyExceeded ? ThemeColors.zoneExtreme : zoneColor).opacity(0.16))
                        .frame(width: 54, height: 54)
                    Image(systemName: isCurrentlyExceeded ? "bell.badge.waveform.fill" : preferences.monitorPreset.sfSymbol)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(isCurrentlyExceeded ? ThemeColors.zoneExtreme : zoneColor)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(preferences.monitorPreset.localizedTitle(locale: locale))
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(ThemeColors.textPrimary)
                        if isCurrentlyExceeded {
                            Text(L10n.tr("ALERT", locale: locale))
                                .font(AppTypography.badge)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(ThemeColors.zoneExtreme, in: Capsule())
                        }
                    }

                    Text(
                        meterEngine.isRunning
                            ? L10n.tr("Live: %.1f %@ · Limit %.0f dB", locale: locale, arguments: [meterEngine.currentDB, meterEngine.weighting.shortUnit, preferences.monitorThresholdDB])
                            : L10n.tr("Monitor paused · Tap play or Demo Signal to watch levels.", locale: locale)
                    )
                    .font(AppTypography.caption)
                    .foregroundStyle(isCurrentlyExceeded ? ThemeColors.zoneExtreme : ThemeColors.textSecondary)
                }

                Spacer(minLength: 4)

                if !meterEngine.isRunning {
                    Button {
                        HapticEngine.impact(.light)
                        preferences.isDemoSignalEnabled = true
                        meterEngine.startDemoMode(scenario: preferences.demoScenario)
                    } label: {
                        Text(L10n.tr("Demo", locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(ThemeColors.brandPrimary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Baby / Sleep / Neighbor / Studio Presets

    private var presetsGridCard: some View {
        let columns = [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]

        return CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.tr("Environment Presets", locale: locale))
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(ThemeColors.textPrimary)

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(AcousticEnvironmentPreset.allCases) { preset in
                        let selected = preferences.monitorPreset == preset
                        let accent = ThemeColors.fromHex(preset.accentColorHex)

                        Button {
                            HapticEngine.selection()
                            preferences.applyMonitorPreset(preset)
                            meterEngine.syncFromPreferences(preferences)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: preset.sfSymbol)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(selected ? .white : accent)
                                    Spacer()
                                    Text(String(format: "%.0f dB", preset.defaultThresholdDB))
                                        .font(AppTypography.badge)
                                        .foregroundStyle(selected ? .white.opacity(0.92) : ThemeColors.textSecondary)
                                }
                                Text(preset.localizedTitle(locale: locale))
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(selected ? .white : ThemeColors.textPrimary)
                                    .lineLimit(1)
                                Text(preset.localizedSubtitle(locale: locale))
                                    .font(.caption2)
                                    .foregroundStyle(selected ? .white.opacity(0.86) : ThemeColors.textSecondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }
                            .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(selected ? accent : ThemeColors.elevatedSurface)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Pro Threshold Slider & Alert Settings

    private var thresholdAndAlertsCard: some View {
        @Bindable var bindablePrefs = preferences
        let canUseAlerts = storeManager.canUseRoomMonitorAlerts()

        return CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.tr("Threshold & Alert Trigger", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    if canUseAlerts {
                        Text(String(format: "%.0f dB", preferences.monitorThresholdDB))
                            .font(AppTypography.metricValue)
                            .foregroundStyle(ThemeColors.zoneLoud)
                    } else {
                        Button {
                            HapticEngine.impact(.light)
                            router.showPaywall = true
                        } label: {
                            Label(L10n.tr("Pro", locale: locale), systemImage: "lock.fill")
                                .font(AppTypography.badge)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(ThemeColors.brandPrimary, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                if canUseAlerts {
                    Slider(
                        value: $bindablePrefs.monitorThresholdDB,
                        in: AppConstants.minMonitorThresholdDB...AppConstants.maxMonitorThresholdDB,
                        step: 1.0
                    ) {
                        Text(L10n.tr("Alert Threshold", locale: locale))
                    }
                    .tint(ThemeColors.zoneLoud)
                    .onChange(of: preferences.monitorThresholdDB) { _, newValue in
                        if preferences.monitorPreset != .custom && abs(newValue - preferences.monitorPreset.defaultThresholdDB) >= 1.0 {
                            preferences.monitorPreset = .custom
                        }
                        meterEngine.monitorThresholdDB = newValue
                    }

                    HStack {
                        Text("30 dB")
                        Spacer()
                        Text(L10n.tr("Current: %.0f dB", locale: locale, arguments: [preferences.monitorThresholdDB]))
                            .font(AppTypography.captionBold)
                        Spacer()
                        Text("120 dB")
                    }
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textSecondary)

                    Toggle(L10n.tr("Haptic Spike Alerts", locale: locale), isOn: $bindablePrefs.monitorAlertHapticsEnabled)
                        .font(AppTypography.cardTitle)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L10n.tr("Custom dB threshold slider, haptic exceedance alerts, and live spike timestamps are unlocked in DecibelLab Pro (%@ Lifetime).", locale: locale, arguments: [storeManager.lifetimePriceDisplay]))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)

                        Button {
                            HapticEngine.impact(.light)
                            router.showPaywall = true
                        } label: {
                            Label(L10n.tr("Unlock Monitor Alerts", locale: locale), systemImage: "sparkles")
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - OSHA / NIOSH Daily Noise Dose Dosimeter

    private var dosimeterCard: some View {
        @Bindable var bindablePrefs = preferences
        let clampedDose = min(1.0, max(0.0, todayRecordedDosePercent / 100.0))
        let doseColor: Color = todayRecordedDosePercent >= 100.0
            ? ThemeColors.zoneExtreme
            : (todayRecordedDosePercent >= 50.0 ? ThemeColors.zoneLoud : ThemeColors.zoneQuiet)
        let allowableLabel = liveReferenceDB < 70.0
            ? L10n.tr("Unlimited (< 70 dB)", locale: locale)
            : AcousticTimeFormatting.allowableDurationLabel(seconds: allowableSecondsAtCurrent, locale: locale)

        return CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.tr("OSHA / NIOSH Daily Noise Dose", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    Text(preferences.dosimeterStandard.shortCode)
                        .font(AppTypography.badge)
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                }

                Picker(L10n.tr("Dosimeter Standard", locale: locale), selection: $bindablePrefs.dosimeterStandard) {
                    ForEach(DosimeterStandard.allCases) { std in
                        Text(std.localizedTitle(locale: locale)).tag(std)
                    }
                }
                .pickerStyle(.segmented)

                HStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .stroke(ThemeColors.elevatedSurface, lineWidth: 10)
                        Circle()
                            .trim(from: 0, to: clampedDose)
                            .stroke(doseColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        VStack(spacing: 2) {
                            Text(String(format: "%.0f%%", todayRecordedDosePercent))
                                .font(AppTypography.metricValue)
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text(L10n.tr("Today", locale: locale))
                                .font(.caption2)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                    .frame(width: 86, height: 86)

                    VStack(alignment: .leading, spacing: 6) {
                        doseMetricRow(
                            label: L10n.tr("Allowable at %.0f dB", locale: locale, arguments: [liveReferenceDB]),
                            value: allowableLabel
                        )
                        doseMetricRow(
                            label: L10n.tr("8-Hr Projected Dose", locale: locale),
                            value: String(format: "%.0f%%", projectedEightHourDose.dosePercent)
                        )
                        doseMetricRow(
                            label: L10n.tr("Criterion / Exchange", locale: locale),
                            value: String(format: "%.0f dBA / %.0f dB", preferences.dosimeterStandard.criterionDB, preferences.dosimeterStandard.exchangeRateDB)
                        )
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if !storeManager.isPro {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .accessibilityHidden(true)
                        Text(L10n.tr("Live dose summary is free. Unlock Pro for full per-session NIOSH & OSHA PDF evidence breakdown.", locale: locale))
                            .font(.caption2)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                Divider()

                Text(L10n.tr("Informational estimate only — not a certified Type 1 or Type 2 sound level meter, an official NIOSH/OSHA occupational safety compliance instrument, or a medical hearing device.", locale: locale))
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textSecondary)
            }
        }
    }

    private func doseMetricRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption2)
                .foregroundStyle(ThemeColors.textSecondary)
            Spacer()
            Text(value)
                .font(AppTypography.captionBold)
                .foregroundStyle(ThemeColors.textPrimary)
        }
    }

    // MARK: - Microphone Calibration Offset (-15..+15 dB, 100% Free)

    private var calibrationCard: some View {
        @Bindable var bindablePrefs = preferences

        return CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(L10n.tr("Microphone Calibration", locale: locale))
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text(L10n.tr("Free", locale: locale))
                                .font(AppTypography.badge)
                                .foregroundStyle(ThemeColors.zoneQuiet)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(ThemeColors.zoneQuiet.opacity(0.15), in: Capsule())
                        }
                        Text(L10n.tr("Trim -15.0 to +15.0 dB against a reference meter.", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                    Text(String(format: "%+.1f dB", preferences.calibrationOffsetDB))
                        .font(AppTypography.metricValue)
                        .foregroundStyle(ThemeColors.brandPrimary)
                }

                Slider(
                    value: $bindablePrefs.calibrationOffsetDB,
                    in: AppConstants.minCalibrationOffsetDB...AppConstants.maxCalibrationOffsetDB,
                    step: 0.5
                ) {
                    Text(L10n.tr("Calibration Offset", locale: locale))
                }
                .tint(ThemeColors.brandPrimary)
                .onChange(of: preferences.calibrationOffsetDB) { _, newValue in
                    meterEngine.calibrationOffsetDB = newValue
                }

                HStack(spacing: 10) {
                    Button {
                        HapticEngine.selection()
                        preferences.calibrationOffsetDB = max(AppConstants.minCalibrationOffsetDB, preferences.calibrationOffsetDB - 0.5)
                        meterEngine.calibrationOffsetDB = preferences.calibrationOffsetDB
                    } label: {
                        Text("-0.5 dB")
                            .font(AppTypography.captionBold)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(ThemeColors.elevatedSurface, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        HapticEngine.selection()
                        preferences.calibrationOffsetDB = min(AppConstants.maxCalibrationOffsetDB, preferences.calibrationOffsetDB + 0.5)
                        meterEngine.calibrationOffsetDB = preferences.calibrationOffsetDB
                    } label: {
                        Text("+0.5 dB")
                            .font(AppTypography.captionBold)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(ThemeColors.elevatedSurface, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button {
                        HapticEngine.impact(.light)
                        preferences.resetCalibration()
                        meterEngine.calibrationOffsetDB = preferences.calibrationOffsetDB
                    } label: {
                        Text(L10n.tr("Reset to 0.0 dB", locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(abs(preferences.calibrationOffsetDB) < 0.01)
                }
            }
        }
    }

    // MARK: - Exceedance Event Log

    private var exceedanceLogCard: some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.tr("Exceedance Event Log", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    if !meterEngine.exceedanceEvents.isEmpty {
                        Button(L10n.tr("Clear", locale: locale)) {
                            HapticEngine.impact(.light)
                            meterEngine.exceedanceEvents.removeAll()
                        }
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.brandPrimary)
                    }
                }

                if !storeManager.canUseRoomMonitorAlerts() {
                    Text(L10n.tr("Upgrade to Pro to log real-time noise spikes above your chosen Room Monitor threshold.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                } else if meterEngine.exceedanceEvents.isEmpty {
                    Text(L10n.tr("No sound spikes above %.0f dB recorded yet in this session.", locale: locale, arguments: [preferences.monitorThresholdDB]))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                } else {
                    ForEach(meterEngine.exceedanceEvents.prefix(15)) { event in
                        HStack(spacing: 10) {
                            Circle()
                                .fill(ThemeColors.zoneExtreme)
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(format: "%.1f %@", event.peakDB, event.weighting.shortUnit))
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text(L10n.tr("Limit %.0f dB", locale: locale, arguments: [event.thresholdDB]))
                                    .font(.caption2)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                            Spacer()
                            Text(event.timestamp, format: .dateTime.hour().minute().second())
                                .font(AppTypography.monoDigit)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

    @MainActor
    private func toggleMonitoring() {
        if meterEngine.isRunning {
            meterEngine.stopMeter()
        } else if preferences.isDemoSignalEnabled || meterEngine.authorizationStatus == .denied {
            meterEngine.startDemoMode(scenario: preferences.demoScenario)
        } else {
            Task { @MainActor in
                await meterEngine.startLiveMeter(preferDemoIfDenied: true)
            }
        }
    }
}
