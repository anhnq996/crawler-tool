import SwiftData
import SwiftUI

/// Calm 3-step onboarding with explicit medical companion disclaimer (never implies camera/finger BP sensing),
/// zero forced login, and optional reminder & sample data setup.
struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(BPStoreManager.self) private var storeManager
    @Environment(HealthKitSyncService.self) private var healthKit

    @State private var currentPage = 0
    @State private var enableDailyReminders = true
    @State private var isFinishing = false

    private let totalPages = 3

    var body: some View {
        ZStack {
            ThemeColors.bgPrimary.ignoresSafeArea()

            VStack(spacing: 0) {
                // Progress Dots + Skip
                HStack {
                    HStack(spacing: 6) {
                        ForEach(0..<totalPages, id: \.self) { index in
                            Capsule(style: .continuous)
                                .fill(index == currentPage ? ThemeColors.brandPrimary : ThemeColors.bgSubtle)
                                .frame(width: index == currentPage ? 26 : 8, height: 6)
                                .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84), value: currentPage)
                        }
                    }

                    Spacer()

                    if currentPage < totalPages - 1 {
                        Button(L10n.tr("Skip", locale: locale)) {
                            HapticEngine.selection()
                            if reduceMotion {
                                currentPage = totalPages - 1
                            } else {
                                withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                                    currentPage = totalPages - 1
                                }
                            }
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                        .frame(minWidth: 44, minHeight: 44)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 6)

                TabView(selection: $currentPage) {
                    pageOneMedicalClarity.tag(0)
                    pageTwoCaptureAndDoctorPDF.tag(1)
                    pageThreeQuickSetup.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                // Bottom Actions
                VStack(spacing: 10) {
                    if currentPage < totalPages - 1 {
                        Button {
                            HapticEngine.impact(.light)
                            if reduceMotion {
                                currentPage += 1
                            } else {
                                withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                                    currentPage += 1
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text(L10n.tr("Continue", locale: locale))
                                Image(systemName: "arrow.right")
                                    .font(.subheadline.weight(.bold))
                            }
                        }
                        .buttonStyle(PulsePrimaryButtonStyle())
                    } else {
                        Button {
                            Task { await completeOnboarding(seedSampleData: false) }
                        } label: {
                            if isFinishing {
                                ProgressView().tint(.white)
                            } else {
                                Text(L10n.tr("Start Tracking", locale: locale))
                            }
                        }
                        .buttonStyle(PulsePrimaryButtonStyle())
                        .disabled(isFinishing)

                        Button {
                            Task { await completeOnboarding(seedSampleData: true) }
                        } label: {
                            Text(L10n.tr("Explore with Sample Data", locale: locale))
                        }
                        .buttonStyle(PulseSecondaryButtonStyle())
                        .disabled(isFinishing)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 22)
            }
        }
    }

    // MARK: - Step 1: Privacy & Explicit Medical Companion Disclaimer

    private var pageOneMedicalClarity: some View {
        ScrollView {
            VStack(spacing: 20) {
                Spacer(minLength: 8)

                // Calm Clinical Preview Card
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.tr("Latest Reading", locale: locale))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ThemeColors.textSecondary)
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text("118/76")
                                    .pulseHeroReadingStyle()
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text(L10n.tr("mmHg", locale: locale))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(ThemeColors.textTertiary)
                            }
                        }
                        Spacer(minLength: 8)
                        BPCategoryBadge(category: .normal)
                    }

                    Divider().overlay(ThemeColors.hairlineBorder)

                    HStack(spacing: 14) {
                        Label("68 \(L10n.tr("bpm", locale: locale))", systemImage: "heart.fill")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.pulseRose)
                        Spacer()
                        Label(L10n.tr("100% Local-First Storage", locale: locale), systemImage: "lock.shield.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ThemeColors.bpNormal)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
                .pulseCard(padding: 18, cornerRadius: 20)
                .padding(.horizontal, 24)

                // Headline & Value Prop
                VStack(spacing: 10) {
                    Text(L10n.tr("Calm, Private Blood Pressure Tracking", locale: locale))
                        .font(.system(.title, design: .rounded).weight(.bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(L10n.tr("Zero ads, zero cloud accounts, 100% stored privately on your iPhone.", locale: locale))
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 24)

                // Explicit Medical Companion Clarity Card (No Finger/Camera BP Measurement Myth)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "stethoscope")
                            .font(.headline)
                            .foregroundStyle(ThemeColors.brandPrimary)
                        Text(L10n.tr("Important: Companion Logbook", locale: locale))
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(ThemeColors.textPrimary)
                    }

                    Text(L10n.tr("PulseLog does NOT measure blood pressure through your phone's camera or finger. Use a validated upper-arm or wrist cuff monitor, then log manually or scan the monitor screen.", locale: locale))
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(L10n.tr("AHA / ACC classifications are for informational reference only, not a medical diagnosis.", locale: locale))
                        .font(.caption2)
                        .foregroundStyle(ThemeColors.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .pulseCard(
                    padding: 16,
                    cornerRadius: 16,
                    fill: ThemeColors.brandTint,
                    border: ThemeColors.brandPrimary.opacity(0.24),
                    showsShadow: false
                )
                .padding(.horizontal, 24)

                Spacer(minLength: 12)
            }
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Step 2: Monitor Camera OCR & Doctor PDF Report

    private var pageTwoCaptureAndDoctorPDF: some View {
        ScrollView {
            VStack(spacing: 22) {
                Spacer(minLength: 10)

                VStack(spacing: 12) {
                    featureRow(
                        symbol: "camera.viewfinder",
                        tint: ThemeColors.brandPrimary,
                        tintBg: ThemeColors.brandTint,
                        title: L10n.tr("On-Device Camera OCR", locale: locale),
                        subtitle: L10n.tr("Take a photo of your digital cuff display to pre-fill numbers. Always confirm before saving.", locale: locale)
                    )

                    featureRow(
                        symbol: "doc.richtext.fill",
                        tint: ThemeColors.diastolicTeal,
                        tintBg: ThemeColors.diastolicTealBg,
                        title: L10n.tr("Doctor PDF Report", locale: locale),
                        subtitle: L10n.tr("Generate a clean, printable multi-page report with averages, AHA breakdown, and full log.", locale: locale)
                    )

                    featureRow(
                        symbol: "person.2.fill",
                        tint: ThemeColors.bpNormal,
                        tintBg: ThemeColors.bpNormalBg,
                        title: L10n.tr("Multi-Profile (Self, Mom, Dad)", locale: locale),
                        subtitle: L10n.tr("AHA / ACC classification & 30-day trends", locale: locale)
                    )
                }
                .padding(.horizontal, 24)

                VStack(spacing: 10) {
                    Text(L10n.tr("Snap Your Monitor & Share With Your Doctor", locale: locale))
                        .font(.system(.title, design: .rounded).weight(.bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(L10n.tr("Scan digital displays on-device with Apple Vision and export clean multi-page PDF reports for clinic visits.", locale: locale))
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 24)

                Spacer(minLength: 12)
            }
        }
        .scrollIndicators(.hidden)
    }

    private func featureRow(
        symbol: String,
        tint: Color,
        tintBg: Color,
        title: String,
        subtitle: String
    ) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(tintBg)
                    .frame(width: 44, height: 44)
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(PulseTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .pulseCard(padding: 15, cornerRadius: 16)
    }

    // MARK: - Step 3: Optional Daily Reminders & HealthKit Info

    private var pageThreeQuickSetup: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(ThemeColors.brandTint)
                            .frame(width: 64, height: 64)
                        Image(systemName: "bell.badge.fill")
                            .font(.title.weight(.semibold))
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }

                    Text(L10n.tr("Daily Check-in Reminders", locale: locale))
                        .font(.system(.title, design: .rounded).weight(.bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(L10n.tr("Enable gentle morning and evening reminders to build consistent doctor-ready trends.", locale: locale))
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 24)
                .padding(.top, 10)

                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        Image(systemName: "sunrise.fill")
                            .font(.title2)
                            .foregroundStyle(ThemeColors.bpElevated)
                            .frame(width: 34)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(L10n.tr("Morning Check-in", locale: locale)) & \(L10n.tr("Evening Check-in", locale: locale))")
                                .font(.headline)
                                .foregroundStyle(ThemeColors.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("08:00 · 20:00")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(ThemeColors.textSecondary)
                        }

                        Spacer(minLength: 8)

                        Toggle("", isOn: $enableDailyReminders)
                            .labelsHidden()
                            .tint(ThemeColors.brandPrimary)
                    }
                    .pulseCard(padding: 16, cornerRadius: 16)

                    if healthKit.isAvailable {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "heart.text.square.fill")
                                .font(.title2)
                                .foregroundStyle(ThemeColors.pulseRose)
                                .frame(width: 34)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(L10n.tr("Optional Apple Health", locale: locale))
                                    .font(.headline)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text(L10n.tr("If you enable Apple Health sync, readings are shared solely between PulseLog and Apple Health on your device in accordance with Apple HealthKit privacy rules.", locale: locale))
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .pulseCard(padding: 16, cornerRadius: 16)
                    }
                }
                .padding(.horizontal, 24)

                Spacer(minLength: 10)
            }
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Complete Onboarding

    private func completeOnboarding(seedSampleData: Bool) async {
        isFinishing = true
        defer { isFinishing = false }

        let primary = DemoDataSeeder.ensurePrimaryProfile(in: modelContext, locale: locale)
        preferences.selectedProfileID = primary.id

        if enableDailyReminders {
            let granted = await BPNotificationScheduler.shared.requestAuthorization()
            preferences.hasRequestedNotifications = true
            if granted {
                preferences.morningReminderEnabled = true
                preferences.eveningReminderEnabled = true
            }
        }

        if seedSampleData {
            _ = DemoDataSeeder.seedIfNeeded(
                into: modelContext,
                locale: locale,
                forceReset: false
            )
            try? modelContext.save()
        }

        BPSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            modelContext: modelContext
        )

        HapticEngine.success()
        if reduceMotion {
            preferences.hasAcknowledgedMedicalDisclaimer = true
            preferences.hasCompletedOnboarding = true
        } else {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) {
                preferences.hasAcknowledgedMedicalDisclaimer = true
                preferences.hasCompletedOnboarding = true
            }
        }
    }
}
