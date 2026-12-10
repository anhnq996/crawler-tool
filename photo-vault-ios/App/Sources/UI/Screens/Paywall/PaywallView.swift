import SwiftUI

public struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(PVStoreManager.self) private var storeManager
    @Environment(AppPreferences.self) private var preferences
    @Environment(VaultAuthService.self) private var authService

    @State private var selectedProductID: String = AppConstants.lifetimeProductID
    @State private var activeSafariURL: URL? = nil
    @State private var showPrivacySheet = false
    @State private var statusBanner: String? = nil

    public init() {}

    private var selectedPackage: PVPaywallPackage? {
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
            .navigationTitle(L10n.tr("AegisVault Pro", locale: locale))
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
                storeManager.refreshLocalizedCopy()
            }
            .sheet(isPresented: Binding(
                get: { activeSafariURL != nil },
                set: { if !$0 { activeSafariURL = nil } }
            )) {
                if let url = activeSafariURL {
                    SafariView(url: url)
                }
            }
            .sheet(isPresented: $showPrivacySheet) {
                PrivacyAndComplianceSheetView()
                    .environment(\.locale, locale)
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(ThemeColors.brandPrimary.opacity(0.16))
                    .frame(width: 72, height: 72)
                Image(systemName: "lock.shield.fill")
                    .font(.largeTitle.weight(.bold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandAccent)
                    .accessibilityHidden(true)
            }

            Text(L10n.tr("Pay Once. Own Your Privacy Forever.", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .multilineTextAlignment(.center)

            Text(L10n.tr("50 encrypted items, Face ID / PIN lock, and the instant App-Switcher Privacy Curtain stay free forever with 0 ads. Upgrade once for unlimited media, Video Vault, Decoy PIN, and .aegisvault encrypted backups.", locale: locale))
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
                    Spacer()
                    HStack(spacing: 22) {
                        Text(L10n.tr("Free", locale: locale))
                            .frame(width: 38)
                        Text(L10n.tr("Pro", locale: locale))
                            .foregroundStyle(ThemeColors.brandAccent)
                            .frame(width: 38)
                    }
                    .font(AppTypography.badge)
                    .foregroundStyle(ThemeColors.textSecondary)
                }
                Divider()
                comparisonRow(feature: L10n.tr("Zero Ads & Zero Cloud Trackers", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("AES-256-GCM Encryption + Privacy Curtain", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Face ID / Touch ID & Custom PIN Keypad", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Unlimited Items & Albums (50 items free)", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Encrypted Video Vault & AVKit Playback", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Dual-Vault Decoy PIN Space", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr(".aegisvault Encrypted Backup & Restore", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Break-In Attempt Log & Discreet Widgets", locale: locale), free: false, pro: true)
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
                    .foregroundStyle(free ? ThemeColors.shieldEmerald : ThemeColors.textSecondary.opacity(0.45))
                    .frame(width: 38)
                Image(systemName: pro ? "checkmark.circle.fill" : "minus")
                    .foregroundStyle(ThemeColors.brandAccent)
                    .frame(width: 38)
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
                            .foregroundStyle(isSelected ? ThemeColors.brandAccent : ThemeColors.textSecondary)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text(pkg.localizedTitle)
                                    .font(AppTypography.sectionHeader)
                                    .foregroundStyle(ThemeColors.textPrimary)
                                if let badge = pkg.badgeText {
                                    Text(badge)
                                        .font(AppTypography.badge)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(ThemeColors.brandPrimary.opacity(0.18), in: Capsule())
                                        .foregroundStyle(ThemeColors.brandAccent)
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
                                isSelected ? ThemeColors.brandAccent : ThemeColors.subtleBorder,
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
                    .foregroundStyle(storeManager.isPro ? ThemeColors.shieldEmerald : ThemeColors.amberWarning)
                    .multilineTextAlignment(.center)
            }

            Button {
                guard let pkg = selectedPackage else { return }
                HapticEngine.impact(.medium)
                Task { @MainActor in
                    let success = await storeManager.purchase(pkg)
                    if success {
                        HapticEngine.success()
                        VaultSyncService.syncWidgetStatus(
                            preferences: preferences,
                            authService: authService,
                            isPro: true
                        )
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
                                : L10n.tr("Subscribe Annually — %@", locale: locale, arguments: [pkg.localizedPriceString])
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
            .disabled(storeManager.isLoading)

            Button {
                HapticEngine.impact(.light)
                Task { @MainActor in
                    let restored = await storeManager.restorePurchases()
                    if restored {
                        HapticEngine.success()
                        VaultSyncService.syncWidgetStatus(
                            preferences: preferences,
                            authService: authService,
                            isPro: true
                        )
                        statusBanner = L10n.tr("Pro purchase restored successfully.", locale: locale)
                        dismiss()
                    } else {
                        statusBanner = L10n.tr("No active App Store purchases found for this Apple ID.", locale: locale)
                    }
                }
            } label: {
                Label(L10n.tr("Restore Purchases", locale: locale), systemImage: "arrow.clockwise.circle")
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.brandAccent)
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
        let lifetimePrice = storeManager.packages.first(where: { $0.isLifetime })?.localizedPriceString ?? "$11.99"
        let annualPrice = storeManager.packages.first(where: { !$0.isLifetime })?.localizedPriceString ?? "$5.99"

        return VStack(spacing: 8) {
            if let pkg = selectedPackage, !pkg.isLifetime {
                Text(
                    L10n.tr(
                        "Payment is charged to your Apple Account at confirmation. Annual Pro (%@ for 1 year) automatically renews unless auto-renew is turned off at least 24 hours before the end of the current period. Manage or cancel anytime in Apple Account Settings.",
                        locale: locale,
                        arguments: [annualPrice]
                    )
                )
                .font(.caption2)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(
                    L10n.tr(
                        "Payment is charged to your Apple Account at confirmation. Lifetime Pro (%@) is a one-time non-consumable purchase verified via StoreKit 2 and eligible for Family Sharing, with no recurring charges. Optional Annual Pro (%@ for 1 year) renews automatically unless canceled 24 hours before renewal.",
                        locale: locale,
                        arguments: [lifetimePrice, annualPrice]
                    )
                )
                .font(.caption2)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 16) {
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
            .font(.caption)
            .foregroundStyle(ThemeColors.textSecondary)
        }
        .padding(.top, 4)
    }
}
