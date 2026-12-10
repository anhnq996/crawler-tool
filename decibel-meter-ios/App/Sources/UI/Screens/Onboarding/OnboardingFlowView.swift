import SwiftData
import SwiftUI

public struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(DMStoreManager.self) private var storeManager
    @Environment(AudioMeterEngine.self) private var meterEngine

    @State private var currentPage = 0
    @State private var isStarting = false

    public init() {}

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(L10n.tr("Try Demo Signal", locale: locale)) {
                        HapticEngine.impact(.light)
                        launchWithDemoSignal()
                    }
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .disabled(isStarting)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                TabView(selection: $currentPage) {
                    welcomePage.tag(0)
                    featuresPage.tag(1)
                    microphonePrivacyPage.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))

                VStack(spacing: 12) {
                    if currentPage < 2 {
                        Button {
                            HapticEngine.impact(.light)
                            if reduceMotion {
                                currentPage += 1
                            } else {
                                withAnimation {
                                    currentPage += 1
                                }
                            }
                        } label: {
                            Text(L10n.tr("Continue", locale: locale))
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .disabled(isStarting)
                    } else {
                        Button {
                            HapticEngine.success()
                            Task { @MainActor in
                                await startWithMicrophonePermission()
                            }
                        } label: {
                            Label(L10n.tr("Enable Microphone & Start", locale: locale), systemImage: "mic.fill")
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .disabled(isStarting)

                        Button {
                            HapticEngine.impact(.light)
                            launchWithDemoSignal()
                        } label: {
                            Text(L10n.tr("Start with Demo Audio Signal", locale: locale))
                                .font(AppTypography.cardTitle)
                                .foregroundStyle(ThemeColors.textPrimary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(ThemeColors.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
                                )
                        }
                        .disabled(isStarting)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
            }
        }
    }

    private var welcomePage: some View {
        VStack(spacing: 24) {
            Spacer()
            ZStack {
                Circle()
                    .fill(ThemeColors.brandPrimary.opacity(0.16))
                    .frame(width: 120, height: 120)
                Image(systemName: "waveform.circle.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Calibrated Decibel Meter. Zero Ads.", locale: locale))
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Measure live sound pressure with real A/C/Z frequency weighting, Fast/Slow averaging, and an octave spectrum analyzer — free forever with zero banners or tracking.", locale: locale))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .padding(.horizontal, 8)
            }
            Spacer()
        }
        .padding(24)
    }

    private var featuresPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text(L10n.tr("Built for Accuracy & Honest Pricing", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(ThemeColors.textPrimary)

            onboardingRow(
                icon: "gauge.with.dots.needle.67percent",
                color: ThemeColors.zoneQuiet,
                title: L10n.tr("Live Meter Free Forever", locale: locale),
                detail: L10n.tr("Real-time dBA, dBC, and dBZ readings, 9-band FFT spectrum, and -15 to +15 dB calibration work free with zero ads.", locale: locale)
            )
            onboardingRow(
                icon: "bell.badge.waveform.fill",
                color: ThemeColors.brandPrimary,
                title: L10n.tr("Baby, Sleep & Neighbor Monitor", locale: locale),
                detail: L10n.tr("Track exceedance spikes and 8-hour NIOSH/OSHA daily noise dose for nurseries, bedrooms, studios, and noise logs.", locale: locale)
            )
            onboardingRow(
                icon: "doc.richtext.fill",
                color: ThemeColors.zoneLoud,
                title: L10n.tr("Pay Once. Keep Forever.", locale: locale),
                detail: L10n.tr("Optional %@ Lifetime unlock for PDF Noise Evidence Reports, unlimited sessions, custom alerts, and Widgets — verified by StoreKit 2.", locale: locale, arguments: [storeManager.lifetimePriceDisplay])
            )
            Spacer()
        }
        .padding(24)
    }

    private var microphonePrivacyPage: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle()
                    .fill(ThemeColors.zoneQuiet.opacity(0.16))
                    .frame(width: 112, height: 112)
                Image(systemName: "lock.shield.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.zoneQuiet)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("100% On-Device Audio Privacy", locale: locale))
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("DecibelLab uses your microphone only to compute live decibel levels in memory. Zero audio is ever recorded, saved as audio files, or sent to any server.", locale: locale))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            CardSurface {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        Image(systemName: "waveform.path.ecg")
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .accessibilityHidden(true)
                        Text(L10n.tr("On iOS Simulator or without mic permission, Demo Audio Signal lets you test every chart, alert, and PDF report offline.", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Divider()
                    Text(L10n.tr("iPhone microphone readings are indicative estimates only — not a certified Type 1 or Type 2 sound level meter, an official NIOSH/OSHA occupational safety compliance instrument, or a medical hearing device.", locale: locale))
                        .font(.caption2)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }
            Spacer()
        }
        .padding(24)
    }

    private func onboardingRow(icon: String, color: Color, title: String, detail: String) -> some View {
        CardSurface(padding: 14, cornerRadius: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(color)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(detail)
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    @MainActor
    private func startWithMicrophonePermission() async {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        let prefs = preferences
        let context = modelContext
        let engine = meterEngine
        let store = storeManager
        let appRouter = router

        prefs.hasRequestedMicrophonePermission = true
        prefs.isDemoSignalEnabled = false
        _ = await engine.requestMicrophonePermission()
        engine.syncFromPreferences(prefs)
        engine.monitorAlertsEnabled = store.canUseRoomMonitorAlerts()
        await engine.startLiveMeter(preferDemoIfDenied: true)
        if engine.isDemoMode {
            prefs.isDemoSignalEnabled = true
        }
        DemoDataSeeder.seedIfNeeded(into: context, locale: prefs.effectiveLocale)
        DMSyncService.syncAll(preferences: prefs, isPro: store.isPro, modelContext: context)
        prefs.hasCompletedOnboarding = true
        appRouter.selectedTab = .meter
    }

    @MainActor
    private func launchWithDemoSignal() {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        preferences.isDemoSignalEnabled = true
        DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
        meterEngine.syncFromPreferences(preferences)
        meterEngine.monitorAlertsEnabled = storeManager.canUseRoomMonitorAlerts()
        meterEngine.startDemoMode(scenario: preferences.demoScenario)
        DMSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
        preferences.hasCompletedOnboarding = true
        router.selectedTab = .meter
    }
}
