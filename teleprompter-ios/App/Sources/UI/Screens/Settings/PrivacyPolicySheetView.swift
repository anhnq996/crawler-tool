import SwiftUI

public struct PrivacyPolicySheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    CardSurface(padding: 16, cornerRadius: 16, borderColor: ThemeColors.voiceEmerald.opacity(0.28)) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                Image(systemName: "lock.shield.fill")
                                    .font(.title2)
                                    .foregroundStyle(ThemeColors.voiceEmerald)
                                Text(L10n.tr("Privacy-First by Design", locale: locale))
                                    .font(AppTypography.screenTitle)
                                    .foregroundStyle(ThemeColors.textPrimary)
                            }
                            Text(L10n.tr("CueLens runs strictly on your iPhone. Zero accounts, zero cloud uploads, zero ads, and zero analytics trackers.", locale: locale))
                                .font(AppTypography.body)
                                .foregroundStyle(ThemeColors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    policySection(
                        title: L10n.tr("1. Scripts & Video Storage", locale: locale),
                        body: L10n.tr("CueLens stores your scripts and recorded video takes strictly in your local app container on your iPhone. Nothing is ever uploaded to third-party servers.", locale: locale)
                    )

                    policySection(
                        title: L10n.tr("2. Camera, Microphone & Speech", locale: locale),
                        body: L10n.tr("Camera & Microphone record your 1080p or 4K video takes locally. Speech Recognition runs on-device via Apple's Speech framework to scroll your script when you speak. Save-only Photos permission is requested only when you tap Save to Photos.", locale: locale)
                    )

                    policySection(
                        title: L10n.tr("3. In-App Purchases", locale: locale),
                        body: L10n.tr("Pro unlocks and restorations are verified natively through Apple StoreKit 2 linked to your Apple ID with no account login required.", locale: locale)
                    )

                    policySection(
                        title: L10n.tr("4. Home & Lock Screen Widgets", locale: locale),
                        body: L10n.tr("CueLens Widgets read only lightweight script summaries stored locally in your private App Group container.", locale: locale)
                    )

                    policySection(
                        title: L10n.tr("5. Export & Full Deletion", locale: locale),
                        body: L10n.tr("You can export your scripts as JSON or Markdown anytime, or permanently remove all scripts and takes from Settings → Delete All Scripts & Takes.", locale: locale)
                    )

                    policySection(
                        title: L10n.tr("6. Contact", locale: locale),
                        body: L10n.tr("Questions about privacy? Email us at %@.", locale: locale, arguments: [AppConstants.supportEmail])
                    )
                }
                .padding(20)
            }
            .background(ThemeColors.appBackground.ignoresSafeArea())
            .navigationTitle(L10n.tr("Privacy Policy", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }

    private func policySection(title: String, body: String) -> some View {
        CardSurface(padding: 15, cornerRadius: 15) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(ThemeColors.textPrimary)
                Text(body)
                    .font(AppTypography.body)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
