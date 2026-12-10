import SwiftData
import SwiftUI

public struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(AppPreferences.self) private var preferences
    @Environment(BabyTimerEngine.self) private var timerEngine

    @State private var selectedProductID: String = AppConstants.lifetimeProductID
    @State private var activeSafariURL: URL? = nil
    @State private var showPrivacySheet: Bool = false
    @State private var statusBanner: String? = nil

    public init() {}

    private var selectedPackage: CNPaywallPackage? {
        storeManager.packages.first(where: { $0.productID == selectedProductID })
            ?? storeManager.packages.first
    }

    private var lifetimePriceText: String {
        storeManager.packages.first(where: \.isLifetime)?.localizedPriceString ?? "$12.99"
    }

    private var annualPriceText: String {
        storeManager.packages.first(where: { !$0.isLifetime })?.localizedPriceString ?? "$5.99"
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
            .navigationTitle(L10n.tr("CribNote Pro", locale: locale))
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
                    await storeManager.loadProducts()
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
            .sheet(isPresented: $showPrivacySheet) {
                CribNotePrivacySheetView()
            }
        }
    }

    private var headerSection: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(ThemeColors.brandPrimary.opacity(0.16))
                    .frame(width: 72, height: 72)
                Image(systemName: "heart.text.square.fill")
                    .font(.largeTitle.weight(.bold))
                    .imageScale(.large)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)
            }

            Text(L10n.tr("1 Baby Free Forever. Upgrade Once for Family & Sync.", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .multilineTextAlignment(.center)

            Text(L10n.tr("Full nursing, bottle, sleep, diaper, pumping, and WHO growth tracking for 1 baby stays free forever with zero ads. Unlock Pro once for twins/siblings, zero-server .cribnote Partner Sync, Pediatrician Visit PDFs, reminders, and Widgets.", locale: locale))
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
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .frame(width: 38)
                    }
                    .font(AppTypography.badge)
                    .foregroundStyle(ThemeColors.textSecondary)
                }
                Divider()
                comparisonRow(feature: L10n.tr("Zero Ads & Zero Cloud Accounts", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("1 Baby · Unlimited Feed, Sleep, Diaper & Growth", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Persistent L/R Nursing Timer & Wake Windows", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Multiple Baby Profiles (Twins & Siblings)", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Partner Sync Pack (.cribnote AirDrop/Files Merge)", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Pediatrician Visit PDF, CSV & JSON Backup", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Smart Feed/Nap Reminders & Home/Lock Widgets", locale: locale), free: false, pro: true)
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
                    .foregroundStyle(free ? ThemeColors.growthEmerald : ThemeColors.textSecondary.opacity(0.45))
                    .frame(width: 38)
                Image(systemName: pro ? "checkmark.circle.fill" : "minus")
                    .foregroundStyle(ThemeColors.brandPrimary)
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
                            .foregroundStyle(isSelected ? ThemeColors.brandPrimary : ThemeColors.textSecondary)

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
                                        .foregroundStyle(ThemeColors.brandPrimary)
                                }
                            }
                            Text(pkg.localizedSubtitle)
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }

                        Spacer()

                        Text(pkg.isLifetime
                             ? pkg.localizedPriceString
                             : L10n.tr("%@/yr", locale: locale, arguments: [pkg.localizedPriceString]))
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
            }
        }
    }

    private var actionSection: some View {
        VStack(spacing: 12) {
            if let feedback = storeManager.errorMessage ?? statusBanner {
                Text(feedback)
                    .font(AppTypography.caption)
                    .foregroundStyle(storeManager.isPro ? ThemeColors.growthEmerald : ThemeColors.feedingAmber)
                    .multilineTextAlignment(.center)
            }

            Button {
                guard let pkg = selectedPackage else { return }
                HapticEngine.impact(.medium)
                Task { @MainActor in
                    let success = await storeManager.purchase(pkg)
                    if success {
                        HapticEngine.success()
                        CNSyncService.syncAll(
                            preferences: preferences,
                            isPro: true,
                            modelContext: modelContext,
                            timerEngine: timerEngine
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
                        CNSyncService.syncAll(
                            preferences: preferences,
                            isPro: true,
                            modelContext: modelContext,
                            timerEngine: timerEngine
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
                    .foregroundStyle(ThemeColors.brandPrimary)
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
        VStack(spacing: 8) {
            Text(L10n.tr(
                "Payment is charged to your Apple ID account at confirmation of purchase. Lifetime Pro (%@) is a one-time non-consumable purchase eligible for Family Sharing. Annual Pro (%@ per year) is an auto-renewable subscription that renews automatically unless canceled at least 24 hours before the end of the current period. Manage or cancel anytime in Apple ID Account Settings.",
                locale: locale,
                arguments: [lifetimePriceText, annualPriceText]
            ))
                .font(.caption2)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)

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
