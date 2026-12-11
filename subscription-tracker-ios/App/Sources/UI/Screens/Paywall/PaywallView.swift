import SwiftUI

/// Trustworthy, App Store Guideline 3.1.1 / 3.1.2 compliant RevenueCat / StoreKit 2 paywall.
/// Preselects Hero Pay-Once Lifetime alongside Annual anchor, displays dynamic localized prices,
/// full auto-renewal & 24h cancellation disclosures, Restore Purchases, EULA, Support, and offline + online Privacy Policy.
struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(RevenueCatManager.self) private var revenueCat

    @State private var selectedPackageID: String = ""
    @State private var isPurchasing = false
    @State private var isRestoring = false
    @State private var statusBanner: String? = nil
    @State private var showPrivacySheet = false
    @State private var activeSafariURL: URL? = nil

    private var selectedPackage: PaywallPackage? {
        revenueCat.packages.first { $0.id == selectedPackageID }
            ?? revenueCat.packages.first(where: \.isLifetime)
            ?? revenueCat.packages.first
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
                    .adaptiveReadableWidth()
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
                    .accessibilityLabel("Close")
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Restore") {
                        Task { await handleRestore() }
                    }
                    .font(.subheadline.weight(.semibold))
                    .disabled(isPurchasing || isRestoring)
                }
            }
            .task {
                if !revenueCat.hasLoadedStoreProducts {
                    await revenueCat.loadOfferings()
                }
                revenueCat.refreshLocalizedCopy(locale: locale)
                if selectedPackageID.isEmpty {
                    selectedPackageID = revenueCat.packages.first(where: \.isLifetime)?.id
                        ?? revenueCat.packages.first?.id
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
                            colors: [ThemeColors.brandPrimary.opacity(0.18), ThemeColors.proGold.opacity(0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 72, height: 72)
                Image(systemName: "crown.fill")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(ThemeColors.proGold)
            }

            Text("Take control of every renewal")
                .font(.system(.title2, design: .rounded).weight(.bold))
                .multilineTextAlignment(.center)
                .foregroundStyle(ThemeColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text("One forgotten trial pays for SubWard Pro. Unlimited tracking, Smart Scan OCR, Widgets, Insights, and JSON backups.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(ThemeColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Packages

    private var packageCardsSection: some View {
        VStack(spacing: 12) {
            if revenueCat.isPro {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.title2)
                        .foregroundStyle(ThemeColors.urgencySafe)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("SubWard Pro is Active")
                            .font(.headline)
                            .foregroundStyle(ThemeColors.urgencySafe)
                        Text("All Pro features are unlocked on this device.")
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                }
                .subWardCard(
                    padding: 16,
                    cornerRadius: 16,
                    fill: ThemeColors.urgencySafeBg,
                    border: ThemeColors.urgencySafe.opacity(0.3),
                    showsShadow: false
                )
            } else {
                ForEach(revenueCat.packages) { pkg in
                    packageRow(pkg)
                }
            }

            if let errorMsg = statusBanner ?? revenueCat.errorMessage {
                Text(errorMsg)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ThemeColors.urgencyWarning)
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
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                HStack(alignment: .center, spacing: 10) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? ThemeColors.brandPrimary : ThemeColors.textTertiary)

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

                    VStack(alignment: .trailing, spacing: 1) {
                        Text(pkg.localizedPriceString)
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textPrimary)
                            .layoutPriority(1)
                        Text(pkg.isLifetime ? "One-time" : "Per year")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(ThemeColors.textTertiary)
                    }
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isSelected ? ThemeColors.brandTint : ThemeColors.bgElevated)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(
                                isSelected ? ThemeColors.brandPrimary : ThemeColors.hairlineBorder,
                                lineWidth: isSelected ? 2 : 1
                            )
                    )
            )
        }
        .buttonStyle(SubWardCardPressStyle())
    }

    // MARK: - No Login / Apple ID Trust Note

    private var noAccountTrustNote: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "person.crop.circle.badge.checkmark")
                .font(.headline)
                .foregroundStyle(ThemeColors.urgencySafe)
                .padding(.top, 1)

            Text("No account required. Pro is securely linked to your Apple ID — tap Restore Purchases anytime on any device.")
                .font(.caption.weight(.medium))
                .foregroundStyle(ThemeColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(ThemeColors.urgencySafeBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(ThemeColors.urgencySafe.opacity(0.24), lineWidth: 1)
                )
        )
    }

    // MARK: - Free vs Pro Comparison

    private var comparisonSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Free vs. Pro")
                    .font(SubWardTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Text("Free")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ThemeColors.textTertiary)
                    .frame(width: 58, alignment: .center)
                Text("Pro")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .frame(width: 68, alignment: .center)
            }

            Divider().overlay(ThemeColors.hairlineBorder)

            comparisonRow(feature: L10n.tr("Active subscriptions & trials", locale: locale), free: L10n.tr("5", locale: locale), pro: L10n.tr("Unlimited", locale: locale))
            comparisonRow(feature: L10n.tr("Deadline-aware Trial Radar", locale: locale), free: "✓", pro: "✓")
            comparisonRow(feature: L10n.tr("Smart Scan Vision OCR", locale: locale), free: L10n.tr("1 scan", locale: locale), pro: L10n.tr("Unlimited", locale: locale))
            comparisonRow(feature: L10n.tr("Home & Lock Screen Widgets", locale: locale), free: L10n.tr("Preview", locale: locale), pro: L10n.tr("Live", locale: locale))
            comparisonRow(feature: L10n.tr("Category Charts & 12-Mo Forecast", locale: locale), free: "—", pro: "✓")
            comparisonRow(feature: L10n.tr("Custom multi-stage reminders", locale: locale), free: L10n.tr("1/sub", locale: locale), pro: L10n.tr("Up to 5", locale: locale))
            comparisonRow(feature: L10n.tr("PDF, Excel & CSV Export", locale: locale), free: "✓", pro: "✓")
            comparisonRow(feature: L10n.tr("JSON Backup & Restore", locale: locale), free: "—", pro: "✓")
        }
        .subWardCard(padding: 16, cornerRadius: 18)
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
                .frame(width: 58, alignment: .center)
                .minimumScaleFactor(0.8)
            Text(pro)
                .font(.caption.weight(.bold))
                .foregroundStyle(ThemeColors.brandPrimary)
                .frame(width: 68, alignment: .center)
                .minimumScaleFactor(0.8)
        }
    }

    // MARK: - Legal & Restore Links

    private var legalLinksSection: some View {
        let lifetimePkg = revenueCat.packages.first(where: \.isLifetime)
        let annualPkg = revenueCat.packages.first(where: { !$0.isLifetime })

        return VStack(spacing: 10) {
            if let lifetimePkg, let annualPkg {
                Text(
                    L10n.tr(
                        "Payment is charged to your Apple Account at confirmation. %@ (%@) is a one-time non-consumable purchase with Family Sharing included. %@ (1 Year, %@/year) automatically renews unless canceled at least 24 hours before the end of the current period. Manage or cancel anytime in your Apple Account Settings.",
                        locale: locale,
                        arguments: [
                            lifetimePkg.localizedTitle,
                            lifetimePkg.localizedPriceString,
                            annualPkg.localizedTitle,
                            annualPkg.localizedPriceString
                        ]
                    )
                )
                .font(.caption2)
                .foregroundStyle(ThemeColors.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            } else if let pkg = selectedPackage, !pkg.isLifetime {
                Text(
                    L10n.tr(
                        "Annual subscription (%@/year) automatically renews unless canceled at least 24 hours before the end of the current period. Manage or cancel anytime in your Apple Account Settings.",
                        locale: locale,
                        arguments: [pkg.localizedPriceString]
                    )
                )
                .font(.caption2)
                .foregroundStyle(ThemeColors.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(L10n.tr("One-time purchase billed to your Apple Account. Family Sharing supported. No recurring subscription charges.", locale: locale))
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 12) {
                Button(L10n.tr("Restore Purchases", locale: locale)) {
                    Task { await handleRestore() }
                }
                Text("·").foregroundStyle(ThemeColors.textTertiary)
                Button(L10n.tr("Terms of Use", locale: locale)) {
                    activeSafariURL = AppConstants.appleStandardEULAURL
                }
                Text("·").foregroundStyle(ThemeColors.textTertiary)
                Button(L10n.tr("Privacy Policy", locale: locale)) {
                    showPrivacySheet = true
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(ThemeColors.textSecondary)

            HStack(spacing: 12) {
                Button(L10n.tr("Online Privacy Policy", locale: locale)) {
                    activeSafariURL = AppConstants.privacyPolicyURL
                }
                Text("·").foregroundStyle(ThemeColors.textTertiary)
                Button(L10n.tr("Help & Support", locale: locale)) {
                    activeSafariURL = AppConstants.supportURL
                }
                Text("·").foregroundStyle(ThemeColors.textTertiary)
                Button(L10n.tr("Manage Subscriptions", locale: locale)) {
                    openURL(AppConstants.appleSubscriptionsManageURL)
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(ThemeColors.textSecondary)
        }
    }

    // MARK: - Sticky Purchase Footer

    private var stickyPurchaseFooter: some View {
        GlassChromeBar {
            VStack(spacing: 8) {
                if revenueCat.isPro {
                    Button("Done") { dismiss() }
                        .buttonStyle(SubWardPrimaryButtonStyle(backgroundColor: ThemeColors.urgencySafe))
                } else if let pkg = selectedPackage {
                    Button {
                        Task { await handlePurchase(pkg) }
                    } label: {
                        if isPurchasing {
                            ProgressView().tint(.white)
                        } else if pkg.isLifetime {
                            Text("Unlock Lifetime Pro · \(pkg.localizedPriceString)")
                        } else {
                            Text("Continue Annual · \(pkg.localizedPriceString)/yr")
                        }
                    }
                    .buttonStyle(SubWardPrimaryButtonStyle())
                    .disabled(isPurchasing || isRestoring)

                    footerComplianceDisclosure(for: pkg)
                } else {
                    Button("Continue") {
                        Task { await revenueCat.loadOfferings() }
                    }
                    .buttonStyle(SubWardPrimaryButtonStyle())
                }
            }
            .adaptiveReadableWidth()
        }
    }

    @ViewBuilder
    private func footerComplianceDisclosure(for pkg: PaywallPackage) -> some View {
        VStack(spacing: 4) {
            if pkg.isLifetime {
                Text(
                    L10n.tr(
                        "One-time purchase (%@). Annual plan auto-renews unless canceled 24h prior.",
                        locale: locale,
                        arguments: [pkg.localizedPriceString]
                    )
                )
                .font(.caption2)
                .foregroundStyle(ThemeColors.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(
                    L10n.tr(
                        "Auto-renews at %@/yr unless canceled at least 24h before renewal.",
                        locale: locale,
                        arguments: [pkg.localizedPriceString]
                    )
                )
                .font(.caption2)
                .foregroundStyle(ThemeColors.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Button(L10n.tr("Terms of Use", locale: locale)) {
                    activeSafariURL = AppConstants.appleStandardEULAURL
                }
                Text("·").foregroundStyle(ThemeColors.textTertiary)
                Button(L10n.tr("Privacy Policy", locale: locale)) {
                    activeSafariURL = AppConstants.privacyPolicyURL
                }
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(ThemeColors.textSecondary)
        }
    }

    private func handlePurchase(_ package: PaywallPackage) async {
        statusBanner = nil
        isPurchasing = true
        defer { isPurchasing = false }

        let succeeded = await revenueCat.purchase(package)
        if succeeded {
            HapticEngine.success()
            dismiss()
        } else if let err = revenueCat.errorMessage {
            statusBanner = err
        }
    }

    private func handleRestore() async {
        statusBanner = nil
        isRestoring = true
        defer { isRestoring = false }

        let restored = await revenueCat.restorePurchases()
        if restored {
            HapticEngine.success()
            dismiss()
        } else {
            statusBanner = revenueCat.errorMessage ?? L10n.tr("No previous Pro purchases were found for this Apple Account.", locale: locale)
        }
    }
}
