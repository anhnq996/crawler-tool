import SwiftData
import SwiftUI

public struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CLStoreManager.self) private var storeManager
    @Environment(CameraRecorderEngine.self) private var cameraEngine
    @Environment(VoiceTrackingEngine.self) private var voiceEngine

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
                    Button(L10n.tr("Try Demo Studio", locale: locale)) {
                        HapticEngine.impact(.light)
                        launchWithDemoStudio()
                    }
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .disabled(isStarting)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                TabView(selection: $currentPage) {
                    welcomePage.tag(0)
                    workflowPage.tag(1)
                    privacyPermissionsPage.tag(2)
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
                                await startWithPermissions()
                            }
                        } label: {
                            Label(L10n.tr("Enable Camera & Mic", locale: locale), systemImage: "video.badge.checkmark")
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .disabled(isStarting)

                        Button {
                            HapticEngine.impact(.light)
                            launchWithDemoStudio()
                        } label: {
                            Text(L10n.tr("Start with Demo Camera Preview", locale: locale))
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
                Image(systemName: "text.viewfinder")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandPrimary)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Natural Eye Contact. Zero Ads.", locale: locale))
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Prompt your script right beside the camera lens, record 1080p HD video, and save every take locally — free forever with zero ads or forced subscriptions.", locale: locale))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .padding(.horizontal, 8)
            }
            Spacer()
        }
        .padding(24)
    }

    private var workflowPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text(L10n.tr("Built for Creators & Presenters", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(ThemeColors.textPrimary)

            onboardingRow(
                icon: "speedometer",
                color: ThemeColors.brandAccent,
                title: L10n.tr("Precision 1 WPM & Live Overlay", locale: locale),
                detail: L10n.tr("Dial speed in 1 WPM steps (60–260 WPM), font size, opacity, margins, and focal guide live without leaving the camera.", locale: locale)
            )
            onboardingRow(
                icon: "waveform.badge.mic",
                color: ThemeColors.voiceEmerald,
                title: L10n.tr("On-Device Voice Sync", locale: locale),
                detail: L10n.tr("Matches your spoken words in real time with fuzzy lookahead and pauses automatically when you pause.", locale: locale)
            )
            onboardingRow(
                icon: "doc.badge.plus",
                color: ThemeColors.cueAmber,
                title: L10n.tr("Reliable Local File Import", locale: locale),
                detail: L10n.tr("Import .txt, .md, .rtf, and .pdf scripts straight from Files or iCloud Drive — zero fragile Dropbox dependencies.", locale: locale)
            )
            Spacer()
        }
        .padding(24)
    }

    private var privacyPermissionsPage: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle()
                    .fill(ThemeColors.voiceEmerald.opacity(0.16))
                    .frame(width: 112, height: 112)
                Image(systemName: "lock.shield.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.voiceEmerald)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("100% On-Device Video & Speech", locale: locale))
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("CueLens records video and runs Speech Recognition strictly on your iPhone. Zero accounts, zero cloud uploads, and takes always save locally for free.", locale: locale))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            CardSurface {
                HStack(spacing: 12) {
                    Image(systemName: "camera.metering.center.weighted")
                        .foregroundStyle(ThemeColors.brandPrimary)
                    Text(L10n.tr("On iOS Simulator or without camera access, Demo Camera Preview lets you test scrolling, countdowns, and takes offline.", locale: locale))
                        .font(AppTypography.caption)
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
    private func startWithPermissions() async {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        let prefs = preferences
        let context = modelContext
        let camEngine = cameraEngine
        let spEngine = voiceEngine
        let store = storeManager
        let appRouter = router

        prefs.hasRequestedPermissions = true
        prefs.isDemoCameraEnabled = false

        let camMicOK = await camEngine.requestCameraAndMicrophonePermissions()
        _ = await spEngine.requestSpeechAuthorization()

        if !camMicOK {
            prefs.isDemoCameraEnabled = true
        }

        await camEngine.startPreviewSession(
            position: prefs.preferredCameraLens,
            resolution: prefs.preferredResolution,
            preferDemoIfUnavailable: true
        )
        DemoScriptSeeder.seedIfNeeded(into: context, locale: prefs.effectiveLocale)
        CLSyncService.syncAll(preferences: prefs, isPro: store.isPro, modelContext: context)

        prefs.hasCompletedOnboarding = true
        appRouter.selectedTab = .scripts
    }

    @MainActor
    private func launchWithDemoStudio() {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        preferences.isDemoCameraEnabled = true
        cameraEngine.activateDemoCameraMode()
        DemoScriptSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
        CLSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
        preferences.hasCompletedOnboarding = true
        router.selectedTab = .studio
    }
}
