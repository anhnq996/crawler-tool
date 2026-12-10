import SwiftData
import SwiftUI

public struct PaywallView: View {
    private enum ActiveModal: Identifiable {
        case privacySheet
        case safari(URL)

        var id: String {
            switch self {
            case .privacySheet: return "privacy-sheet"
            case .safari(let url): return "safari-\(url.absoluteString)"
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(DMStoreManager.self) private var storeManager
    @Environment(AppPreferences.self) private var preferences

    @State private var selectedProductID: String = AppConstants.lifetimeProductID
    @State private var activeModal: ActiveModal? = nil
    @State private var statusBanner: String? = nil

    public init() {}

    private var selectedPackage: DMPaywallPackage? {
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
            .navigationTitle(L10n.tr("DecibelLab Pro", locale: locale))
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
            .sheet(item: $activeModal) { modal in
                switch modal {
                case .privacySheet:
                    LocalPrivacySheetView()
                case .safari(let url):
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
                Image(systemName: "waveform.badge.plus")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)
            }

            Text(L10n.tr("Pay Once. Keep Forever. Zero Ads.", locale: locale))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .multilineTextAlignment(.center)

            Text(L10n.tr("Live dBA/dBC/dBZ metering, FFT spectrum, and microphone calibration stay free forever. Upgrade once for unlimited sessions, monitor alerts, dosimeter analytics, and PDF Evidence Reports.", locale: locale))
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
                comparisonRow(feature: L10n.tr("Zero Ads & Zero Trackers", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Live Meter (dBA/dBC/dBZ, Fast/Slow, FFT)", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Mic Calibration (-15 to +15 dB + Reset)", locale: locale), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Unlimited Saved Sessions (5 free)", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Room Monitor Alerts & Spike Log", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("PDF Evidence Reports, CSV & JSON Export", locale: locale), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Home & Lock Screen Acoustic Widgets", locale: locale), free: false, pro: true)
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
                    .foregroundStyle(free ? ThemeColors.zoneQuiet : ThemeColors.textSecondary.opacity(0.45))
                    .frame(width: 38)
                    .accessibilityLabel(free ? L10n.tr("Included in Free", locale: locale) : L10n.tr("Not in Free", locale: locale))
                Image(systemName: pro ? "checkmark.circle.fill" : "minus")
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .frame(width: 38)
                    .accessibilityLabel(pro ? L10n.tr("Included in Pro", locale: locale) : L10n.tr("Not in Pro", locale: locale))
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

                        Text(
                            pkg.isLifetime
                                ? pkg.localizedPriceString
                                : L10n.tr("%@/yr", locale: locale, arguments: [pkg.localizedPriceString])
                        )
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
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
    }

    private var actionSection: some View {
        VStack(spacing: 12) {
            if let feedback = storeManager.errorMessage ?? statusBanner {
                Text(feedback)
                    .font(AppTypography.caption)
                    .foregroundStyle(storeManager.isPro ? ThemeColors.zoneQuiet : ThemeColors.zoneLoud)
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
                        DMSyncService.syncAll(preferences: preferences, isPro: true, modelContext: modelContext)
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
                        DMSyncService.syncAll(preferences: preferences, isPro: true, modelContext: modelContext)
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
        let lifetimeTitle = L10n.tr("Lifetime Pro", locale: locale)
        let annualTitle = L10n.tr("Annual Pro", locale: locale)
        let lifetimePrice = storeManager.lifetimePriceDisplay
        let annualPrice = storeManager.annualPriceDisplay

        return VStack(spacing: 10) {
            Text(
                L10n.tr(
                    "Payment is charged to your Apple Account at confirmation. %@ (%@) is a one-time non-consumable purchase verified via StoreKit 2 with Family Sharing. %@ (1 Year, %@/year) automatically renews unless canceled at least 24 hours before the end of the current period. Manage or cancel anytime in your Apple Account Settings.",
                    locale: locale,
                    arguments: [lifetimeTitle, lifetimePrice, annualTitle, annualPrice]
                )
            )
            .font(.caption2)
            .foregroundStyle(ThemeColors.textSecondary)
            .multilineTextAlignment(.center)

            HStack(spacing: 14) {
                Button(L10n.tr("Privacy Policy", locale: locale)) {
                    activeModal = .safari(AppConstants.privacyPolicyURL)
                }
                Button(L10n.tr("Support", locale: locale)) {
                    activeModal = .safari(AppConstants.supportURL)
                }
                Button(L10n.tr("Terms (EULA)", locale: locale)) {
                    activeModal = .safari(AppConstants.appleStandardEULAURL)
                }
                Button(L10n.tr("Manage Subscriptions", locale: locale)) {
                    openURL(AppConstants.appleSubscriptionsManageURL)
                }
            }
            .font(.caption)
            .foregroundStyle(ThemeColors.textSecondary)

            Button(L10n.tr("Local Acoustic Privacy Policy", locale: locale)) {
                activeModal = .privacySheet
            }
            .font(.caption2)
            .foregroundStyle(ThemeColors.textSecondary)
        }
        .padding(.top, 4)
    }
}
