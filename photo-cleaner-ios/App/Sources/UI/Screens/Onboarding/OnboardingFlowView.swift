import SwiftData
import SwiftUI

public struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CleanerStoreManager.self) private var storeManager
    @Environment(PhotoLibraryScanner.self) private var scanner

    @State private var currentPage = 0
    @State private var isRequestingPermission = false

    public init() {}

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(L10n.tr("Try Demo Library", locale: locale)) {
                        launchWithDemoLibrary()
                    }
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.brandPrimary)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)

                TabView(selection: $currentPage) {
                    privacyPromisePage.tag(0)
                    safeReviewBinPage.tag(1)
                    photosAccessPage.tag(2)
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
                            Task {
                                await grantAccessAndScan()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if isRequestingPermission {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Image(systemName: "photo.on.rectangle.angled")
                                        .accessibilityHidden(true)
                                }
                                Text(L10n.tr("Scan My Photo Library", locale: locale))
                            }
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .disabled(isRequestingPermission)

                        Button {
                            HapticEngine.impact(.light)
                            launchWithDemoLibrary()
                        } label: {
                            Text(L10n.tr("Start with Demo Photo Library", locale: locale))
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

    private var privacyPromisePage: some View {
        VStack(spacing: 24) {
            Spacer()
            ZStack {
                Circle()
                    .fill(ThemeColors.brandPrimary.opacity(0.14))
                    .frame(width: 120, height: 120)
                Image(systemName: "lock.shield.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Clean Your Camera Roll — 100% On-Device", locale: locale))
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Zero cloud uploads, zero ads, and zero tracking. CleanRoll scans duplicates, bursts, blurry shots, screenshots, and large videos completely offline.", locale: locale))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .padding(.horizontal, 8)
            }
            Spacer()
        }
        .padding(24)
    }

    private var safeReviewBinPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text(L10n.tr("Zero Fear of Accidental Deletion", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(ThemeColors.textPrimary)

            onboardingRow(
                icon: "tray.full.fill",
                color: ThemeColors.brandPrimary,
                title: L10n.tr("Two-Step Safe Review Bin", locale: locale),
                detail: L10n.tr("Swiping or auto-marking only stages items in your Review Bin. Nothing touches Apple Photos until you confirm.", locale: locale)
            )
            onboardingRow(
                icon: "arrow.uturn.backward.circle.fill",
                color: ThemeColors.keepEmerald,
                title: L10n.tr("Rescue & Undo Are Always Free", locale: locale),
                detail: L10n.tr("Take any photo or video out of the Review Bin for free — we never lock your staged photos behind a paywall.", locale: locale)
            )
            onboardingRow(
                icon: "clock.arrow.circlepath",
                color: ThemeColors.warningAmber,
                title: L10n.tr("30-Day Photos Recovery Safety Net", locale: locale),
                detail: L10n.tr("Confirmed deletions move to Apple Photos' Recently Deleted album for 30 days so you can always recover them.", locale: locale)
            )
            Spacer()
        }
        .padding(24)
    }

    private var photosAccessPage: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle()
                    .fill(ThemeColors.keepEmerald.opacity(0.15))
                    .frame(width: 112, height: 112)
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.keepEmerald)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Free Full Scan · 50 Free Cleanings Daily", locale: locale))
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Scan your entire library free to see every duplicate, burst, blurry photo, screenshot, and large video before spending a cent.", locale: locale))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            CardSurface {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(ThemeColors.keepEmerald)
                        .accessibilityHidden(true)
                    Text(L10n.tr("No iOS Simulator photos handy? Start with the built-in Demo Library anytime.", locale: locale))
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

    private func grantAccessAndScan() async {
        isRequestingPermission = true
        let status = await scanner.requestPhotosPermission()
        isRequestingPermission = false

        preferences.hasCompletedOnboarding = true
        if status.isReadable {
            preferences.useDemoLibrary = false
            scanner.startScan(
                preferences: preferences,
                storeManager: storeManager,
                modelContext: modelContext
            )
        } else {
            preferences.useDemoLibrary = true
            DemoDataSeeder.seedIfNeeded(into: modelContext, locale: locale)
            scanner.startScan(
                preferences: preferences,
                storeManager: storeManager,
                modelContext: modelContext,
                forceDemo: true
            )
        }
        router.selectedTab = .dashboard
    }

    private func launchWithDemoLibrary() {
        preferences.hasCompletedOnboarding = true
        preferences.useDemoLibrary = true
        DemoDataSeeder.seedIfNeeded(into: modelContext, locale: locale)
        scanner.startScan(
            preferences: preferences,
            storeManager: storeManager,
            modelContext: modelContext,
            forceDemo: true
        )
        router.selectedTab = .dashboard
    }
}
