import SwiftData
import SwiftUI
import UIKit

/// Honest 1-Tap Cancel Guide using `billedVia`-first routing:
/// Apple Subscriptions / Google Play / Direct Web via SFSafariViewController / Carrier steps,
/// interactive checklist, celebratory "Mark as Canceled" savings update, and "Report broken link".
struct CancelGuideSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(RevenueCatManager.self) private var revenueCat

    @Query(sort: \SubscriptionItem.nextRenewalDate) private var allItems: [SubscriptionItem]

    let item: SubscriptionItem

    @State private var previewPlatform: BillingPlatform
    @State private var completedSteps: Set<Int> = []
    @State private var safariURL: URL?
    @State private var didMarkCanceled = false
    @State private var mailUnavailableAlert = false

    init(item: SubscriptionItem) {
        self.item = item
        self._previewPlatform = State(initialValue: item.billingPlatform)
    }

    private var matchedTemplate: ServiceTemplate? {
        ServiceCatalog.template(byID: item.templateID)
    }

    private var resolvedDirectURL: URL? {
        if let custom = item.cancelURLString,
           let url = SafariView.sanitizedWebURL(from: custom) {
            return url
        }
        if let templateURL = matchedTemplate?.manageURLString,
           let url = SafariView.sanitizedWebURL(from: templateURL) {
            return url
        }
        return nil
    }

    private var safeSearchHelpURL: URL? {
        let query = "how to cancel \(item.name) subscription"
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return nil
        }
        return URL(string: "https://www.google.com/search?q=\(encoded)")
    }

    private var steps: [String] {
        switch previewPlatform {
        case .directWeb:
            if let template = matchedTemplate, !template.cancelStepKeys.isEmpty {
                return template.localizedCancelSteps
            }
            return ServiceCatalog.localizedSteps(for: .directWeb)
        default:
            return ServiceCatalog.localizedSteps(for: previewPlatform)
        }
    }

    private var primaryActionTitle: String {
        switch previewPlatform {
        case .appleAppStore:
            return L10n.tr("Open Apple Subscriptions", locale: locale)
        case .googlePlay:
            return L10n.tr("Open Google Play Subscriptions", locale: locale)
        case .directWeb:
            return resolvedDirectURL != nil
                ? L10n.tr("Open Official Cancellation Page", locale: locale)
                : L10n.tr("Search Official Cancel Steps", locale: locale)
        case .carrier, .other:
            return L10n.tr("Search Provider Cancel Steps", locale: locale)
        }
    }

    private var yearlySavingsFormatted: String {
        CurrencyFormatting.format(item.yearlyNormalizedAmount, currencyCode: item.currencyCode, locale: locale)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Header service card
                    HStack(spacing: 12) {
                        ServiceBrandAvatar(
                            brandColorHex: item.brandColorHex,
                            iconSymbol: item.iconSymbol,
                            monogram: item.monogram,
                            size: 48
                        )

                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.name)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(ThemeColors.textPrimary)
                            Text("Potential savings: \(yearlySavingsFormatted)/yr")
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(ThemeColors.urgencySafe)
                        }

                        Spacer()
                    }
                    .subWardCard(padding: 16, cornerRadius: 18)

                    // Honesty banner
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.headline)
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .padding(.top, 2)
                        Text("We guide you directly to the official cancellation page—no bank credentials or fake auto-cancel claims.")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(ThemeColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(ThemeColors.brandTint)
                    )

                    // Billed-via routing picker
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Where are you billed?")
                            .font(SubWardTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)

                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                ForEach(BillingPlatform.allCases) { platform in
                                    Button {
                                        HapticEngine.selection()
                                        previewPlatform = platform
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: platform.sfSymbol)
                                                .font(.caption.weight(.semibold))
                                            Text(platform.displayName)
                                                .font(.caption.weight(.semibold))
                                                .lineLimit(1)
                                        }
                                        .foregroundStyle(
                                            previewPlatform == platform ? .white : ThemeColors.textSecondary
                                        )
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(
                                            Capsule(style: .continuous)
                                                .fill(
                                                    previewPlatform == platform
                                                        ? ThemeColors.brandPrimary
                                                        : ThemeColors.bgSubtle
                                                )
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.trailing, 28)
                        }
                        .scrollIndicators(.hidden)
                        .overlay(alignment: .trailing) {
                            LinearGradient(
                                colors: [ThemeColors.bgPrimary.opacity(0), ThemeColors.bgPrimary],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: 28)
                            .allowsHitTesting(false)
                        }

                        if previewPlatform != item.billingPlatform {
                            Button {
                                HapticEngine.selection()
                                persistPreviewPlatform()
                            } label: {
                                Label(
                                    L10n.tr("Save %@ as billing platform", locale: locale, arguments: [previewPlatform.displayName]),
                                    systemImage: "checkmark.circle"
                                )
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(ThemeColors.brandPrimary)
                            }
                            .buttonStyle(.plain)
                        }

                        if previewPlatform.requires24HourEarlyCancel && item.status == .trial {
                            Text("Tip: \(previewPlatform.displayName) can auto-renew up to 24 hours before a trial ends.")
                                .font(.caption)
                                .foregroundStyle(ThemeColors.urgencyWarning)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    // 1-Tap Official Destination Button
                    Button {
                        HapticEngine.impact(.medium)
                        openCancelDestination()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.up.right.square.fill")
                            Text(primaryActionTitle)
                        }
                    }
                    .buttonStyle(SubWardPrimaryButtonStyle())

                    // 2-Step Interactive Checklist
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Quick Checklist")
                            .font(SubWardTypography.cardTitle)
                            .foregroundStyle(ThemeColors.textPrimary)

                        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                            Button {
                                HapticEngine.selection()
                                if completedSteps.contains(index) {
                                    completedSteps.remove(index)
                                } else {
                                    completedSteps.insert(index)
                                }
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    Image(systemName: completedSteps.contains(index) ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(
                                            completedSteps.contains(index)
                                                ? ThemeColors.urgencySafe
                                                : ThemeColors.textTertiary
                                        )

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Step \(index + 1)")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(ThemeColors.textTertiary)
                                        Text(step)
                                            .font(.subheadline)
                                            .foregroundStyle(ThemeColors.textPrimary)
                                            .strikethrough(completedSteps.contains(index))
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(12)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(ThemeColors.bgElevated)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                                        )
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Celebratory Mark as Canceled
                    if didMarkCanceled {
                        HStack(spacing: 12) {
                            Image(systemName: "party.popper.fill")
                                .font(.title2)
                                .foregroundStyle(ThemeColors.urgencySafe)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Nice save! Marked as canceled.")
                                    .font(.headline)
                                    .foregroundStyle(ThemeColors.urgencySafe)
                                Text("Added \(yearlySavingsFormatted)/yr to your Money Saved total.")
                                    .font(.caption)
                                    .monospacedDigit()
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
                        .transition(.scale.combined(with: .opacity))
                    } else {
                        Button {
                            markItemCanceled()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.seal.fill")
                                Text("I've Canceled It — Mark Canceled")
                            }
                        }
                        .buttonStyle(
                            SubWardPrimaryButtonStyle(
                                backgroundColor: ThemeColors.urgencySafe
                            )
                        )
                    }

                    // Report broken link mailto
                    Button {
                        reportBrokenLink()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "flag")
                            Text("Report broken link")
                        }
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(ThemeColors.textTertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle("Cancel Guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: Binding(
                get: { safariURL != nil },
                set: { if !$0 { safariURL = nil } }
            )) {
                if let url = safariURL {
                    SafariView(url: url)
                        .ignoresSafeArea()
                }
            }
            .alert("Mail App Unavailable", isPresented: $mailUnavailableAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Support email (\(AppConstants.supportEmail)) has been copied to your clipboard.")
            }
        }
    }

    private func persistPreviewPlatform() {
        item.billingPlatform = previewPlatform
        item.updatedAt = Date()
        try? modelContext.save()
        SubWardSyncService.syncAll(
            items: allItems,
            preferences: preferences,
            isPro: revenueCat.isPro,
            modelContext: modelContext
        )
    }

    private func openCancelDestination() {
        switch previewPlatform {
        case .appleAppStore:
            openURL(AppConstants.appleSubscriptionsManageURL)
        case .googlePlay:
            safariURL = AppConstants.googlePlaySubscriptionsManageURL
        case .directWeb:
            if let url = resolvedDirectURL {
                safariURL = url
            } else if let search = safeSearchHelpURL {
                safariURL = search
            }
        case .carrier, .other:
            if let search = safeSearchHelpURL {
                safariURL = search
            }
        }
    }

    private func markItemCanceled() {
        HapticEngine.success()
        item.billingPlatform = previewPlatform
        if reduceMotion {
            item.markAsCanceled(at: Date())
            didMarkCanceled = true
        } else {
            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                item.markAsCanceled(at: Date())
                didMarkCanceled = true
            }
        }
        try? modelContext.save()
        SubWardSyncService.syncAll(
            items: allItems,
            preferences: preferences,
            isPro: revenueCat.isPro,
            modelContext: modelContext
        )
    }

    private func reportBrokenLink() {
        let subject = "Broken Cancel Link: \(item.name)"
        let urlInfo = resolvedDirectURL?.absoluteString ?? "None"
        let body = "Service: \(item.name)\nPlatform: \(previewPlatform.displayName)\nURL: \(urlInfo)\n"
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = AppConstants.supportEmail
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body)
        ]
        if let mailURL = components.url {
            openURL(mailURL) { accepted in
                if !accepted {
                    UIPasteboard.general.string = AppConstants.supportEmail
                    mailUnavailableAlert = true
                }
            }
        } else {
            UIPasteboard.general.string = AppConstants.supportEmail
            mailUnavailableAlert = true
        }
    }
}
