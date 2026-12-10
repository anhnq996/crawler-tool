import SwiftData
import SwiftUI

public struct OnboardingFlowView: View {
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(TVDiscoveryService.self) private var discoveryService
    @Environment(TVConnectionManager.self) private var connectionManager
    @Environment(TVStoreManager.self) private var storeManager

    @State private var currentPage = 0

    public init() {}

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(L10n.tr("Try Demo TV", locale: locale)) {
                        HapticEngine.impact(.light)
                        launchWithDemoTV()
                    }
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.brandPrimary)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                TabView(selection: $currentPage) {
                    welcomePage.tag(0)
                    featuresPage.tag(1)
                    localNetworkPage.tag(2)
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
                            scanForRealTV()
                        } label: {
                            Label(L10n.tr("Scan Wi-Fi for My TV", locale: locale), systemImage: "dot.radiowaves.left.and.right")
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }

                        Button {
                            HapticEngine.impact(.light)
                            launchWithDemoTV()
                        } label: {
                            Text(L10n.tr("Start with Interactive Demo TV", locale: locale))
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
                Image(systemName: "appletvremote.gen4.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Control Your TV Without Ads or Subscriptions", locale: locale))
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Pair with your Samsung, LG, or Roku TV over home Wi-Fi and test every core remote button free before you ever consider upgrading.", locale: locale))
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
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Text(L10n.tr("Built Around What Other Remotes Break", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(ThemeColors.textPrimary)

            onboardingRow(
                icon: "checkmark.seal.fill",
                color: ThemeColors.statusConnected,
                title: L10n.tr("Try Before You Pay", locale: locale),
                detail: L10n.tr("Power, Volume, Channels, D-Pad, Back, Home, and Media controls work free on your primary TV — zero ads.", locale: locale)
            )
            onboardingRow(
                icon: "keyboard.fill",
                color: ThemeColors.brandPrimary,
                title: L10n.tr("Fast Keyboard & Swipe Touchpad", locale: locale),
                detail: L10n.tr("Paste movie titles straight from your iPhone clipboard instead of hunting letter-by-letter on TV.", locale: locale)
            )
            onboardingRow(
                icon: "lock.shield.fill",
                color: ThemeColors.brandAccent,
                title: L10n.tr("Lifetime Purchase That Stays Yours", locale: locale),
                detail: L10n.tr("Optional one-time Pro unlock backed directly by Apple StoreKit 2 — never forgotten after updates.", locale: locale)
            )
            Spacer()
        }
        .padding(24)
    }

    private var localNetworkPage: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle()
                    .fill(ThemeColors.brandAccent.opacity(0.16))
                    .frame(width: 112, height: 112)
                Image(systemName: "wifi.router.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandAccent)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("100% Local Wi-Fi Control", locale: locale))
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("When iOS asks for Local Network permission, tap Allow so BeamRemote can talk directly to TVs on your Wi-Fi. No cloud servers, no tracking.", locale: locale))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            CardSurface {
                HStack(spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .accessibilityHidden(true)
                    Text(L10n.tr("Make sure your iPhone and Smart TV are connected to the same Wi-Fi network.", locale: locale))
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

    private func scanForRealTV() {
        preferences.hasRequestedLocalNetwork = true
        preferences.hasCompletedOnboarding = true
        DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
        TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
        router.selectedTab = .devices
        discoveryService.startScan()
    }

    private func launchWithDemoTV() {
        preferences.hasCompletedOnboarding = true
        DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)

        let descriptor = FetchDescriptor<TVDevice>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]
        )
        let devices = (try? modelContext.fetch(descriptor)) ?? []
        if let demo = devices.first(where: \.isDemo) ?? devices.first {
            preferences.activeDeviceID = demo.id
            Task {
                await connectionManager.connect(to: demo, modelContext: modelContext)
            }
        }
        TVSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
        router.selectedTab = .remote
    }
}
