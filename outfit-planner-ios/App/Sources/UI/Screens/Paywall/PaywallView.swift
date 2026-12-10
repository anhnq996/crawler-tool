import SwiftUI

/// Transparent, App Store Guideline 3.1.1 / 3.1.2 compliant StoreKit 2 paywall.
/// Highlights honest Pay-Once Lifetime ($19.99) alongside optional Annual ($9.99/yr),
/// with clear Free vs Pro comparison, Restore Purchases, EULA, and Privacy Policy — zero dark patterns.
struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(ClosetStoreManager.self) private var storeManager

    @State private var selectedPackageID: String = ""
    @State private var isPurchasing = false
    @State private var isRestoring = false
    @State private var statusBanner: String? = nil
    @State private var showPrivacySheet = false
    @State private var activeSafariURL: URL? = nil

    private var selectedPackage: PaywallPackage? {
        storeManager.packages.first { $0.id == selectedPackageID }
            ?? storeManager.packages.first(where: \.isLifetime)
            ?? storeManager.packages.first
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 20) {
                        headerSection
                        packageCardsSection
                        noAccountTrustNote
                        comparisonSection
                        legalLinksSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)

                stickyPurchaseFooter
            }
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(ThemeColors.textTertiary)
                    }
                    .accessibilityLabel(L10n.tr("Close", locale: locale))
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Restore", locale: locale)) {
                        Task { await handleRestore() }
                    }
                    .font(.subheadline.weight(.semibold))
                    .disabled(isPurchasing || isRestoring)
                }
            }
            .task {
                if !storeManager.hasLoadedProducts {
                    await storeManager.loadProducts()
                }
                storeManager.refreshLocalizedCopy(locale: locale)
                if selectedPackageID.isEmpty {
                    selectedPackageID = storeManager.packages.first(where: \.isLifetime)?.id
                        ?? storeManager.packages.first?.id
                        ?? ""
                }
            }
            .sheet(isPresented: $showPrivacySheet) {
                PrivacyPolicySheetView()
                    .environment(\.locale, locale)
            }
            .sheet(isPresented: Binding(
                get: { activeSafariURL != nil },
                set: { if !$0 { activeSafariURL = nil } }
            )) {
                if let url = activeSafariURL {
                    SafariView(url: url)
                        .ignoresSafeArea()
                }
            }
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [ThemeColors.accentPrimary.opacity(0.18), ThemeColors.proGold.opacity(0.22)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 72, height: 72)
                Image(systemName: "crown.fill")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(ThemeColors.proGold)
            }

            Text(L10n.tr("ClosetCraft Pro", locale: locale))
                .font(ClosetTypography.editorialHero)
                .multilineTextAlignment(.center)
                .foregroundStyle(ThemeColors.textPrimary)

            Text(L10n.tr("Pay once. No subscriptions required. No AI credits. No ads.", locale: locale))
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(ThemeColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Packages

    private var packageCardsSection: some View {
        VStack(spacing: 12) {
            if storeManager.isPro {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.title2)
                        .foregroundStyle(ThemeColors.statusClean)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("Pro Unlocked", locale: locale))
                            .font(.headline)
                            .foregroundStyle(ThemeColors.statusClean)
                        Text(L10n.tr("Thank you for supporting independent, privacy-first software.", locale: locale))
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                }
                .closetCard(
                    padding: 16,
                    cornerRadius: 16,
                    fill: ThemeColors.statusCleanBg,
                    border: ThemeColors.statusClean.opacity(0.30),
                    showsShadow: false
                )
            } else {
                ForEach(storeManager.packages) { pkg in
                    packageRow(pkg)
                }
            }

            if let errorMsg = statusBanner ?? storeManager.errorMessage {
                Text(errorMsg)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ThemeColors.statusLaundry)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func packageRow(_ pkg: PaywallPackage) -> some View {
        let isSelected = selectedPackage?.id == pkg.id
        return Button {
            HapticEngine.selection()
            selectedPackageID = pkg.id
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                if pkg.isLifetime {
                    Text(pkg.badgeText ?? L10n.tr("Best Value · Pay Once", locale: locale))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(ThemeColors.proGold)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(ThemeColors.proGoldBg))
                }

                HStack(alignment: .center, spacing: 10) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? ThemeColors.accentPrimary : ThemeColors.textTertiary)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(pkg.localizedTitle)
                            .font(.headline)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)

                        Text(pkg.localizedSubtitle)
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .lineLimit(2)
                    }

                    Spacer(minLength: 8)

                    Text(pkg.localizedPriceString)
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                        .layoutPriority(1)
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isSelected ? ThemeColors.accentTint : ThemeColors.bgElevated)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(
                                isSelected ? ThemeColors.accentPrimary : ThemeColors.hairlineBorder,
                                lineWidth: isSelected ? 2 : 1
                            )
                    )
            )
        }
        .buttonStyle(ClosetCardPressStyle())
    }

    // MARK: - Trust Note

    private var noAccountTrustNote: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "person.crop.circle.badge.checkmark")
                .font(.headline)
                .foregroundStyle(ThemeColors.statusClean)
                .padding(.top, 1)

            Text(L10n.tr("No account required. Pro is securely linked to your Apple ID — tap Restore Purchases anytime on any device.", locale: locale))
                .font(.caption.weight(.medium))
                .foregroundStyle(ThemeColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(ThemeColors.statusCleanBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(ThemeColors.statusClean.opacity(0.24), lineWidth: 1)
                )
        )
    }

    // MARK: - Transparent Free vs Pro Comparison

    private var comparisonSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.tr("Free vs Pro", locale: locale))
                    .font(ClosetTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Text(L10n.tr("Free", locale: locale))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ThemeColors.textTertiary)
                    .frame(width: 68, alignment: .center)
                Text(L10n.tr("Pro", locale: locale))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ThemeColors.accentPrimary)
                    .frame(width: 72, alignment: .center)
            }

            Divider().overlay(ThemeColors.hairlineBorder)

            comparisonRow(
                feature: L10n.tr("Garments in Closet", locale: locale),
                free: L10n.tr("Up to 60", locale: locale),
                pro: L10n.tr("Unlimited", locale: locale)
            )
            comparisonRow(
                feature: L10n.tr("Saved Outfits Limit", locale: locale),
                free: L10n.tr("Up to 25", locale: locale),
                pro: L10n.tr("Unlimited", locale: locale)
            )
            comparisonRow(
                feature: L10n.tr("On-Device Background Removal", locale: locale),
                free: L10n.tr("Included Free", locale: locale),
                pro: L10n.tr("Included", locale: locale)
            )
            comparisonRow(
                feature: L10n.tr("Smart Outfit Generator & Pinning", locale: locale),
                free: "—",
                pro: L10n.tr("Included", locale: locale)
            )
            comparisonRow(
                feature: L10n.tr("Cost-Per-Wear & Unworn Insights", locale: locale),
                free: "—",
                pro: L10n.tr("Included", locale: locale)
            )
            comparisonRow(
                feature: L10n.tr("Trip Packing Auto-Deduplication", locale: locale),
                free: "—",
                pro: L10n.tr("Included", locale: locale)
            )
            comparisonRow(
                feature: L10n.tr("CSV Wardrobe Export", locale: locale),
                free: L10n.tr("Included Free", locale: locale),
                pro: L10n.tr("Included", locale: locale)
            )
            comparisonRow(
                feature: L10n.tr("Full JSON Backup & Restore", locale: locale),
                free: "—",
                pro: L10n.tr("Included", locale: locale)
            )
        }
        .closetCard(padding: 16, cornerRadius: 18)
    }

    private func comparisonRow(feature: String, free: String, pro: String) -> some View {
        HStack(spacing: 8) {
            Text(feature)
                .font(.caption.weight(.medium))
                .foregroundStyle(ThemeColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Text(free)
                .font(.caption.weight(.medium))
                .foregroundStyle(ThemeColors.textSecondary)
                .frame(width: 68, alignment: .center)
                .minimumScaleFactor(0.75)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            Text(pro)
                .font(.caption.weight(.bold))
                .foregroundStyle(ThemeColors.accentPrimary)
                .frame(width: 72, alignment: .center)
                .minimumScaleFactor(0.75)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Legal & Restore Links

    private var legalLinksSection: some View {
        let lifetimeTitle = L10n.tr("Lifetime Pro", locale: locale)
        let annualTitle = L10n.tr("Annual Pro", locale: locale)
        let lifetimePrice = storeManager.lifetimePriceDisplay
        let annualPrice = storeManager.annualPriceDisplay

        return VStack(spacing: 12) {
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
            .fixedSize(horizontal: false, vertical: true)

            FlowLayout(spacing: 14) {
                Button(L10n.tr("Restore Purchases", locale: locale)) {
                    Task { await handleRestore() }
                }
                Button(L10n.tr("Terms of Use", locale: locale)) {
                    activeSafariURL = AppConstants.appleStandardEULAURL
                }
                Button(L10n.tr("Privacy Policy", locale: locale)) {
                    showPrivacySheet = true
                }
                Button(L10n.tr("Online Privacy Policy", locale: locale)) {
                    activeSafariURL = AppConstants.privacyPolicyURL
                }
                Button(L10n.tr("Support", locale: locale)) {
                    activeSafariURL = AppConstants.supportURL
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(ThemeColors.textSecondary)
        }
    }

    // MARK: - Sticky Purchase Footer

    private var stickyPurchaseFooter: some View {
        GlassChromeBar {
            if storeManager.isPro {
                Button(L10n.tr("Done", locale: locale)) { dismiss() }
                    .buttonStyle(ClosetPrimaryButtonStyle(backgroundColor: ThemeColors.statusClean))
            } else if let pkg = selectedPackage {
                Button {
                    Task { await handlePurchase(pkg) }
                } label: {
                    if isPurchasing {
                        ProgressView().tint(.white)
                    } else {
                        Text("\(pkg.localizedTitle) · \(pkg.localizedPriceString)")
                    }
                }
                .buttonStyle(ClosetPrimaryButtonStyle())
                .disabled(isPurchasing || isRestoring)
            } else {
                Button(L10n.tr("Continue with Selected Plan", locale: locale)) {
                    Task { await storeManager.loadProducts(forceReload: true) }
                }
                .buttonStyle(ClosetPrimaryButtonStyle())
            }
        }
    }

    private func handlePurchase(_ package: PaywallPackage) async {
        statusBanner = nil
        isPurchasing = true
        defer { isPurchasing = false }

        let succeeded = await storeManager.purchase(package)
        if succeeded {
            HapticEngine.success()
            dismiss()
        } else if let err = storeManager.errorMessage {
            statusBanner = err
        }
    }

    private func handleRestore() async {
        statusBanner = nil
        isRestoring = true
        defer { isRestoring = false }

        let restored = await storeManager.restorePurchases()
        if restored {
            HapticEngine.success()
            dismiss()
        } else {
            statusBanner = storeManager.errorMessage
                ?? L10n.tr("No previous Pro purchases were found for this Apple Account.", locale: locale)
        }
    }
}
