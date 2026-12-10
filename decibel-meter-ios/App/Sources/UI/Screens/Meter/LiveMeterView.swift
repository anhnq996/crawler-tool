import Charts
import SwiftData
import SwiftUI
import UIKit

public struct LiveMeterView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(DMStoreManager.self) private var storeManager
    @Environment(AudioMeterEngine.self) private var meterEngine

    @Query(sort: \NoiseSession.startedAt, order: .reverse)
    private var sessions: [NoiseSession]

    @State private var showSessionLimitAlert = false

    public init() {}

    private var nonDemoSessionsCount: Int {
        sessions.filter { !$0.isDemo }.count
    }

    private var hasLiveStats: Bool {
        meterEngine.minDB > 0 || !meterEngine.liveHistoryPoints.isEmpty
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        inputSourceBanner

                        if let errorMessage = meterEngine.lastErrorMessage, !meterEngine.isRunning {
                            microphoneUnavailableBanner(message: errorMessage)
                        }

                        gaugeCard
                        safetyGuidanceCard
                        informationalDisclaimerCard
                        weightingAndResponseCard
                        metricsGridCard
                        liveTimelineChartCard
                        spectrumAndWaveformCard
                        recordingControlCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L10n.tr("Live Meter", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !storeManager.isPro {
                        Button {
                            HapticEngine.impact(.light)
                            router.showPaywall = true
                        } label: {
                            Label(L10n.tr("Pro", locale: locale), systemImage: "sparkles")
                                .font(AppTypography.captionBold)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(ThemeColors.brandPrimary.opacity(0.16), in: Capsule())
                        }
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        HapticEngine.impact(.light)
                        meterEngine.resetLiveStats()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .accessibilityLabel(L10n.tr("Reset Live Stats", locale: locale))

                    Button {
                        HapticEngine.impact(.medium)
                        toggleMeterPower()
                    } label: {
                        Image(systemName: meterEngine.isRunning ? "pause.circle.fill" : "play.circle.fill")
                            .font(.title3)
                            .foregroundStyle(meterEngine.isRunning ? ThemeColors.zoneLoud : ThemeColors.zoneQuiet)
                    }
                    .accessibilityLabel(
                        meterEngine.isRunning
                            ? L10n.tr("Pause Meter", locale: locale)
                            : L10n.tr("Start Meter", locale: locale)
                    )
                }
            }
            .alert(L10n.tr("Free Session Limit Reached", locale: locale), isPresented: $showSessionLimitAlert) {
                Button(L10n.tr("Unlock Unlimited Pro", locale: locale)) {
                    router.showPaywall = true
                }
                Button(L10n.tr("Manage History", locale: locale)) {
                    router.selectedTab = .history
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {}
            } message: {
                Text(L10n.tr("The free tier includes unlimited ad-free live metering and up to 5 saved sessions. Delete an older session or unlock Pro once for unlimited saves.", locale: locale))
            }
        }
    }

    // MARK: - Input Source & Demo Bar

    private var inputSourceBanner: some View {
        CardSurface(padding: 12, cornerRadius: 16) {
            HStack(spacing: 10) {
                Circle()
                    .fill(meterEngine.isRunning ? (meterEngine.isDemoMode ? ThemeColors.zoneLoud : ThemeColors.zoneQuiet) : ThemeColors.textSecondary.opacity(0.4))
                    .frame(width: 9, height: 9)

                VStack(alignment: .leading, spacing: 2) {
                    Text(inputStatusTitle)
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(inputStatusSubtitle)
                        .font(.caption2)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                if meterEngine.isDemoMode {
                    Menu {
                        ForEach(DemoSignalScenario.allCases) { scenario in
                            Button {
                                HapticEngine.selection()
                                preferences.demoScenario = scenario
                                meterEngine.startDemoMode(scenario: scenario)
                            } label: {
                                Label(
                                    scenario.localizedTitle(locale: locale),
                                    systemImage: preferences.demoScenario == scenario ? "checkmark.circle.fill" : scenario.sfSymbol
                                )
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: preferences.demoScenario.sfSymbol)
                            Text(L10n.tr("Signal", locale: locale))
                            Image(systemName: "chevron.down")
                                .font(.caption2)
                        }
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                    }
                }

                Button {
                    HapticEngine.impact(.light)
                    toggleDemoMode()
                } label: {
                    Text(meterEngine.isDemoMode ? L10n.tr("Use Mic", locale: locale) : L10n.tr("Demo Signal", locale: locale))
                        .font(AppTypography.captionBold)
                        .foregroundStyle(meterEngine.isDemoMode ? ThemeColors.textPrimary : ThemeColors.brandPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(ThemeColors.elevatedSurface, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var inputStatusTitle: String {
        if !meterEngine.isRunning {
            return L10n.tr("Meter Paused", locale: locale)
        }
        return meterEngine.isDemoMode
            ? L10n.tr("Demo Audio Generator Active", locale: locale)
            : L10n.tr("Live Microphone Active", locale: locale)
    }

    private var inputStatusSubtitle: String {
        if !meterEngine.isRunning {
            return L10n.tr("Tap Play or enable Demo Signal to measure.", locale: locale)
        }
        if meterEngine.isDemoMode {
            return preferences.demoScenario.localizedTitle(locale: locale)
        }
        let offsetText = String(format: "%+.1f dB", preferences.calibrationOffsetDB)
        return L10n.tr("On-device vDSP FFT · Calibration %@", locale: locale, arguments: [offsetText])
    }

    private func microphoneUnavailableBanner(message: String) -> some View {
        CardSurface(padding: 14, cornerRadius: 16, borderColor: ThemeColors.zoneLoud.opacity(0.5)) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "mic.slash.fill")
                        .foregroundStyle(ThemeColors.zoneLoud)
                    Text(message)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textPrimary)
                }
                HStack(spacing: 10) {
                    Button {
                        HapticEngine.impact(.light)
                        preferences.isDemoSignalEnabled = true
                        meterEngine.startDemoMode(scenario: preferences.demoScenario)
                    } label: {
                        Text(L10n.tr("Run Demo Signal", locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(ThemeColors.brandPrimary, in: Capsule())
                    }
                    if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                        Button {
                            openURL(settingsURL)
                        } label: {
                            Text(L10n.tr("Open iOS Settings", locale: locale))
                                .font(AppTypography.captionBold)
                                .foregroundStyle(ThemeColors.brandPrimary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(ThemeColors.elevatedSurface, in: Capsule())
                        }
                    }
                }
            }
        }
    }

    // MARK: - Interactive dB Gauge Card

    private var gaugeCard: some View {
        let zoneColor = ThemeColors.color(for: meterEngine.currentZone)

        return CardSurface(padding: 20, cornerRadius: 24) {
            VStack(spacing: 14) {
                HStack {
                    NoiseZoneBadge(zone: meterEngine.currentZone)
                    Spacer()
                    HStack(spacing: 6) {
                        Text(meterEngine.weighting.shortUnit)
                            .font(AppTypography.badge)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(ThemeColors.elevatedSurface, in: Capsule())
                        Text(meterEngine.responseSpeed.shortTitle(locale: locale))
                            .font(AppTypography.badge)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(ThemeColors.elevatedSurface, in: Capsule())
                    }
                    .foregroundStyle(ThemeColors.textSecondary)
                }

                DecibelArcGaugeView(
                    decibels: meterEngine.currentDB,
                    thresholdDB: preferences.monitorThresholdDB,
                    unit: meterEngine.weighting.shortUnit,
                    zoneColor: zoneColor,
                    calibrationOffsetDB: preferences.calibrationOffsetDB
                )
                .frame(height: 215)
            }
        }
    }

    // MARK: - OSHA / WHO Safety Guidance Card

    private var safetyGuidanceCard: some View {
        let zone = meterEngine.currentZone
        let color = ThemeColors.color(for: zone)
        let isAboveThreshold = meterEngine.isRunning && meterEngine.currentDB >= preferences.monitorThresholdDB

        return CardSurface(
            padding: 14,
            cornerRadius: 16,
            borderColor: isAboveThreshold ? ThemeColors.zoneExtreme.opacity(0.6) : nil
        ) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isAboveThreshold ? "exclamationmark.triangle.fill" : zone.sfSymbol)
                    .font(.title3)
                    .foregroundStyle(isAboveThreshold ? ThemeColors.zoneExtreme : color)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(zone.recommendedExposureText(locale: locale))
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)
                        Spacer()
                        Text(zone.thresholdRangeText)
                            .font(AppTypography.badge)
                            .foregroundStyle(color)
                    }
                    Text(zone.localizedGuidance(locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)

                    if isAboveThreshold {
                        Text(L10n.tr("Above monitor alert threshold (%.0f dB)", locale: locale, arguments: [preferences.monitorThresholdDB]))
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.zoneExtreme)
                            .padding(.top, 2)
                    }
                }
            }
        }
    }

    private var informationalDisclaimerCard: some View {
        CardSurface(padding: 12, cornerRadius: 14) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "info.circle.fill")
                    .font(.subheadline)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Indicative Acoustic Measurements Only", locale: locale))
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(L10n.tr("iPhone microphone readings are indicative estimates only — not a certified Type 1 or Type 2 sound level meter, an official NIOSH/OSHA occupational safety compliance instrument, or a medical hearing device.", locale: locale))
                        .font(.caption2)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Weighting & Response Speed Toggles

    private var weightingAndResponseCard: some View {
        CardSurface(padding: 14, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.tr("Frequency Weighting", locale: locale))
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    Text(meterEngine.weighting.shortUnit)
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.brandPrimary)
                }

                HStack(spacing: 8) {
                    ForEach(FrequencyWeighting.allCases) { item in
                        let selected = preferences.preferredWeighting == item
                        Button {
                            HapticEngine.selection()
                            preferences.preferredWeighting = item
                            meterEngine.weighting = item
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: item.sfSymbol)
                                    .font(.caption)
                                Text(item.shortUnit)
                                    .font(AppTypography.cardTitle)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .foregroundStyle(selected ? .white : ThemeColors.textPrimary)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(selected ? ThemeColors.brandPrimary : ThemeColors.elevatedSurface)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text(preferences.preferredWeighting.localizedDescription(locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)

                Divider()

                HStack(spacing: 10) {
                    Text(L10n.tr("Time Response", locale: locale))
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    HStack(spacing: 6) {
                        ForEach(MeterResponseSpeed.allCases) { speed in
                            let selected = preferences.preferredResponseSpeed == speed
                            Button {
                                HapticEngine.selection()
                                preferences.preferredResponseSpeed = speed
                                meterEngine.responseSpeed = speed
                            } label: {
                                Label(speed.localizedTitle(locale: locale), systemImage: speed.sfSymbol)
                                    .font(AppTypography.captionBold)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .foregroundStyle(selected ? .white : ThemeColors.textPrimary)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(selected ? ThemeColors.brandPrimary : ThemeColors.elevatedSurface)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: - MIN / AVG / MAX / LAeq Grid

    private var metricsGridCard: some View {
        let columns = [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]

        return LazyVGrid(columns: columns, spacing: 10) {
            metricTile(
                title: L10n.tr("MIN", locale: locale),
                value: hasLiveStats ? String(format: "%.1f", meterEngine.minDB) : "--",
                unit: meterEngine.weighting.shortUnit,
                accent: ThemeColors.zoneQuiet
            )
            metricTile(
                title: L10n.tr("AVG", locale: locale),
                value: hasLiveStats ? String(format: "%.1f", meterEngine.avgDB) : "--",
                unit: meterEngine.weighting.shortUnit,
                accent: ThemeColors.brandAccent
            )
            metricTile(
                title: L10n.tr("MAX", locale: locale),
                value: hasLiveStats ? String(format: "%.1f", meterEngine.maxDB) : "--",
                unit: meterEngine.weighting.shortUnit,
                accent: ThemeColors.zoneHazardous
            )
            metricTile(
                title: L10n.tr("LAeq", locale: locale),
                value: hasLiveStats ? String(format: "%.1f", meterEngine.laeqDB) : "--",
                unit: L10n.tr("Energy Avg", locale: locale),
                accent: ThemeColors.brandPrimary
            )
        }
    }

    private func metricTile(title: String, value: String, unit: String, accent: Color) -> some View {
        CardSurface(padding: 14, cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(title)
                        .font(AppTypography.captionBold)
                        .foregroundStyle(ThemeColors.textSecondary)
                    Spacer()
                    Circle()
                        .fill(accent)
                        .frame(width: 7, height: 7)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value)
                        .font(AppTypography.metricValue)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(unit)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(1)
                }
            }
        }
    }

    // MARK: - Live Scrolling Swift Charts Timeline

    private var liveTimelineChartCard: some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.tr("Real-Time dB Timeline", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    Text(L10n.tr("Threshold %.0f dB", locale: locale, arguments: [preferences.monitorThresholdDB]))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.zoneLoud)
                }

                if meterEngine.liveHistoryPoints.isEmpty {
                    Text(L10n.tr("Start Live Meter or Demo Signal to plot scrolling decibel history.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 130, alignment: .center)
                } else {
                    Chart {
                        ForEach(meterEngine.liveHistoryPoints) { point in
                            AreaMark(
                                x: .value("Time", point.elapsedSeconds),
                                yStart: .value("Floor", AppConstants.minDisplayDB),
                                yEnd: .value("dB", point.decibels)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        ThemeColors.brandPrimary.opacity(0.32),
                                        ThemeColors.brandPrimary.opacity(0.02)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .interpolationMethod(.catmullRom)

                            LineMark(
                                x: .value("Time", point.elapsedSeconds),
                                y: .value("dB", point.decibels)
                            )
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                            .interpolationMethod(.catmullRom)
                        }

                        RuleMark(y: .value("Threshold", preferences.monitorThresholdDB))
                            .foregroundStyle(ThemeColors.zoneLoud.opacity(0.85))
                            .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                    }
                    .chartYScale(domain: AppConstants.minDisplayDB...AppConstants.maxDisplayDB)
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: 4)) { value in
                            AxisGridLine()
                            AxisValueLabel {
                                if let secs = value.as(Double.self) {
                                    Text(String(format: "%.0fs", secs))
                                }
                            }
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading, values: [30, 50, 70, 90, 110])
                    }
                    .frame(height: 155)
                }
            }
        }
    }

    // MARK: - Live Waveform & 9-Band Octave FFT Spectrum

    private var spectrumAndWaveformCard: some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(L10n.tr("Waveform & 9-Band FFT Spectrum", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    Text("63 Hz – 16 kHz")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                }

                // Live waveform capsule strip
                HStack(alignment: .center, spacing: 3) {
                    ForEach(Array(meterEngine.waveformBars.enumerated()), id: \.offset) { _, level in
                        Capsule(style: .continuous)
                            .fill(ThemeColors.color(for: meterEngine.currentZone).opacity(0.85))
                            .frame(maxWidth: .infinity)
                            .frame(height: max(5, CGFloat(level) * 38))
                    }
                }
                .frame(height: 40)
                .padding(.horizontal, 4)
                .padding(.vertical, 6)
                .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)

                // 9-Band Octave Spectrum Chart
                Chart(meterEngine.bandLevels) { band in
                    BarMark(
                        x: .value("Band", band.label),
                        yStart: .value("Floor", AppConstants.minDisplayDB),
                        yEnd: .value("dB", band.decibels)
                    )
                    .foregroundStyle(ThemeColors.color(for: NoiseExposureZone.from(decibels: band.decibels)))
                    .cornerRadius(5)
                }
                .chartYScale(domain: AppConstants.minDisplayDB...AppConstants.maxDisplayDB)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [30, 60, 90, 120])
                }
                .frame(height: 135)
            }
        }
    }

    // MARK: - Record & Save Session Bar

    private var recordingControlCard: some View {
        CardSurface(
            padding: 16,
            cornerRadius: 18,
            borderColor: meterEngine.isRecordingSession ? ThemeColors.zoneExtreme.opacity(0.65) : nil
        ) {
            VStack(spacing: 12) {
                if meterEngine.isRecordingSession {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(ThemeColors.zoneExtreme)
                            .frame(width: 10, height: 10)
                        Text(L10n.tr("Recording Session", locale: locale))
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(ThemeColors.textPrimary)
                        Spacer()
                        Text(AcousticTimeFormatting.timerString(seconds: meterEngine.recordedDurationSeconds))
                            .font(AppTypography.monoDigit)
                            .foregroundStyle(ThemeColors.zoneExtreme)
                    }

                    HStack(spacing: 10) {
                        Button(role: .destructive) {
                            HapticEngine.impact(.light)
                            meterEngine.cancelRecordingSession()
                        } label: {
                            Text(L10n.tr("Discard", locale: locale))
                                .font(AppTypography.cardTitle)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            HapticEngine.success()
                            router.showSaveSessionSheet = true
                        } label: {
                            Label(L10n.tr("Stop & Save", locale: locale), systemImage: "stop.circle.fill")
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(ThemeColors.zoneExtreme, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    Button {
                        HapticEngine.impact(.medium)
                        if storeManager.canSaveSession(currentNonDemoCount: nonDemoSessionsCount) {
                            meterEngine.startRecordingSession()
                        } else {
                            showSessionLimitAlert = true
                        }
                    } label: {
                        Label(L10n.tr("Record & Save Session", locale: locale), systemImage: "record.circle")
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                HStack {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.zoneQuiet)
                    if storeManager.isPro {
                        Text(L10n.tr("0 Ads · Pro Unlimited Saved Sessions", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    } else {
                        Text(
                            L10n.tr(
                                "0 Ads · Free Live Meter · %lld/%lld saved sessions",
                                locale: locale,
                                arguments: [nonDemoSessionsCount, AppConstants.freeSessionLimit]
                            )
                        )
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                }
            }
        }
    }

    // MARK: - Actions

    @MainActor
    private func toggleMeterPower() {
        if meterEngine.isRunning {
            meterEngine.stopMeter()
        } else if preferences.isDemoSignalEnabled || meterEngine.authorizationStatus == .denied {
            meterEngine.startDemoMode(scenario: preferences.demoScenario)
        } else {
            Task { @MainActor in
                await meterEngine.startLiveMeter(preferDemoIfDenied: false)
            }
        }
    }

    @MainActor
    private func toggleDemoMode() {
        if meterEngine.isDemoMode {
            preferences.isDemoSignalEnabled = false
            Task { @MainActor in
                await meterEngine.startLiveMeter(preferDemoIfDenied: false)
            }
        } else {
            preferences.isDemoSignalEnabled = true
            meterEngine.startDemoMode(scenario: preferences.demoScenario)
        }
    }
}

// MARK: - Custom Acoustic Arc Gauge

private struct DecibelArcGaugeView: View {
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let decibels: Double
    let thresholdDB: Double
    let unit: String
    let zoneColor: Color
    let calibrationOffsetDB: Double

    private let sweepFraction: Double = 240.0 / 360.0

    var body: some View {
        let normalized = AcousticDSP.normalizedDB(decibels)
        let thresholdNormalized = AcousticDSP.normalizedDB(thresholdDB)

        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let ringSize = max(140, size - 16)
            let radius = ringSize / 2
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2 + 6)
            let markerRadians = (150.0 + thresholdNormalized * 240.0) * .pi / 180.0
            let markerPoint = CGPoint(
                x: center.x + radius * CGFloat(cos(markerRadians)),
                y: center.y + radius * CGFloat(sin(markerRadians))
            )

            ZStack {
                Circle()
                    .trim(from: 0, to: sweepFraction)
                    .stroke(
                        ThemeColors.elevatedSurface,
                        style: StrokeStyle(lineWidth: 16, lineCap: .round)
                    )
                    .rotationEffect(.degrees(150))
                    .frame(width: ringSize, height: ringSize)
                    .position(center)

                Circle()
                    .trim(from: 0, to: max(0.015, normalized * sweepFraction))
                    .stroke(
                        AngularGradient(
                            colors: [
                                ThemeColors.zoneQuiet,
                                ThemeColors.zoneModerate,
                                ThemeColors.zoneLoud,
                                ThemeColors.zoneHazardous,
                                ThemeColors.zoneExtreme
                            ],
                            center: .center,
                            startAngle: .degrees(0),
                            endAngle: .degrees(240)
                        ),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round)
                    )
                    .rotationEffect(.degrees(150))
                    .frame(width: ringSize, height: ringSize)
                    .position(center)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: normalized)

                // Threshold reference marker on arc
                Circle()
                    .fill(ThemeColors.zoneLoud)
                    .frame(width: 10, height: 10)
                    .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                    .position(markerPoint)

                VStack(spacing: 4) {
                    Text(String(format: "%.1f", decibels))
                        .font(AppTypography.meterHero)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .contentTransition(.numericText())

                    Text(unit)
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(zoneColor)

                    if abs(calibrationOffsetDB) >= 0.05 {
                        Text(L10n.tr("Cal %@", locale: locale, arguments: [String(format: "%+.1f dB", calibrationOffsetDB)]))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
                .position(center)

                HStack {
                    Text("20 dB")
                    Spacer()
                    Text("130 dB")
                }
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ThemeColors.textSecondary)
                .frame(width: ringSize + 8)
                .position(x: center.x, y: center.y + radius * 0.72)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.tr("Sound Level Gauge", locale: locale))
        .accessibilityValue(String(format: "%.1f %@", decibels, unit))
    }
}

// MARK: - Save Recorded Session Sheet

public struct SaveSessionSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(DMStoreManager.self) private var storeManager
    @Environment(AudioMeterEngine.self) private var meterEngine

    @Query(sort: \NoiseSession.startedAt, order: .reverse)
    private var sessions: [NoiseSession]

    @State private var title: String = ""
    @State private var locationLabel: String = ""
    @State private var selectedPreset: AcousticEnvironmentPreset = .custom
    @State private var notes: String = ""

    public init() {}

    private var nonDemoSessionsCount: Int {
        sessions.filter { !$0.isDemo }.count
    }

    private var canSave: Bool {
        storeManager.canSaveSession(currentNonDemoCount: nonDemoSessionsCount)
    }

    public var body: some View {
        NavigationStack {
            Form {
                if !canSave {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            Label(L10n.tr("Free Limit Reached (5/5 Saved Sessions)", locale: locale), systemImage: "lock.fill")
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(ThemeColors.zoneLoud)
                            Text(L10n.tr("Unlock DecibelLab Pro once (%@ Lifetime) for unlimited session logs, PDF Evidence Reports, and Monitor alerts.", locale: locale, arguments: [storeManager.lifetimePriceDisplay]))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                            Button {
                                HapticEngine.impact(.light)
                                router.pendingPaywallAfterSheetDismiss = true
                                router.showSaveSessionSheet = false
                            } label: {
                                Text(L10n.tr("Unlock Unlimited Pro", locale: locale))
                                    .font(AppTypography.cardTitle)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section(L10n.tr("Session Summary", locale: locale)) {
                    HStack {
                        Text(L10n.tr("Duration", locale: locale))
                        Spacer()
                        Text(AcousticTimeFormatting.timerString(seconds: meterEngine.recordedDurationSeconds))
                            .font(AppTypography.monoDigit)
                    }
                    HStack {
                        Text("LAeq")
                        Spacer()
                        Text(String(format: "%.1f %@", meterEngine.recordingLAeqDB, meterEngine.weighting.shortUnit))
                            .font(AppTypography.monoDigit)
                    }
                    HStack {
                        Text(L10n.tr("Peak Max", locale: locale))
                        Spacer()
                        Text(String(format: "%.1f %@", meterEngine.recordingMaxDB, meterEngine.weighting.shortUnit))
                            .font(AppTypography.monoDigit)
                    }
                }

                Section(L10n.tr("Details", locale: locale)) {
                    TextField(L10n.tr("Session Title", locale: locale), text: $title)
                    TextField(L10n.tr("Location (e.g., Baby Nursery, Living Room)", locale: locale), text: $locationLabel)
                    Picker(L10n.tr("Environment Preset", locale: locale), selection: $selectedPreset) {
                        ForEach(AcousticEnvironmentPreset.allCases) { preset in
                            Text(preset.localizedTitle(locale: locale)).tag(preset)
                        }
                    }
                    TextField(L10n.tr("Notes (optional)", locale: locale), text: $notes, axis: .vertical)
                        .lineLimit(3...5)
                }
            }
            .navigationTitle(L10n.tr("Save Noise Session", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Discard", locale: locale), role: .destructive) {
                        meterEngine.cancelRecordingSession()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("Save", locale: locale)) {
                        saveSession()
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                selectedPreset = preferences.monitorPreset
                if title.isEmpty {
                    title = preferences.monitorPreset.localizedTitle(locale: locale)
                }
            }
        }
    }

    private func saveSession() {
        let saved = meterEngine.finishAndSaveSession(
            title: title,
            locationLabel: locationLabel,
            preset: selectedPreset,
            notes: notes,
            into: modelContext
        )
        if saved != nil {
            HapticEngine.success()
            DMSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
            router.selectedTab = .history
        }
        dismiss()
    }
}
