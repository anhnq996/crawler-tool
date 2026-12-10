import SwiftData
import SwiftUI

public struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VaultStoreManager.self) private var storeManager

    @State private var currentPage = 0

    public init() {}

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    OfflineBadgePill(text: L10n.tr("100% Offline · Zero Cloud", locale: locale))
                    Spacer()
                    Button(L10n.tr("Load Sample Docs", locale: locale)) {
                        launchWithSampleDocs()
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
                                withAnimation(.easeInOut(duration: 0.25)) {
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
                            startScanningNow()
                        } label: {
                            Label(L10n.tr("Scan First Document", locale: locale), systemImage: "doc.viewfinder.fill")
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }

                        Button {
                            HapticEngine.impact(.light)
                            launchWithSampleDocs()
                        } label: {
                            Text(L10n.tr("Explore with Sample Documents", locale: locale))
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
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(ThemeColors.brandPrimary.opacity(0.12))
                    .frame(width: 120, height: 120)
                Image(systemName: "doc.viewfinder.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Scan & Export Clean PDFs — Zero Ads, Zero Subscriptions Forced", locale: locale))
                    .font(.system(.title, design: .default).weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Capture crisp multi-page documents, apply Magic Color or Crisp filters, and export watermark-free PDFs up to 10 documents completely free offline.", locale: locale))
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
            Text(L10n.tr("Built Without Export Traps", locale: locale))
                .font(.system(.title2, design: .default).weight(.bold))
                .foregroundStyle(ThemeColors.textPrimary)

            onboardingRow(
                icon: "checkmark.seal.fill",
                color: ThemeColors.emeraldOffline,
                title: L10n.tr("Honest Free Tier · Zero Watermarks", locale: locale),
                detail: L10n.tr("Export clean multi-page PDFs, JPEGs, and text for up to 10 saved documents plus 3 OCR pages per document free forever.", locale: locale)
            )
            onboardingRow(
                icon: "doc.text.magnifyingglass",
                color: ThemeColors.amberSeal,
                title: L10n.tr("On-Device Apple Vision OCR", locale: locale),
                detail: L10n.tr("Search inside scanned contracts, invoices, and receipts across supported languages without uploading a single pixel.", locale: locale)
            )
            onboardingRow(
                icon: "signature",
                color: ThemeColors.brandPrimary,
                title: L10n.tr("Sign, Encrypt & Merge", locale: locale),
                detail: L10n.tr("Optional Pro Lifetime unlocks unlimited scans, Searchable OCR PDFs, password encryption, signature flattening, and Face ID lock.", locale: locale)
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
                    .fill(ThemeColors.emeraldOffline.opacity(0.14))
                    .frame(width: 112, height: 112)
                Image(systemName: "lock.shield.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.emeraldOffline)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Zero Cloud. Zero Accounts. File-Level Encryption.", locale: locale))
                    .font(.system(.title2, design: .default).weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Your scans are stored inside iOS complete-protection sandbox storage and processed exclusively on-device using CoreImage, Vision, and PDFKit.", locale: locale))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            CardSurface {
                HStack(spacing: 12) {
                    Image(systemName: "airplane")
                        .foregroundStyle(ThemeColors.emeraldOffline)
                        .accessibilityHidden(true)
                    Text(L10n.tr("Works 100% in Airplane Mode — no network calls, no analytics SDKs, no ads.", locale: locale))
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
                    .accessibilityHidden(true)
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

    private func startScanningNow() {
        preferences.hasCompletedOnboarding = true
        VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
        router.selectedTab = .library
        router.pendingScanTrigger = true
    }

    private func launchWithSampleDocs() {
        preferences.hasCompletedOnboarding = true
        DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
        VaultSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
        router.selectedTab = .library
    }
}
