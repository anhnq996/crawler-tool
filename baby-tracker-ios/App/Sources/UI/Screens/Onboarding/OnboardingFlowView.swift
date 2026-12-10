import SwiftData
import SwiftUI

public struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    @State private var currentPage = 0
    @State private var babyName: String = ""
    @State private var birthDate: Date = Calendar.current.date(byAdding: .day, value: -45, to: Date()) ?? Date()
    @State private var babySex: BabySex = .unspecified
    @State private var isStarting = false

    public init() {}

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(L10n.tr("Explore Sample Baby", locale: locale)) {
                        HapticEngine.impact(.light)
                        Task { @MainActor in
                            await startWithSampleBaby()
                        }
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
                    setupBabyPage.tag(2)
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
                                await startWithCustomBaby()
                            }
                        } label: {
                            Label(L10n.tr("Start Tracking Free", locale: locale), systemImage: "checkmark.circle.fill")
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
                                await startWithSampleBaby()
                            }
                        } label: {
                            Text(L10n.tr("Load Sample Baby & 7 Days of Logs", locale: locale))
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
                Image(systemName: "moon.stars.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Calm Baby Tracking. Free Forever.", locale: locale))
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Track Left/Right nursing, bottles, naps, diapers, pumping, and WHO growth curves for your baby with zero ads, zero accounts, and zero sudden paywall shocks.", locale: locale))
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
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text(L10n.tr("Built for 3 AM One-Handed Taps", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(ThemeColors.textPrimary)

            onboardingRow(
                icon: "timer",
                color: ThemeColors.feedingAmber,
                title: L10n.tr("Persistent L/R Nursing & Sleep Timers", locale: locale),
                detail: L10n.tr("Switch freely between Left and Right breast anytime without losing a second — timers stay accurate even when your phone locks.", locale: locale)
            )
            onboardingRow(
                icon: "bed.double.fill",
                color: ThemeColors.sleepIndigo,
                title: L10n.tr("Age-Aware Wake Windows & WHO Curves", locale: locale),
                detail: L10n.tr("See live nap sweet-spot countdowns and real WHO 0–24 month Weight, Length, and Head Circumference percentiles.", locale: locale)
            )
            onboardingRow(
                icon: "arrow.triangle.2.circlepath.doc.on.clipboard",
                color: ThemeColors.brandPrimary,
                title: L10n.tr("Private Partner Sync & Doctor PDFs", locale: locale),
                detail: L10n.tr(
                    "1 baby stays completely free forever. Optional Lifetime Pro (%@) unlocks multi-baby profiles, AirDrop .cribnote caregiver merge, and Pediatrician PDF reports.",
                    locale: locale,
                    arguments: [storeManager.packages.first(where: \.isLifetime)?.localizedPriceString ?? "$12.99"]
                )
            )
            Spacer()
        }
        .padding(24)
    }

    private var setupBabyPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.tr("Set Up Your Baby", locale: locale))
                        .font(.system(.title2, design: .rounded).weight(.bold))
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(L10n.tr("Stored strictly on this iPhone. You can add or edit details anytime in Settings.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }

                CardSurface(padding: 16, cornerRadius: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.tr("Baby Name", locale: locale))
                                .font(AppTypography.captionBold)
                                .foregroundStyle(ThemeColors.textSecondary)
                            TextField(L10n.tr("e.g. Maya or Leo", locale: locale), text: $babyName)
                                .textFieldStyle(.roundedBorder)
                        }

                        DatePicker(
                            L10n.tr("Birth Date", locale: locale),
                            selection: $birthDate,
                            in: ...Date(),
                            displayedComponents: .date
                        )
                        .font(AppTypography.cardTitle)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.tr("WHO Growth Reference", locale: locale))
                                .font(AppTypography.captionBold)
                                .foregroundStyle(ThemeColors.textSecondary)
                            Picker(L10n.tr("WHO Growth Reference", locale: locale), selection: $babySex) {
                                ForEach(BabySex.allCases) { option in
                                    Text(option.localizedTitle(locale: locale)).tag(option)
                                }
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                }

                CardSurface(padding: 14, cornerRadius: 16) {
                    HStack(spacing: 12) {
                        Image(systemName: "lock.shield.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.brandPrimary)
                        Text(L10n.tr("Zero cloud accounts, zero ads, zero analytics SDKs. Your baby's health log stays in your hands.", locale: locale))
                            .font(AppTypography.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
            }
            .padding(24)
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
    private func startWithCustomBaby() async {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        let prefs = preferences
        let context = modelContext
        let store = storeManager
        let engine = timerEngine
        let appRouter = router
        let activeLoc = prefs.effectiveLocale

        let existing = (try? context.fetch(FetchDescriptor<BabyProfile>())) ?? []
        let targetBaby: BabyProfile
        if let first = existing.first {
            first.name = BabyProfile.sanitizeName(babyName, locale: activeLoc)
            first.birthDate = min(birthDate, Date())
            first.sex = babySex
            first.updatedAt = Date()
            targetBaby = first
        } else {
            let newBaby = BabyProfile(
                name: BabyProfile.sanitizeName(babyName, locale: activeLoc),
                birthDate: min(birthDate, Date()),
                sex: babySex,
                avatarTheme: .sage,
                isPrimary: true
            )
            context.insert(newBaby)
            targetBaby = newBaby
        }
        try? context.save()
        prefs.activeBabyID = targetBaby.id
        CNSyncService.syncAll(preferences: prefs, isPro: store.isPro, modelContext: context, timerEngine: engine)
        prefs.hasCompletedOnboarding = true
        appRouter.selectedTab = .dashboard
    }

    @MainActor
    private func startWithSampleBaby() async {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        let prefs = preferences
        let context = modelContext
        let store = storeManager
        let engine = timerEngine
        let appRouter = router

        DemoDataSeeder.seedIfNeeded(into: context, locale: prefs.effectiveLocale, forceReset: true)
        let seeded = (try? context.fetch(FetchDescriptor<BabyProfile>())) ?? []
        prefs.activeBabyID = seeded.first?.id
        CNSyncService.syncAll(preferences: prefs, isPro: store.isPro, modelContext: context, timerEngine: engine)
        prefs.hasCompletedOnboarding = true
        appRouter.selectedTab = .dashboard
    }
}
