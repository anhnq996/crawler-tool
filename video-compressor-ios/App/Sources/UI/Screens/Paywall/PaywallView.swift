import SwiftData
import SwiftUI

public struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(AppPreferences.self) private var preferences
    @Environment(VCStoreManager.self) private var storeManager

    @State private var selectedProductID: String = AppConstants.lifetimeProductID
    @State private var activeSafariURL: URL? = nil
    @State private var statusBanner: String? = nil

    public init() {}

    private var selectedPackage: VCPaywallPackage? {
        storeManager.packages.first(where: { $0.productID == selectedProductID })
            ?? storeManager.packages.first
    }

    public var body: some View {
        let _ = preferences.selectedLanguageCode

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
            .navigationTitle(L10n.tr("ClipSlim Pro"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Close")) {
                        dismiss()
                    }
                }
            }
            .task {
                if storeManager.packages.isEmpty {
                    await storeManager.loadProducts()
                }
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
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(ThemeColors.brandPrimary)
            }

            Text(L10n.tr("Pay Once. Keep Forever. Zero Ads."))
                .font(.system(.title2, design: .rounded).weight(.bold))
                .multilineTextAlignment(.center)

            Text(L10n.tr("Single-video compression for Discord, WhatsApp, Email, and Balanced HEVC stays free forever. Upgrade once for Batch Queue, Custom Target MB, and Storage Widgets."))
                .font(AppTypography.body)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    private var comparisonCard: some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(spacing: 12) {
                HStack {
                    Text(L10n.tr("Included Features"))
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    HStack(spacing: 22) {
                        Text(L10n.tr("Free"))
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .frame(width: 38)
                        Text(L10n.tr("Pro"))
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .frame(width: 38)
                    }
                }
                Divider()
                comparisonRow(feature: L10n.tr("Zero Ads & Zero Tracking"), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Balanced HEVC, Discord, WhatsApp & Email"), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Save to Photos & Metadata Preservation"), free: true, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Multi-Video Batch Queue"), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Custom Target MB Slider (2–500 MB)"), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Manual Codec, Resolution & FPS Controls"), free: false, pro: true)
                Divider()
                comparisonRow(feature: L10n.tr("Home & Lock Screen Storage Widgets"), free: false, pro: true)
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
                    .foregroundStyle(free ? ThemeColors.savingsEmerald : ThemeColors.textSecondary.opacity(0.5))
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
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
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
            }
        }
    }

    private var actionSection: some View {
        VStack(spacing: 12) {
            if let message = storeManager.errorMessage ?? statusBanner {
                Text(message)
                    .font(AppTypography.caption)
                    .foregroundStyle(storeManager.isPro ? ThemeColors.savingsEmerald : ThemeColors.customAmber)
                    .multilineTextAlignment(.center)
            }

            if storeManager.isPro {
                StatusPillBadge(text: L10n.tr("ClipSlim Pro Is Active on This Device"), color: ThemeColors.savingsEmerald)
            }

            Button {
                guard let pkg = selectedPackage else { return }
                HapticEngine.impact(.medium)
                Task {
                    let success = await storeManager.purchase(pkg)
                    if success {
                        HapticEngine.success()
                        VCSyncService.syncAll(preferences: preferences, isPro: true, modelContext: modelContext)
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
                                ? L10n.tr("Unlock Lifetime Pro — %@", pkg.localizedPriceString)
                                : L10n.tr("Subscribe Annually — %@", pkg.localizedPriceString)
                        )
                    } else {
                        Text(L10n.tr("Continue"))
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
                        VCSyncService.syncAll(preferences: preferences, isPro: true, modelContext: modelContext)
                        statusBanner = L10n.tr("Pro purchase restored successfully.")
                        dismiss()
                    } else {
                        statusBanner = L10n.tr("No active App Store purchases found for this Apple ID.")
                    }
                }
            } label: {
                Label(L10n.tr("Restore Purchases"), systemImage: "arrow.clockwise.circle.fill")
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(ThemeColors.brandPrimary.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .disabled(storeManager.isLoading)
        }
    }

    private var legalSection: some View {
        VStack(spacing: 8) {
            Text(L10n.tr("Payment is charged to your Apple ID at confirmation. Lifetime Pro is a one-time non-consumable purchase verified directly with StoreKit 2 and eligible for Family Sharing."))
                .font(.caption2)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 16) {
                Button(L10n.tr("Privacy Policy")) {
                    activeSafariURL = AppConstants.privacyPolicyURL
                }
                Button(L10n.tr("Terms (EULA)")) {
                    activeSafariURL = AppConstants.appleStandardEULAURL
                }
                Button(L10n.tr("Manage Subscriptions")) {
                    openURL(AppConstants.appleSubscriptionsManageURL)
                }
            }
            .font(.caption)
            .foregroundStyle(ThemeColors.textSecondary)
        }
        .padding(.top, 4)
    }
}
