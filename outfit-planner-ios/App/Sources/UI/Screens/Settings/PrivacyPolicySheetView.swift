import SwiftUI

/// Bundled, offline-first Privacy Policy sheet transparently explaining ClosetCraft's
/// 100% on-device storage, offline Apple Vision background removal, zero tracking, and minimal permissions.
struct PrivacyPolicySheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    @State private var activeSafariURL: URL? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "lock.shield.fill")
                                .font(.title2)
                                .foregroundStyle(ThemeColors.statusClean)
                            Text(L10n.tr("Your Private Digital Wardrobe", locale: locale))
                                .font(.title3.weight(.bold))
                                .foregroundStyle(ThemeColors.textPrimary)
                        }
                        Text(L10n.tr("No account, no social feed, no ads. Everything stays privately on your iPhone.", locale: locale))
                            .font(.subheadline)
                            .foregroundStyle(ThemeColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .closetCard(
                        padding: 16,
                        cornerRadius: 16,
                        fill: ThemeColors.statusCleanBg,
                        border: ThemeColors.statusClean.opacity(0.24),
                        showsShadow: false
                    )

                    policyCard(
                        title: L10n.tr("100% On-Device Storage", locale: locale),
                        body: L10n.tr("Your wardrobe photos, outfits, wear logs, and packing lists are stored strictly in local SwiftData and PNG files on your device.", locale: locale)
                    )

                    policyCard(
                        title: L10n.tr("Minimal Permissions Only", locale: locale),
                        body: L10n.tr("Camera and Photo Library permissions are only requested when you choose to photograph or import a garment. Background removal runs 100% offline via Apple Vision.", locale: locale)
                    )

                    policyCard(
                        title: L10n.tr("No Account or Tracking", locale: locale),
                        body: L10n.tr("ClosetCraft has no user accounts, no social feeds, no ads, and zero third-party analytics SDKs. Purchases are processed directly by Apple StoreKit 2.", locale: locale)
                    )

                    policyCard(
                        title: L10n.tr("Data & Backups", locale: locale),
                        body: L10n.tr("Automatic local snapshots protect your wardrobe against unexpected data loss.", locale: locale)
                    )

                    VStack(spacing: 10) {
                        Button {
                            activeSafariURL = AppConstants.privacyPolicyURL
                        } label: {
                            Label(L10n.tr("View Online Privacy Policy", locale: locale), systemImage: "safari")
                        }
                        .buttonStyle(ClosetSecondaryButtonStyle())

                        Button {
                            activeSafariURL = AppConstants.supportURL
                        } label: {
                            Label(L10n.tr("Support & FAQ", locale: locale), systemImage: "questionmark.circle")
                        }
                        .buttonStyle(ClosetSecondaryButtonStyle())
                    }
                    .padding(.top, 4)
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

    private func policyCard(title: String, body: String) -> some View {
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
        .closetCard(padding: 15, cornerRadius: 15, showsShadow: false)
    }
}
