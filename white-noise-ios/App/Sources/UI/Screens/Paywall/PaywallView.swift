import SwiftData
import SwiftUI

public struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(HDStoreManager.self) private var storeManager
    @Environment(SleepAudioEngine.self) private var audioEngine

    @ScaledMetric(relativeTo: .caption) private var tierColumnWidth: CGFloat = 54
    @State private var selectedProductID: String = AppConstants.annualProductID
    @State private var activeSafariURL: URL? = nil
    @State private var showPrivacySheet = false
    @State private var statusBanner: String? = nil

    public init() {}

    private var selectedPackage: HDPaywallPackage? {
        storeManager.packages.first(where: { $0.productID == selectedProductID })
            ?? storeManager.packages.first
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        headerSection
                        comparisonCard
                        packagesSection
                        actionSection
                        legalSection
                    }
                    .padding(20)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(L10n.tr("StillHum Pro", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Close", locale: locale)) {
                        dismiss()
                    }
                }
            }
            .task {
                if !storeManager.hasLoadedStoreProducts {
                    await storeManager.loadProducts()
                }
                storeManager.refreshLocalizedCopy(locale: locale)
            }
            .sheet(isPresented: $showPrivacySheet) {
                LocalAudioPrivacySheetView()
            }
            .sheet(isPresented: Binding(
                get: { activeSafariURL != nil },
                set: { if !$0 { activeSafariURL = nil } }
            )) {
                if let url = activeSafariURL {
                    SafariView(url: url)
                }
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(ThemeColors.brandPrimary.opacity(0.18))
                    .frame(width: 72, height: 72)
                Image(systemName: "moon.stars.fill")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(ThemeColors.brandTint)
            }

            Text(L10n.tr("Try 7 Days Free, or Pay Once Forever.", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .multilineTextAlignment(.center)

            Text(L10n.tr("9 core sounds and the sleep timer stay free forever with 0 ads. Unlock all 25 sounds, 6-layer mixing, 3-band EQ, Baby & Tinnitus presets, backup & Widgets.", locale: locale))
                .font(AppTypography.body)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    private var comparisonCard: some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(spacing: 12) {
                HStack {
                    Text(L10n.tr("Included Features", locale: locale))
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer(minLength: 8)
                    HStack(spacing: 14) {
                        Text(L10n.tr("Free", locale: locale))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .frame(width: tierColumnWidth)
                        Text(L10n.tr("Pro", locale: locale))
                            .foregroundStyle(ThemeColors.brandTint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .frame(width: tierColumnWidth)
                    }
                    .font(AppTypography.badge)
                    .foregroundStyle(ThemeColors.textSecondary)
                }
                Divider()
                comparisonRow(feature: L10n.tr("Zero Ads & 100% Offline", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Full Smooth Fade Sleep Timer", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Sound Library (9 Free vs. All 25)", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("15s Live Preview for Pro Sounds", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Mix Up to 6 Simultaneous Layers", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("3-Band Biquad EQ & 5 EQ Presets", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("All Presets, Custom Mixes & Backup", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Home & Lock Screen Widgets", locale: locale), free: false, pro: true)
            }
        }
    }

    private func comparisonRow(feature: String, free: Bool, pro: Bool) -> some View {
        HStack {
            Text(feature)
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            HStack(spacing: 14) {
                Image(systemName: free ? "checkmark.circle.fill" : "minus")
                    .foregroundStyle(free ? ThemeColors.statusActive : ThemeColors.textSecondary.opacity(0.45))
                    .frame(width: tierColumnWidth)
                Image(systemName: pro ? "checkmark.circle.fill" : "minus")
                    .foregroundStyle(ThemeColors.brandTint)
                    .frame(width: tierColumnWidth)
            }
            .font(.subheadline)
        }
    }

    private var packagesSection: some View {
        VStack(spacing: 12) {
            if storeManager.isLoading && !storeManager.hasLoadedStoreProducts {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text(L10n.tr("Loading App Store prices...", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
            }

            ForEach(storeManager.packages) { pkg in
                let isSelected = pkg.productID == (selectedPackage?.productID ?? AppConstants.annualProductID)

                Button {
                    HapticEngine.impact(.light)
                    selectedProductID = pkg.productID
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(isSelected ? ThemeColors.brandTint : ThemeColors.textSecondary)

                        VStack(alignment: .leading, spacing: 4) {
                            if let badge = pkg.badgeText {
                                Text(badge)
                                    .font(AppTypography.badge)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(ThemeColors.brandPrimary.opacity(0.16), in: Capsule())
                                    .foregroundStyle(ThemeColors.brandTint)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                            Text(pkg.localizedTitle)
                                .font(AppTypography.sectionHeader)
                                .foregroundStyle(ThemeColors.textPrimary)
                                .lineLimit(2)
                            Text(pkg.localizedSubtitle)
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: 8)

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(pkg.localizedPriceString)
                                .font(.system(.title3, design: .rounded).weight(.bold))
                                .foregroundStyle(ThemeColors.textPrimary)
                                .fixedSize(horizontal: true, vertical: false)

                            if !pkg.billingPeriodLabel.isEmpty {
                                Text(pkg.billingPeriodLabel)
                                    .font(AppTypography.badge)
                                    .foregroundStyle(pkg.isLifetime ? ThemeColors.brandTint : ThemeColors.textSecondary)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(ThemeColors.cardBackground)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(
                                isSelected ? ThemeColors.brandPrimary : ThemeColors.subtleBorder,
                                lineWidth: isSelected ? 2 : 1
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var actionSection: some View {
        VStack(spacing: 12) {
            if let feedback = storeManager.errorMessage ?? statusBanner {
                Text(feedback)
                    .font(AppTypography.caption)
                    .foregroundStyle(storeManager.isPro ? ThemeColors.statusActive : ThemeColors.statusWarning)
                    .multilineTextAlignment(.center)
            }

            Button {
                guard let pkg = selectedPackage else { return }
                statusBanner = nil
                HapticEngine.impact(.medium)
                Task { @MainActor in
                    let success = await storeManager.purchase(pkg)
                    if success {
                        HapticEngine.success()
                        HDSyncService.syncAll(engine: audioEngine, isPro: true, modelContext: modelContext)
                        dismiss()
                    }
                }
            } label: {
                HStack {
                    if storeManager.isLoading {
                        ProgressView()
                            .tint(.white)
                    } else if let pkg = selectedPackage {
                        Text(
                            pkg.isLifetime
                                ? L10n.tr("Unlock Lifetime Pro — %@", locale: locale, arguments: [pkg.localizedPriceString])
                                : (pkg.hasFreeTrial
                                   ? L10n.tr("Start 7-Day Free Trial", locale: locale)
                                   : L10n.tr("Subscribe Annually — %@", locale: locale, arguments: [pkg.localizedPriceString]))
                        )
                    } else {
                        Text(L10n.tr("Continue", locale: locale))
                    }
                }
                .font(AppTypography.sectionHeader)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(PressScaleButtonStyle())
            .disabled(storeManager.isLoading)

            if let pkg = selectedPackage, !pkg.isLifetime && pkg.hasFreeTrial {
                Text(
                    L10n.tr(
                        "7 days free, then %@/year · Cancel anytime",
                        locale: locale,
                        arguments: [pkg.localizedPriceString]
                    )
                )
                .font(AppTypography.captionBold)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
            }

            Button {
                statusBanner = nil
                HapticEngine.impact(.light)
                Task { @MainActor in
                    let restored = await storeManager.restorePurchases()
                    if restored {
                        HapticEngine.success()
                        HDSyncService.syncAll(engine: audioEngine, isPro: true, modelContext: modelContext)
                        statusBanner = L10n.tr("Pro purchase restored successfully.", locale: locale)
                        dismiss()
                    } else {
                        statusBanner = L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                    }
                }
            } label: {
                Label(L10n.tr("Restore Purchases", locale: locale), systemImage: "arrow.clockwise.circle")
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.brandTint)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(ThemeColors.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
                    )
            }
            .disabled(storeManager.isLoading)
        }
    }

    private var legalSection: some View {
        let lifetimeTitle = L10n.tr("Lifetime Pro", locale: locale)
        let annualTitle = L10n.tr("Annual Pro", locale: locale)
        let lifetimePrice = storeManager.lifetimePriceDisplay
        let annualPrice = storeManager.annualPriceDisplay

        return VStack(spacing: 8) {
            Text(
                L10n.tr(
                    "Payment is charged to your Apple Account at confirmation, or after the 7-day free trial ends for %@. %@ (1 Year, %@/year) automatically renews unless canceled at least 24 hours before the end of the trial or current period. %@ (%@) is a one-time purchase with Family Sharing. Manage or cancel anytime in Apple Account Settings.",
                    locale: locale,
                    arguments: [annualTitle, annualTitle, annualPrice, lifetimeTitle, lifetimePrice]
                )
            )
            .font(.caption2)
            .foregroundStyle(ThemeColors.textSecondary)
            .multilineTextAlignment(.center)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    legalLinksContent
                }
                VStack(spacing: 8) {
                    legalLinksContent
                }
            }
            .font(.caption)
            .foregroundStyle(ThemeColors.textSecondary)
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private var legalLinksContent: some View {
        Button(L10n.tr("Privacy Policy", locale: locale)) {
            showPrivacySheet = true
        }
        Button(L10n.tr("Terms (EULA)", locale: locale)) {
            activeSafariURL = AppConstants.appleStandardEULAURL
        }
        Button(L10n.tr("Manage Subscriptions", locale: locale)) {
            openURL(AppConstants.appleSubscriptionsManageURL)
        }
    }
}
