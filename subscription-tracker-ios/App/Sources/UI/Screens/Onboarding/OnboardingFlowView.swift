import SwiftData
import SwiftUI

/// Calm 3-screen onboarding experience with zero account wall and zero forced paywall.
struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(RevenueCatManager.self) private var revenueCat

    @State private var currentPage = 0
    @State private var enableReminders = true
    @State private var loadSampleTrials = false
    @State private var showCurrencyPicker = false
    @State private var isFinishing = false

    private let totalPages = 3

    var body: some View {
        ZStack {
            ThemeColors.bgPrimary.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top bar: Progress indicator + Skip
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
                        Button("Skip") {
                            HapticEngine.selection()
                            if reduceMotion {
                                currentPage = totalPages - 1
                            } else {
                                withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                                    currentPage = totalPages - 1
                                }
                            }
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 14)
                .padding(.bottom, 8)

                // Paged content
                TabView(selection: $currentPage) {
                    pageOnePrivacyAndTrials.tag(0)
                    pageTwoSmartCapture.tag(1)
                    pageThreeQuickSetup.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                // Bottom action area
                VStack(spacing: 12) {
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
                                Text("Continue")
                                Image(systemName: "arrow.right")
                                    .font(.subheadline.weight(.bold))
                            }
                        }
                        .buttonStyle(KansoPrimaryButtonStyle())
                    } else {
                        Button {
                            Task { await completeOnboarding() }
                        } label: {
                            if isFinishing {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text("Get Started")
                            }
                        }
                        .buttonStyle(KansoPrimaryButtonStyle())
                        .disabled(isFinishing)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: $showCurrencyPicker) {
            OnboardingCurrencyPickerSheet(selectedCode: Bindable(preferences).baseCurrencyCode)
                .environment(\.locale, preferences.effectiveLocale)
        }
    }

    // MARK: - Screen 1: Privacy-First Anti-Subscription-Fatigue

    private var pageOnePrivacyAndTrials: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer(minLength: 10)

                // Visual Radar Trial Alert Preview Card
                VStack(spacing: 14) {
                    HStack(spacing: 12) {
                        ServiceBrandAvatar(
                            brandColorHex: "#10A37F",
                            iconSymbol: "sparkles",
                            monogram: "AI",
                            size: 48
                        )

                        VStack(alignment: .leading, spacing: 4) {
                            Text("AI Pro Free Trial")
                                .font(KansoTypography.cardTitle)
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text("Renews at $19.99/mo tomorrow")
                                .font(.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }

                        Spacer(minLength: 8)

                        TrialCountdownPill(
                            urgency: .critical,
                            isTrial: true,
                            daysRemaining: 0,
                            hoursRemaining: 18
                        )
                    }

                    Divider()
                        .overlay(ThemeColors.hairlineBorder)

                    HStack(spacing: 8) {
                        Image(systemName: "bell.badge.fill")
                            .foregroundStyle(ThemeColors.brandPrimary)
                        Text("Kanso warns you 24h before Apple's renewal cutoff.")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(ThemeColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
                .kansoCard(padding: 18, cornerRadius: 20)
                .padding(.horizontal, 24)

                // Trust pill
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundStyle(ThemeColors.urgencySafe)
                    Text("100% On-Device · No Bank Login Required")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.urgencySafe)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .fill(ThemeColors.urgencySafeBg)
                )

                // Copy
                VStack(spacing: 12) {
                    Text("Never pay for a forgotten trial again")
                        .font(.system(.title, design: .rounded).weight(.bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Track every subscription and free trial in calm clarity—with zero accounts, zero bank credentials, and zero tracking.")
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 28)

                Spacer(minLength: 16)
            }
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Screen 2: Free-Trial Radar & Smart Scan

    private var pageTwoSmartCapture: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer(minLength: 10)

                // Visual Smart Scan + Catalog Showcase
                VStack(spacing: 12) {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(ThemeColors.brandTint)
                                .frame(width: 48, height: 48)
                            Image(systemName: "doc.viewfinder.fill")
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text("On-Device Smart Scan")
                                .font(KansoTypography.cardTitle)
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text("Import one receipt or a full Apple Subscriptions screenshot in seconds.")
                                .font(.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }

                    HStack(spacing: 10) {
                        miniCatalogChip(name: "Netflix", hex: "#E50914", symbol: "tv.fill")
                        miniCatalogChip(name: "Spotify", hex: "#1DB954", symbol: "music.note")
                        miniCatalogChip(name: "iCloud+", hex: "#0284C7", symbol: "icloud.fill")
                    }
                    .padding(.top, 4)

                    HStack(spacing: 8) {
                        Image(systemName: "arrow.up.right.square.fill")
                            .foregroundStyle(ThemeColors.urgencySafe)
                        Text("Honest 1-tap cancel guides route you straight to the real cancellation page.")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(ThemeColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.top, 2)
                }
                .kansoCard(padding: 18, cornerRadius: 20)
                .padding(.horizontal, 24)

                VStack(spacing: 12) {
                    Text("Add in seconds. Cancel without friction.")
                        .font(.system(.title, design: .rounded).weight(.bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Pick from 60+ global and regional services or scan any receipt on-device with Apple Vision OCR.")
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 28)

                Spacer(minLength: 16)
            }
        }
        .scrollIndicators(.hidden)
    }

    private func miniCatalogChip(name: String, hex: String, symbol: String) -> some View {
        HStack(spacing: 6) {
            ServiceBrandAvatar(brandColorHex: hex, iconSymbol: symbol, monogram: String(name.prefix(2)), size: 24)
            Text(name)
                .font(.caption.weight(.semibold))
                .foregroundStyle(ThemeColors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(ThemeColors.bgSubtle)
        )
    }

    // MARK: - Screen 3: Base Currency & Reminders Opt-In

    private var pageThreeQuickSetup: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(ThemeColors.brandTint)
                            .frame(width: 64, height: 64)
                        Image(systemName: "slider.horizontal.3")
                            .font(.title.weight(.semibold))
                            .foregroundStyle(ThemeColors.brandPrimary)
                    }

                    Text("Make Kanso yours")
                        .font(.system(.title, design: .rounded).weight(.bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textPrimary)

                    Text("Choose your home currency and trial alerts. You can change these anytime in Settings.")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)

                VStack(spacing: 12) {
                    // Base Currency selector
                    Button {
                        HapticEngine.selection()
                        showCurrencyPicker = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "coloncurrencysign.circle.fill")
                                .font(.title2)
                                .foregroundStyle(ThemeColors.brandPrimary)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Base Currency")
                                    .font(.headline)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text("Totals and charts convert here automatically")
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }

                            Spacer(minLength: 8)

                            HStack(spacing: 4) {
                                Text("\(preferences.baseCurrencyCode) · \(CurrencyFormatting.symbol(for: preferences.baseCurrencyCode, locale: preferences.effectiveLocale))")
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(ThemeColors.brandPrimary)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(ThemeColors.textTertiary)
                            }
                        }
                        .kansoCard(padding: 16, cornerRadius: 16)
                    }
                    .buttonStyle(KansoCardPressStyle())

                    // Smart Trial Reminders Toggle
                    HStack(spacing: 12) {
                        Image(systemName: "bell.badge.fill")
                            .font(.title2)
                            .foregroundStyle(ThemeColors.urgencyWarning)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Smart Trial Reminders")
                                .font(.headline)
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text("Alerts at 3 days, 24 hours, and 2 hours before cancel cutoffs")
                                .font(.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: 8)

                        Toggle("", isOn: $enableReminders)
                            .labelsHidden()
                            .tint(ThemeColors.brandPrimary)
                    }
                    .kansoCard(padding: 16, cornerRadius: 16)

                    // Optional Sample Data Toggle
                    HStack(spacing: 12) {
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .font(.title2)
                            .foregroundStyle(ThemeColors.urgencySafe)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Start with Sample Items")
                                .font(.headline)
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text("Explore Radar, Calendar, and Cancel Guides immediately")
                                .font(.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: 8)

                        Toggle("", isOn: $loadSampleTrials)
                            .labelsHidden()
                            .tint(ThemeColors.brandPrimary)
                    }
                    .kansoCard(padding: 16, cornerRadius: 16)
                }
                .padding(.horizontal, 24)
            }
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }

    private func completeOnboarding() async {
        isFinishing = true
        defer { isFinishing = false }

        if enableReminders {
            let scheduler = NotificationScheduler()
            _ = await scheduler.requestAuthorization()
            preferences.hasRequestedNotifications = true
        }

        if loadSampleTrials {
            DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale, forceReset: false)
            try? modelContext.save()
            KansoSyncService.syncAll(
                items: [],
                preferences: preferences,
                isPro: revenueCat.isPro,
                modelContext: modelContext
            )
        }

        HapticEngine.success()
        if reduceMotion {
            preferences.hasCompletedOnboarding = true
        } else {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) {
                preferences.hasCompletedOnboarding = true
            }
        }
    }
}

private struct OnboardingCurrencyPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedCode: String
    @State private var searchText = ""

    private var filtered: [CurrencyInfo] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return CurrencyConverter.supportedCurrencies }
        return CurrencyConverter.supportedCurrencies.filter {
            $0.code.lowercased().contains(query) ||
            $0.name.lowercased().contains(query) ||
            $0.symbol.lowercased().contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { currency in
                Button {
                    HapticEngine.selection()
                    selectedCode = currency.code
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(currency.code) · \(currency.symbol)")
                                .font(.headline)
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text(currency.name)
                                .font(.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                        Spacer()
                        if currency.code == selectedCode {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: Text("Search currency"))
            .navigationTitle("Base Currency")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
