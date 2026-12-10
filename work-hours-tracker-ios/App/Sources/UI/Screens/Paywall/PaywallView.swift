import SwiftData
import SwiftUI

public struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(SLStoreManager.self) private var storeManager
    @Environment(AppPreferences.self) private var preferences

    @State private var selectedProductID: String = AppConstants.lifetimeProductID
    @State private var activeSafariURL: URL? = nil
    @State private var showPrivacySheet: Bool = false
    @State private var statusBanner: String? = nil

    public init() {}

    private var selectedPackage: SLPaywallPackage? {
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
            .navigationTitle(L10n.tr("ShiftLedger Pro", locale: locale))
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
                storeManager.refreshLocalizedCopy(locale: preferences.effectiveLocale)
            }
            .sheet(isPresented: $showPrivacySheet) {
                LocalPrivacySheetView()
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
                Image(systemName: "briefcase.fill")
                    .font(.title.weight(.bold))
                    .foregroundStyle(ThemeColors.brandPrimary)
            }

            Text(L10n.tr("Pay Once. Own Your Payroll Ledger.", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .multilineTextAlignment(.center)

            Text(L10n.tr("Your primary job, shift clock-in/out, breaks, overtime, and zero ads stay free forever. Upgrade once for multiple jobs, geofence arrival reminders, net tax estimation, PDF/CSV exports, and Widgets.", locale: locale))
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
                comparisonRow(feature: L10n.tr("1 Job Profile + Full Shift & OT Clock", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Custom Pay Periods & Overnight Splits", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Unlimited Jobs & Side Hustles", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Work-Site Geofence Clock Reminders", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("After-Tax Net Pay & Withholding Estimator", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("PDF Timesheets, CSV & Home/Lock Widgets", locale: locale), free: false, pro: true)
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
                    .foregroundStyle(free ? ThemeColors.statusActive : ThemeColors.textSecondary.opacity(0.45))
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

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(pkg.localizedPriceString)
                                .font(.system(.title3, design: .rounded).weight(.bold))
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text(pkg.isLifetime ? L10n.tr("One-time", locale: locale) : L10n.tr("Per year", locale: locale))
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(ThemeColors.textSecondary)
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
                    .foregroundStyle(storeManager.isPro ? ThemeColors.statusActive : ThemeColors.statusBreak)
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
                        SLSyncService.syncAll(preferences: preferences, isPro: true, modelContext: modelContext)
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
                statusBanner = nil
                HapticEngine.impact(.light)
                Task { @MainActor in
                    let restored = await storeManager.restorePurchases()
                    if restored {
                        HapticEngine.success()
                        SLSyncService.syncAll(preferences: preferences, isPro: true, modelContext: modelContext)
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

    private var annualPackage: SLPaywallPackage? {
        storeManager.packages.first(where: { !$0.isLifetime })
    }

    private var legalSection: some View {
        VStack(spacing: 8) {
            if let pkg = selectedPackage, pkg.isLifetime {
                Text(
                    L10n.tr(
                        "%@ (%@) is a one-time non-consumable purchase charged to your Apple Account at confirmation, verified via StoreKit 2, and eligible for Family Sharing with no recurring subscription charges.",
                        locale: locale,
                        arguments: [pkg.localizedTitle, pkg.localizedPriceString]
                    )
                )
                .font(.caption2)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
            }

            if let annualPkg = annualPackage {
                Text(
                    L10n.tr(
                        "%@ (%@ / 1 year) is charged to your Apple Account at confirmation and automatically renews unless canceled at least 24 hours before the end of the current period. Manage or cancel anytime in Apple Account Settings.",
                        locale: locale,
                        arguments: [annualPkg.localizedTitle, annualPkg.localizedPriceString]
                    )
                )
                .font(.caption2)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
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
