import SwiftData
import SwiftUI

/// Calm 3-screen editorial onboarding flow with zero forced login, zero social feed bloat,
/// and optional morning outfit reminders + curated sample capsule wardrobe seed.
struct OnboardingFlowView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var preferences
    @Environment(ClosetStoreManager.self) private var storeManager

    @State private var currentPage = 0
    @State private var enableMorningReminder = false
    @State private var loadSampleWardrobe = true
    @State private var isFinishing = false

    private let totalPages = 3

    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: {
                var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                comps.hour = preferences.reminderHour
                comps.minute = preferences.reminderMinute
                return Calendar.current.date(from: comps) ?? Date()
            },
            set: { newDate in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                preferences.reminderHour = comps.hour ?? 8
                preferences.reminderMinute = comps.minute ?? 0
            }
        )
    }

    var body: some View {
        ZStack {
            ThemeColors.bgPrimary.ignoresSafeArea()

            VStack(spacing: 0) {
                // Progress pills & Skip
                HStack {
                    HStack(spacing: 6) {
                        ForEach(0..<totalPages, id: \.self) { index in
                            Capsule(style: .continuous)
                                .fill(index == currentPage ? ThemeColors.accentPrimary : ThemeColors.bgSubtle)
                                .frame(width: index == currentPage ? 26 : 8, height: 6)
                                .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84), value: currentPage)
                        }
                    }

                    Spacer()

                    if currentPage < totalPages - 1 {
                        Button(L10n.tr("Skip", locale: locale)) {
                            HapticEngine.selection()
                            withAnimation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.86)) {
                                currentPage = totalPages - 1
                            }
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 14)
                .padding(.bottom, 8)

                TabView(selection: $currentPage) {
                    pageOnePrivateCloset.tag(0)
                    pageTwoOnDeviceCutouts.tag(1)
                    pageThreeQuickSetup.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                // Bottom Action CTA
                VStack(spacing: 12) {
                    if currentPage < totalPages - 1 {
                        Button {
                            HapticEngine.impact(.light)
                            withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.84)) {
                                currentPage += 1
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text(L10n.tr("Continue", locale: locale))
                                Image(systemName: "arrow.right")
                                    .font(.subheadline.weight(.bold))
                            }
                        }
                        .buttonStyle(ClosetPrimaryButtonStyle())
                    } else {
                        Button {
                            Task { await completeOnboarding() }
                        } label: {
                            if isFinishing {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text(L10n.tr("Start My Closet", locale: locale))
                            }
                        }
                        .buttonStyle(ClosetPrimaryButtonStyle())
                        .disabled(isFinishing)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
    }

    // MARK: - Page 1: Privacy-First Digital Wardrobe

    private var pageOnePrivateCloset: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer(minLength: 10)

                // Editorial Capsule Preview Collage
                VStack(spacing: 14) {
                    HStack(spacing: 12) {
                        onboardingGarmentBadge(symbol: "tshirt.fill", color: .ivory, label: L10n.tr("Tops", locale: locale))
                        onboardingGarmentBadge(symbol: "figure.stand", color: .navy, label: L10n.tr("Bottoms", locale: locale))
                        onboardingGarmentBadge(symbol: "handbag.fill", color: .brown, label: L10n.tr("Accessories", locale: locale))
                    }

                    Divider().overlay(ThemeColors.hairlineBorder)

                    HStack(spacing: 10) {
                        Image(systemName: "lock.shield.fill")
                            .foregroundStyle(ThemeColors.statusClean)
                        Text(L10n.tr("100% On-Device Storage", locale: locale))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ThemeColors.statusClean)
                        Spacer()
                        Text(L10n.tr("No Account or Tracking", locale: locale))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(ThemeColors.textTertiary)
                    }
                }
                .closetCard(padding: 18, cornerRadius: 22)
                .padding(.horizontal, 24)

                VStack(spacing: 12) {
                    Text(L10n.tr("Own Your Digital Closet", locale: locale))
                        .font(ClosetTypography.editorialHero)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(L10n.tr("No account, no social feed, no ads. Everything stays privately on your iPhone.", locale: locale))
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

    // MARK: - Page 2: Instant On-Device Cutouts

    private var pageTwoOnDeviceCutouts: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer(minLength: 10)

                VStack(spacing: 14) {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(ThemeColors.accentTint)
                                .frame(width: 56, height: 56)
                            Image(systemName: "wand.and.stars")
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(ThemeColors.accentPrimary)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text(L10n.tr("On-Device Background Removal", locale: locale))
                                .font(ClosetTypography.cardTitle)
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text(L10n.tr("Included Free", locale: locale))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(ThemeColors.statusClean)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(ThemeColors.statusCleanBg))
                        }

                        Spacer(minLength: 0)
                    }

                    HStack(spacing: 10) {
                        featureMiniPill(icon: "camera.fill", text: L10n.tr("Camera", locale: locale))
                        featureMiniPill(icon: "photo.on.rectangle", text: L10n.tr("Photo Library", locale: locale))
                        featureMiniPill(icon: "paintpalette.fill", text: L10n.tr("Color", locale: locale))
                    }
                }
                .closetCard(padding: 18, cornerRadius: 22)
                .padding(.horizontal, 24)

                VStack(spacing: 12) {
                    Text(L10n.tr("Instant On-Device Cutouts", locale: locale))
                        .font(ClosetTypography.editorialHero)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(L10n.tr("Photograph your clothes and remove backgrounds automatically using Apple Vision — free forever, zero AI credits.", locale: locale))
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

    // MARK: - Page 3: Quick Setup (Morning Reminder & Sample Capsule)

    private var pageThreeQuickSetup: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(ThemeColors.accentTint)
                            .frame(width: 64, height: 64)
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(ThemeColors.accentPrimary)
                    }

                    Text(L10n.tr("Plan Outfits & Pack Smarter", locale: locale))
                        .font(ClosetTypography.editorialHero)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(L10n.tr("Build lookbook collages, log multiple outfits per day, track cost-per-wear, and auto-generate trip packing lists.", locale: locale))
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)

                VStack(spacing: 12) {
                    // Currency selector
                    HStack(spacing: 12) {
                        Image(systemName: "coloncurrencysign.circle.fill")
                            .font(.title2)
                            .foregroundStyle(ThemeColors.accentPrimary)

                        Text(L10n.tr("Currency", locale: locale))
                            .font(.headline)
                            .foregroundStyle(ThemeColors.textPrimary)

                        Spacer()

                        Picker(L10n.tr("Currency", locale: locale), selection: Bindable(preferences).currencyCode) {
                            ForEach(CurrencyFormatting.supportedCurrencyCodes, id: \.self) { code in
                                Text("\(code) (\(CurrencyFormatting.symbol(for: code, locale: locale)))").tag(code)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(ThemeColors.accentPrimary)
                    }
                    .closetCard(padding: 15, cornerRadius: 16)

                    // Optional Morning Outfit Reminder
                    VStack(spacing: 10) {
                        HStack(spacing: 12) {
                            Image(systemName: "sunrise.fill")
                                .font(.title2)
                                .foregroundStyle(ThemeColors.statusLaundry)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(L10n.tr("Enable Morning Reminder", locale: locale))
                                    .font(.headline)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                Text(L10n.tr("Get a calm daily nudge to pick your outfit in seconds.", locale: locale))
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            Spacer(minLength: 8)

                            Toggle("", isOn: $enableMorningReminder)
                                .labelsHidden()
                                .tint(ThemeColors.accentPrimary)
                        }

                        if enableMorningReminder {
                            Divider().overlay(ThemeColors.hairlineBorder)
                            DatePicker(
                                L10n.tr("Reminder Time", locale: locale),
                                selection: reminderTimeBinding,
                                displayedComponents: [.hourAndMinute]
                            )
                            .font(.subheadline.weight(.medium))
                        }
                    }
                    .closetCard(padding: 15, cornerRadius: 16)

                    // Optional Sample Capsule Wardrobe Seed
                    HStack(spacing: 12) {
                        Image(systemName: "tshirt.fill")
                            .font(.title2)
                            .foregroundStyle(ThemeColors.statusClean)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("Load Sample Capsule Wardrobe", locale: locale))
                                .font(.headline)
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text(L10n.tr("Explore ClosetCraft immediately with 12 sample pieces, 3 outfits, and a packing list.", locale: locale))
                                .font(.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: 8)

                        Toggle("", isOn: $loadSampleWardrobe)
                            .labelsHidden()
                            .tint(ThemeColors.accentPrimary)
                    }
                    .closetCard(padding: 15, cornerRadius: 16)
                }
                .padding(.horizontal, 24)
            }
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }

    private func onboardingGarmentBadge(symbol: String, color: WardrobeColor, label: String) -> some View {
        let rgb = color.rgb
        let luminance = 0.299 * rgb.r + 0.587 * rgb.g + 0.114 * rgb.b
        let tint: Color = luminance > 0.68 ? Color(hex: "#2B2825") : Color(hex: "#FAF8F5")

        return VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(hex: color.hex))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                    )
                    .frame(height: 82)
                Image(systemName: symbol)
                    .font(.title.weight(.medium))
                    .foregroundStyle(tint)
            }
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(ThemeColors.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private func featureMiniPill(icon: String, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ThemeColors.accentPrimary)
            Text(text)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ThemeColors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(ThemeColors.bgSubtle)
        )
    }

    private func completeOnboarding() async {
        isFinishing = true
        defer { isFinishing = false }

        if enableMorningReminder {
            let granted = await ClosetNotificationScheduler.shared.requestAuthorization()
            preferences.hasRequestedNotifications = true
            preferences.morningReminderEnabled = granted
        }

        if loadSampleWardrobe {
            DemoDataSeeder.seedIfNeeded(
                in: modelContext,
                imageStorage: .shared,
                currencyCode: preferences.currencyCode,
                locale: preferences.effectiveLocale
            )
            try? modelContext.save()
        }

        ClosetSyncService.syncAll(
            modelContext: modelContext,
            preferences: preferences,
            isPro: storeManager.isPro,
            saveAutoSnapshot: loadSampleWardrobe
        )

        HapticEngine.success()
        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.86)) {
            preferences.hasCompletedOnboarding = true
        }
    }
}
