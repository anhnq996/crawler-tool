import SwiftData
import SwiftUI

public struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VCStoreManager.self) private var storeManager

    @State private var currentPage = 0

    public init() {}

    public var body: some View {
        let _ = preferences.selectedLanguageCode

        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(L10n.tr("Try Sample Video", locale: locale)) {
                        launchWithSampleVideo()
                    }
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.brandPrimary)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                TabView(selection: $currentPage) {
                    welcomePage.tag(0)
                    featuresPage.tag(1)
                    privacyPage.tag(2)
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
                    } else {
                        Button {
                            HapticEngine.success()
                            launchToCompress()
                        } label: {
                            Label(L10n.tr("Start Compressing Free", locale: locale), systemImage: "film.stack.fill")
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }

                        Button {
                            HapticEngine.impact(.light)
                            launchWithSampleVideo()
                        } label: {
                            Label(L10n.tr("Try Sample Video in Simulator", locale: locale), systemImage: "wand.and.stars")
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
                Image(systemName: "film.stack.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandPrimary)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Shrink Videos Locally. Zero Server Errors.", locale: locale))
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Compress 4K iPhone videos directly on your device for Discord, WhatsApp, and Email. Zero cloud uploads, zero accounts, and zero ads.", locale: locale))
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
            Text(L10n.tr("Honest Utility, Zero Dark Patterns", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(ThemeColors.textPrimary)

            onboardingRow(
                icon: "checkmark.seal.fill",
                color: ThemeColors.savingsEmerald,
                title: L10n.tr("Free Everyday Presets", locale: locale),
                detail: L10n.tr("Balanced HEVC, Discord < 10 MB, WhatsApp < 16 MB, and Email < 25 MB are free forever — no forced trials or video ads.", locale: locale)
            )
            onboardingRow(
                icon: "gauge.with.dots.needle.33percent",
                color: ThemeColors.brandPrimary,
                title: L10n.tr("Non-Bloating Bitrate Guard", locale: locale),
                detail: L10n.tr("See estimated output size and savings % before compressing, with orientation-safe hardware encoding that never inflates small clips.", locale: locale)
            )
            onboardingRow(
                icon: "lock.shield.fill",
                color: ThemeColors.brandAccent,
                title: L10n.tr("Pay Once Pro Option", locale: locale),
                detail: L10n.tr(
                    "Upgrade once (%@ Lifetime) via StoreKit 2 to unlock Multi-Video Batch Queue, Custom Target MB, and Storage Widgets.",
                    locale: locale,
                    arguments: [storeManager.lifetimePriceDisplay]
                )
            )
            Spacer()
        }
        .padding(24)
    }

    private var privacyPage: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle()
                    .fill(ThemeColors.savingsEmerald.opacity(0.16))
                    .frame(width: 112, height: 112)
                Image(systemName: "hand.raised.shield.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.savingsEmerald)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("100% On-Device Privacy", locale: locale))
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("All transcoding runs on your iPhone's hardware encoder with zero tracking and zero network uploads. Preserve GPS location and creation dates when saving back to Photos.", locale: locale))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            CardSurface {
                HStack(spacing: 12) {
                    Image(systemName: "wand.and.stars")
                        .foregroundStyle(ThemeColors.brandAccent)
                    Text(L10n.tr("Testing in Simulator? Tap Try Sample Video below to synthesize a local HD clip and compress it right away.", locale: locale))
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

    private func launchToCompress() {
        preferences.hasCompletedOnboarding = true
        VCSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
        router.selectedTab = .compress
    }

    private func launchWithSampleVideo() {
        preferences.hasCompletedOnboarding = true
        router.pendingAutoGenerateSample = true
        VCSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
        router.selectedTab = .compress
    }
}
