import SwiftData
import SwiftUI

public struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(TVStoreManager.self) private var storeManager
    @Environment(AppPreferences.self) private var preferences

    @State private var selectedProductID: String = AppConstants.lifetimeProductID
    @State private var activeSafariURL: URL? = nil
    @State private var statusBanner: String? = nil

    public init() {}

    private var selectedPackage: TVPaywallPackage? {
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
            }
            .navigationTitle(L10n.tr("BeamRemote Pro", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Close", locale: locale)) {
                        dismiss()
                    }
                }
            }
            .task {
                if !storeManager.hasLoadedProducts {
                    await storeManager.loadProducts(locale: locale)
                }
                storeManager.refreshLocalizedCopy(locale: locale)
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
                    .fill(ThemeColors.brandPrimary.opacity(0.16))
                    .frame(width: 72, height: 72)
                Image(systemName: "sparkles")
                    .font(.largeTitle.weight(.bold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)
            }

            Text(L10n.tr("Pay Once. Keep Forever. Zero Ads.", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .multilineTextAlignment(.center)

            Text(L10n.tr("Core TV remote buttons stay free forever. Upgrade only when you want fast keyboard typing, swipe touchpad, app quick-launch, Wake-on-LAN, and multi-TV rooms.", locale: locale))
                .font(AppTypography.body)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    private var comparisonCard: some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(spacing: 12) {
                comparisonRow(feature: L10n.tr("Zero Ads & Interstitials", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Essential Remote Buttons (1 TV)", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Unlimited TVs & Rooms", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Fast TV Keyboard & Paste", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Gesture Touchpad & App Grid", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Wake-on-LAN & Custom Macros", locale: locale), free: false, pro: true)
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
            Spacer()
            HStack(spacing: 22) {
                Image(systemName: free ? "checkmark.circle.fill" : "minus")
                    .foregroundStyle(free ? ThemeColors.statusConnected : ThemeColors.textSecondary.opacity(0.5))
                    .frame(width: 34)
                    .accessibilityHidden(true)
                Image(systemName: pro ? "checkmark.circle.fill" : "minus")
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .frame(width: 34)
                    .accessibilityHidden(true)
            }
            .font(.subheadline)
        }
    }

    private var packagesSection: some View {
        VStack(spacing: 12) {
            ForEach(storeManager.packages) { pkg in
                let isSelected = pkg.productID == (selectedPackage?.productID ?? AppConstants.lifetimeProductID)

                Button {
                    HapticEngine.impact(.light)
                    selectedProductID = pkg.productID
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(isSelected ? ThemeColors.brandPrimary : ThemeColors.textSecondary)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text(pkg.localizedTitle)
                                    .font(AppTypography.sectionHeader)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                if let badge = pkg.badgeText {
                                    Text(badge)
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(ThemeColors.brandPrimary.opacity(0.18), in: Capsule())
                                        .foregroundStyle(ThemeColors.brandPrimary)
                                }
                            }
                            Text(pkg.localizedSubtitle)
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }

                        Spacer()

                        Text(pkg.localizedPriceString)
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .foregroundStyle(ThemeColors.textPrimary)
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
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private var actionSection: some View {
        VStack(spacing: 12) {
            if let error = storeManager.errorMessage ?? statusBanner {
                Text(error)
                    .font(AppTypography.caption)
                    .foregroundStyle(storeManager.isPro ? ThemeColors.statusConnected : ThemeColors.statusConnecting)
                    .multilineTextAlignment(.center)
            }

            Button {
                guard let pkg = selectedPackage else { return }
                HapticEngine.impact(.medium)
                Task {
                    let success = await storeManager.purchase(pkg)
                    if success {
                        HapticEngine.success()
                        TVSyncService.syncAll(preferences: preferences, isPro: true, modelContext: modelContext)
                        dismiss()
                    }
                }
            } label: {
                HStack {
                    if storeManager.isLoading {
                        ProgressView()
                            .tint(.white)
                    } else if let pkg = selectedPackage {
                        Text(pkg.isLifetime
                             ? L10n.tr("Unlock Lifetime Pro — %@", locale: locale, arguments: [pkg.localizedPriceString])
                             : L10n.tr("Subscribe Annually — %@", locale: locale, arguments: [pkg.localizedPriceString]))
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
            .disabled(storeManager.isLoading)

            Button {
                HapticEngine.impact(.light)
                Task {
                    let restored = await storeManager.restorePurchases()
                    if restored {
                        HapticEngine.success()
                        TVSyncService.syncAll(preferences: preferences, isPro: true, modelContext: modelContext)
                        statusBanner = L10n.tr("Pro purchase restored successfully.", locale: locale)
                        dismiss()
                    } else {
                        statusBanner = L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                    }
                }
            } label: {
                Text(L10n.tr("Restore Purchases", locale: locale))
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .padding(.vertical, 8)
            }
            .disabled(storeManager.isLoading)
        }
    }

    private var legalSection: some View {
        VStack(spacing: 8) {
            Text(
                L10n.tr(
                    "Payment is charged to your Apple ID account at confirmation. Lifetime Pro (%@) is a one-time non-consumable purchase eligible for Family Sharing. Annual Pro (1 Year, %@/year) is an auto-renewable subscription that renews automatically unless canceled at least 24 hours before the end of the current period. Manage or cancel anytime in Apple ID Account Settings.",
                    locale: locale,
                    arguments: [storeManager.lifetimePriceDisplay, storeManager.annualPriceDisplay]
                )
            )
            .font(.caption2)
            .foregroundStyle(ThemeColors.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 16) {
                Button(L10n.tr("Privacy Policy", locale: locale)) {
                    activeSafariURL = AppConstants.privacyPolicyURL
                }
                Button(L10n.tr("Support", locale: locale)) {
                    activeSafariURL = AppConstants.supportURL
                }
                Button(L10n.tr("Terms (EULA)", locale: locale)) {
                    activeSafariURL = AppConstants.appleStandardEULAURL
                }
            }
            .font(.caption)
            .foregroundStyle(ThemeColors.textSecondary)

            Button(L10n.tr("Manage Subscriptions", locale: locale)) {
                openURL(AppConstants.appleSubscriptionsManageURL)
            }
            .font(.caption)
            .foregroundStyle(ThemeColors.textSecondary)
        }
        .padding(.top, 4)
    }
}
