import SwiftData
import SwiftUI

public struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(SLStoreManager.self) private var storeManager
    @Environment(GeofenceReminderService.self) private var geofenceService

    @State private var currentPage = 0
    @State private var isStarting = false
    @State private var initialJobName = ""
    @State private var initialHourlyRate: Double = AppConstants.defaultHourlyRate
    @State private var initialFrequency: PayPeriodFrequency = .biWeekly
    @State private var initialStartWeekday: PeriodStartWeekday = .monday
    @State private var includeDemoSamples = true

    public init() {}

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(L10n.tr("Try with Sample Shifts", locale: locale)) {
                        HapticEngine.impact(.light)
                        Task { @MainActor in
                            await completeOnboarding(loadDemoData: true, requestNotifications: false)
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
                    payrollPrecisionPage.tag(1)
                    quickSetupPage.tag(2)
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
                                await completeOnboarding(loadDemoData: includeDemoSamples, requestNotifications: true)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if isStarting {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Image(systemName: "checkmark.circle.fill")
                                }
                                Text(L10n.tr("Start Tracking Hours", locale: locale))
                            }
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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
                    .frame(width: 118, height: 118)
                Image(systemName: "clock.badge.checkmark.fill")
                    .font(.largeTitle.weight(.semibold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandPrimary)
            }

            VStack(spacing: 12) {
                Text(L10n.tr("Your Shifts & Pay. Zero Ads. Zero Subscriptions Required.", locale: locale))
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("Clock in and out with break tracking, daily & weekly overtime, and clear pay-period totals — stored locally on your iPhone with zero banners or account traps.", locale: locale))
                    .font(AppTypography.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .padding(.horizontal, 8)
            }
            Spacer()
        }
        .padding(24)
    }

    private var payrollPrecisionPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text(L10n.tr("Built for Real Paychecks", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(ThemeColors.textPrimary)

            onboardingFeatureRow(
                icon: "calendar.badge.clock",
                color: ThemeColors.brandPrimary,
                title: L10n.tr("Any Pay Period & Start Day", locale: locale),
                detail: L10n.tr("Pick any start weekday (Mon–Sun, even Thursday) for Weekly, Bi-Weekly, Semi-Monthly, or Monthly pay schedules.", locale: locale)
            )
            onboardingFeatureRow(
                icon: "moon.stars.fill",
                color: ThemeColors.statusBreak,
                title: L10n.tr("Overnight Shifts & Auto Breaks", locale: locale),
                detail: L10n.tr("Shifts crossing midnight split cleanly across days, with 1.5x/2.0x overtime and automatic unpaid meal deductions.", locale: locale)
            )
            onboardingFeatureRow(
                icon: "lock.shield.fill",
                color: ThemeColors.statusActive,
                title: L10n.tr("Pay Once. Keep Forever.", locale: locale),
                detail: L10n.tr("1 job profile + full time clock & overtime stay free forever. Upgrade once for unlimited jobs, geofences, tax net pay & PDF/CSV exports.", locale: locale)
            )
            Spacer()
        }
        .padding(24)
    }

    private var quickSetupPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(L10n.tr("Set Up Your First Job", locale: locale))
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(L10n.tr("You can customize overtime rules, tax rates, and work-site geofences anytime.", locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)

                CardSurface {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.tr("Job Title", locale: locale))
                                .font(AppTypography.captionBold)
                                .foregroundStyle(ThemeColors.textSecondary)
                            TextField(L10n.tr("e.g., Main Workplace", locale: locale), text: $initialJobName)
                                .textFieldStyle(.roundedBorder)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.tr("Hourly Rate", locale: locale))
                                .font(AppTypography.captionBold)
                                .foregroundStyle(ThemeColors.textSecondary)
                            HStack {
                                TextField("24.00", value: $initialHourlyRate, format: .number.precision(.fractionLength(0...2)))
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                                Text(preferences.defaultCurrencyCode)
                                    .font(AppTypography.cardTitle)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                        }

                        Picker(L10n.tr("Pay Period", locale: locale), selection: $initialFrequency) {
                            ForEach(PayPeriodFrequency.allCases) { freq in
                                Text(freq.localizedTitle(locale: locale)).tag(freq)
                            }
                        }

                        if initialFrequency.supportsCustomStartWeekday {
                            Picker(L10n.tr("Week Starts On", locale: locale), selection: $initialStartWeekday) {
                                ForEach(PeriodStartWeekday.mondayFirstOrdered) { day in
                                    Text(day.localizedTitle(locale: locale)).tag(day)
                                }
                            }
                        }

                        Toggle(L10n.tr("Include Sample Shifts to Explore", locale: locale), isOn: $includeDemoSamples)
                            .font(AppTypography.cardTitle)
                    }
                }
            }
            .padding(24)
        }
        .scrollIndicators(.hidden)
    }

    private func onboardingFeatureRow(icon: String, color: Color, title: String, detail: String) -> some View {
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
    private func completeOnboarding(loadDemoData: Bool, requestNotifications: Bool) async {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        let prefs = preferences
        let context = modelContext
        let store = storeManager
        let appRouter = router
        let geoService = geofenceService
        let activeLocale = prefs.effectiveLocale

        if requestNotifications {
            prefs.hasRequestedNotificationPermission = true
            _ = await geoService.requestNotificationPermission()
        }

        let trimmedName = initialJobName.trimmingCharacters(in: .whitespacesAndNewlines)
        let existingJobs = (try? context.fetch(FetchDescriptor<JobProfile>())) ?? []
        let hasUserJob = existingJobs.contains { !$0.isDemo }

        if !hasUserJob && (!trimmedName.isEmpty || !loadDemoData) {
            let job = JobProfile(
                name: trimmedName.isEmpty ? L10n.tr("Primary Job", locale: activeLocale) : trimmedName,
                currencyCode: prefs.defaultCurrencyCode,
                hourlyRate: max(0, initialHourlyRate),
                payPeriodFrequency: initialFrequency,
                payPeriodStartWeekday: initialStartWeekday,
                isDemo: false
            )
            context.insert(job)
            try? context.save()
            prefs.selectedJobID = job.id
        }

        if loadDemoData {
            DemoDataSeeder.seedIfNeeded(into: context, locale: activeLocale)
        }

        if prefs.selectedJobID == nil {
            let allJobs = (try? context.fetch(FetchDescriptor<JobProfile>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
            prefs.selectedJobID = allJobs.first(where: { !$0.isDemo })?.id ?? allJobs.first?.id
        }

        SLSyncService.syncAll(preferences: prefs, isPro: store.isPro, modelContext: context)
        prefs.hasCompletedOnboarding = true
        appRouter.selectedTab = .clock
    }
}
