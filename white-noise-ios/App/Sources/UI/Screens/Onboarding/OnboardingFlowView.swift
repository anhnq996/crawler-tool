import SwiftData
import SwiftUI

public struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(HDStoreManager.self) private var storeManager
    @Environment(SleepAudioEngine.self) private var audioEngine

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
                    Button(L10n.tr("Skip", locale: locale)) {
                        HapticEngine.impact(.light)
                        Task { @MainActor in
                            await completeOnboarding(startPlayback: false)
                        }
                    }
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.brandTint)
                    .disabled(isStarting)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                TabView(selection: $currentPage) {
                    welcomePage.tag(0)
                    featuresPage.tag(1)
                    reliabilityPage.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .indexViewStyle(.page(backgroundDisplayMode: .always))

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
                                await completeOnboarding(startPlayback: true)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if isStarting {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Label(L10n.tr("Start Playing Pink Noise", locale: locale), systemImage: "play.fill")
                                }
                            }
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .disabled(isStarting)

                        Button {
                            HapticEngine.impact(.light)
                            Task { @MainActor in
                                await completeOnboarding(startPlayback: false)
                            }
                        } label: {
                            Text(L10n.tr("Explore Mixer First", locale: locale))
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
        ScrollView {
            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .fill(ThemeColors.brandPrimary.opacity(0.18))
                        .frame(width: 120, height: 120)
                    Image(systemName: "moon.stars.fill")
                        .font(.largeTitle.weight(.semibold))
                        .imageScale(.large)
                        .foregroundStyle(ThemeColors.brandTint)
                }

                VStack(spacing: 12) {
                    Text(L10n.tr("Pure Procedural Sleep Audio. Zero Loops.", locale: locale))
                        .font(.system(.title, design: .rounded).weight(.bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textPrimary)

                    Text(L10n.tr("HushDrift synthesizes White, Pink, Brown, Green, Fan, Rain, Surf, Cabin, and Womb audio in real time via AVAudioEngine — zero audio gaps, zero ads, and zero servers.", locale: locale))
                        .font(AppTypography.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .padding(.horizontal, 8)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .containerRelativeFrame(.vertical, alignment: .center)
        }
        .scrollIndicators(.hidden)
    }

    private var featuresPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(L10n.tr("Designed for Deep Sleep & Fair Pricing", locale: locale))
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)

                onboardingRow(
                    icon: "waveform.path",
                    color: ThemeColors.statusActive,
                    title: L10n.tr("Free Generator + Full Timer Forever", locale: locale),
                    detail: L10n.tr("Play any of the 9 real-time procedural generators with smooth fade-in/fade-out sleep timer and 0 ads forever.", locale: locale)
                )
                onboardingRow(
                    icon: "slider.horizontal.3",
                    color: ThemeColors.brandTint,
                    title: L10n.tr("6-Layer Mixer & Biquad Tone EQ", locale: locale),
                    detail: L10n.tr("Upgrade once to blend up to 6 simultaneous channels with per-layer volume, 3-band EQ, and Baby & Tinnitus presets.", locale: locale)
                )
                onboardingRow(
                    icon: "checkmark.seal.fill",
                    color: ThemeColors.statusWarning,
                    title: L10n.tr("Pay Once. Never Lose Your Unlock.", locale: locale),
                    detail: L10n.tr(
                        "Optional %@ Lifetime unlock (or %@/yr) verified natively via StoreKit 2 with zero server license checks.",
                        locale: locale,
                        arguments: [storeManager.lifetimePriceDisplay, storeManager.annualPriceDisplay]
                    )
                )
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerRelativeFrame(.vertical, alignment: .center)
        }
        .scrollIndicators(.hidden)
    }

    private var reliabilityPage: some View {
        ScrollView {
            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .fill(ThemeColors.statusActive.opacity(0.16))
                        .frame(width: 112, height: 112)
                    Image(systemName: "airplane.circle.fill")
                        .font(.largeTitle.weight(.semibold))
                        .imageScale(.large)
                        .foregroundStyle(ThemeColors.statusActive)
                }

                VStack(spacing: 12) {
                    Text(L10n.tr("100% Offline & Bedside Reliable", locale: locale))
                        .font(.system(.title2, design: .rounded).weight(.bold))
                        .foregroundStyle(ThemeColors.textPrimary)
                        .multilineTextAlignment(.center)

                    Text(L10n.tr("Runs through the night in the background with Lock Screen controls, automatic headphone-unplug pause, and instant startup on flights or off-grid trips.", locale: locale))
                        .font(AppTypography.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textSecondary)
                }

                CardSurface {
                    HStack(spacing: 12) {
                        Image(systemName: "lock.shield.fill")
                            .foregroundStyle(ThemeColors.brandTint)
                        Text(L10n.tr("Zero account sign-in, zero tracking SDKs, and full local JSON backup for your custom sound mixes.", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .containerRelativeFrame(.vertical, alignment: .center)
        }
        .scrollIndicators(.hidden)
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
    private func completeOnboarding(startPlayback: Bool) async {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        let prefs = preferences
        let context = modelContext
        let engine = audioEngine
        let store = storeManager
        let appRouter = router

        PresetCatalogSeeder.seedBuiltInPresetsIfNeeded(into: context, locale: prefs.effectiveLocale)
        PresetCatalogSeeder.seedSampleSleepSessionsIfNeeded(into: context, locale: prefs.effectiveLocale)
        await store.refreshEntitlements()

        engine.syncFromPreferences(prefs)
        if startPlayback {
            _ = engine.toggleSound(.pinkNoise, allowStacking: false)
        }
        HDSyncService.syncAll(engine: engine, isPro: store.isPro, modelContext: context)

        // Mutate hasCompletedOnboarding strictly AFTER all awaits finish.
        prefs.hasCompletedOnboarding = true
        appRouter.selectedTab = .mixer
    }
}
