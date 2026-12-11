import SwiftUI

/// Bundled, always-available Privacy Policy matching AppStoreMetadata/PRIVACY_POLICY.md.
/// Never 404s offline and transparently discloses local-first storage + anonymous RevenueCat Purchase History.
struct PrivacyPolicySheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    @State private var activeSafariURL: URL? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Privacy Pledge Hero
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "lock.shield.fill")
                                .font(.title2)
                                .foregroundStyle(ThemeColors.urgencySafe)
                                .accessibilityHidden(true)
                            Text(L10n.tr("Privacy-First by Design", locale: locale))
                                .font(.title3.weight(.bold))
                                .foregroundStyle(ThemeColors.textPrimary)
                        }
                        Text(L10n.tr("SubWard is built so your financial life stays yours. No accounts, no bank logins, no tracking pixels, and no data brokers.", locale: locale))
                            .font(.subheadline)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .subWardCard(
                        padding: 16,
                        cornerRadius: 16,
                        fill: ThemeColors.urgencySafeBg,
                        border: ThemeColors.urgencySafe.opacity(0.24),
                        showsShadow: false
                    )

                    policySection(
                        title: L10n.tr("1. Subscription Data Stays On Your Device", locale: locale),
                        body: L10n.tr("All subscriptions, free trials, prices, notes, and reminder schedules are stored locally on your iPhone or iPad using Apple SwiftData. SubWard does not require an account and never uploads your subscription list to our servers.", locale: locale)
                    )

                    policySection(
                        title: L10n.tr("2. 100% On-Device Smart Scan (Apple Vision OCR)", locale: locale),
                        body: L10n.tr("When you scan a receipt or Apple Subscriptions screenshot, text recognition runs exclusively on your device via Apple's Vision framework. Photos are processed in memory and are never transmitted to any external server or third-party AI API.", locale: locale)
                    )

                    policySection(
                        title: L10n.tr("3. Zero Bank Credentials", locale: locale),
                        body: L10n.tr("SubWard never asks for your bank login, Plaid credentials, or credit card numbers. Cancel Guide routes you directly to Apple Subscriptions, other app stores, or the merchant's official billing page.", locale: locale)
                    )

                    policySection(
                        title: L10n.tr("4. In-App Purchases & RevenueCat Disclosure", locale: locale),
                        body: L10n.tr("To verify your SubWard Pro entitlement (Pay-Once Lifetime or Annual) and support Restore Purchases across your devices, SubWard uses Apple StoreKit and RevenueCat. RevenueCat processes anonymous App Store purchase receipts (Purchase History) solely for App Functionality. This data is not linked to your personal identity and is never used for advertising or cross-app tracking.", locale: locale)
                    )

                    policySection(
                        title: L10n.tr("5. Local Notifications & Widgets", locale: locale),
                        body: L10n.tr("Renewal and trial countdown alerts are scheduled locally via Apple UserNotifications. Home Screen and Lock Screen Widgets read a minimal summary stored in your private on-device App Group container.", locale: locale)
                    )

                    policySection(
                        title: L10n.tr("6. Export & Full Deletion", locale: locale),
                        body: L10n.tr("You can export your data anytime as PDF, Excel (.xlsx), or CSV (Free), or JSON backup (Pro), or permanently erase every record and notification from Settings → Delete All Data.", locale: locale)
                    )

                    policySection(
                        title: L10n.tr("7. Contact", locale: locale),
                        body: L10n.tr("Questions about privacy? Email us at %@. Effective date: December 2026.", locale: locale, arguments: [AppConstants.supportEmail])
                    )

                    HStack(spacing: 12) {
                        Button {
                            activeSafariURL = AppConstants.privacyPolicyURL
                        } label: {
                            Label(L10n.tr("Online Privacy Policy", locale: locale), systemImage: "safari")
                        }
                        .buttonStyle(SubWardSecondaryButtonStyle())

                        Button {
                            activeSafariURL = AppConstants.supportURL
                        } label: {
                            Label(L10n.tr("Help & Support", locale: locale), systemImage: "questionmark.circle")
                        }
                        .buttonStyle(SubWardSecondaryButtonStyle())
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle(L10n.tr("Privacy Policy", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("Done", locale: locale)) { dismiss() }
                }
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

    private func policySection(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundStyle(ThemeColors.textPrimary)
            Text(body)
                .font(.subheadline)
                .foregroundStyle(ThemeColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .subWardCard(padding: 15, cornerRadius: 15, showsShadow: false)
    }
}
