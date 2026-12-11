import SwiftData
import SwiftUI

/// Detailed view for a single subscription or free trial with countdown ring,
/// billing breakdown, reminder schedule, Edit/Pause/Resume, and 1-Tap Cancel Guide.
struct SubscriptionDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(RevenueCatManager.self) private var revenueCat

    @Query(sort: \SubscriptionItem.nextRenewalDate) private var allItems: [SubscriptionItem]

    let item: SubscriptionItem

    @State private var showEditSheet = false
    @State private var showCancelGuide = false
    @State private var showDeleteConfirm = false
    @State private var showPaywall = false

    private var activeSlotCount: Int {
        allItems.filter { $0.status == .active || $0.status == .trial }.count
    }

    private var urgency: UrgencyLevel { item.urgencyLevel() }
    private var urgencyColor: Color { ThemeColors.foreground(for: urgency) }

    private var countdownProgress: Double {
        let days = Double(max(0, item.daysUntilDeadline()))
        let window: Double = item.status == .trial ? 14.0 : 30.0
        return max(0.06, min(1.0, 1.0 - (days / window)))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                headerHeroCard
                if item.status == .trial || item.status == .active {
                    countdownAndDeadlineCard
                }
                if item.status != .canceled {
                    primaryCancelActionCard
                } else {
                    canceledSavingsCard
                }
                billingDetailsCard
                remindersCard
                managementActionsCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 32)
        }
        .background(ThemeColors.bgPrimary.ignoresSafeArea())
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") {
                    HapticEngine.selection()
                    showEditSheet = true
                }
                .fontWeight(.semibold)
            }
        }
        .sheet(isPresented: $showEditSheet) {
            NavigationStack {
                SubscriptionFormView(mode: .edit(item)) {
                    syncAfterChange()
                }
            }
            .environment(\.locale, locale)
        }
        .sheet(isPresented: $showCancelGuide) {
            CancelGuideSheetView(item: item)
                .environment(\.locale, locale)
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
                .environment(\.locale, locale)
        }
        .confirmationDialog("Delete Subscription?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                HapticEngine.warning()
                modelContext.delete(item)
                try? modelContext.save()
                syncAfterChange()
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes \(item.name) and cancels its local reminders.")
        }
    }

    // MARK: - Header Hero Card

    private var headerHeroCard: some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                ServiceBrandAvatar(
                    brandColorHex: item.brandColorHex,
                    iconSymbol: item.iconSymbol,
                    monogram: item.monogram,
                    size: 58
                )

                VStack(alignment: .leading, spacing: 5) {
                    Text(item.name)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(ThemeColors.textPrimary)
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        statusBadge
                        Text(item.category.localizedDisplayName)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(ThemeColors.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)
            }

            Divider()
                .overlay(ThemeColors.hairlineBorder)

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.status == .trial ? "Price after trial" : "Recurring price")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(CurrencyFormatting.format(item.amount, currencyCode: item.currencyCode, locale: locale))
                            .font(SubWardTypography.heroAmountCompact)
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textPrimary)
                            .minimumScaleFactor(0.65)
                            .lineLimit(1)
                        Text(item.billingCycle.shortSuffix)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                }

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 2) {
                    Text("Yearly total")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    let yearlyBase = CurrencyConverter.shared.convert(
                        item.yearlyNormalizedAmount,
                        from: item.currencyCode,
                        to: preferences.baseCurrencyCode,
                        overrides: preferences.manualFXOverrides
                    )
                    Text(CurrencyFormatting.format(yearlyBase, currencyCode: preferences.baseCurrencyCode, locale: locale))
                        .font(.headline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                }
            }
        }
        .subWardCard(padding: 18, cornerRadius: 20)
    }

    private var statusBadge: some View {
        let color: Color
        let bg: Color
        switch item.status {
        case .trial:
            color = ThemeColors.urgencyWarning
            bg = ThemeColors.urgencyWarningBg
        case .active:
            color = ThemeColors.brandPrimary
            bg = ThemeColors.brandTint
        case .paused:
            color = ThemeColors.textSecondary
            bg = ThemeColors.bgSubtle
        case .canceled:
            color = ThemeColors.urgencySafe
            bg = ThemeColors.urgencySafeBg
        }

        return Text(item.status.displayName)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(Capsule().fill(bg))
    }

    // MARK: - Countdown Ring Card

    private var countdownAndDeadlineCard: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(urgencyColor.opacity(0.16), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: countdownProgress)
                    .stroke(urgencyColor, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 0) {
                    let hours = item.hoursUntilDeadline()
                    let days = item.daysUntilDeadline()
                    Text(hours < 24 ? "\(max(0, hours))h" : "\(max(0, days))d")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(urgencyColor)
                    Text("left")
                        .font(.caption2)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }
            .frame(width: 66, height: 66)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.status == .trial ? "Safe cancel deadline" : "Next renewal date")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.textPrimary)

                Text(
                    item.cancelDeadlineDate.formatted(
                        Date.FormatStyle(
                            date: .long,
                            time: item.status == .trial ? .shortened : .omitted,
                            locale: locale
                        )
                    )
                )
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(urgencyColor)

                if item.status == .trial && item.billingPlatform.requires24HourEarlyCancel {
                    Text("Adjusted 24h before trial end so \(item.billingPlatform.displayName) doesn't auto-charge.")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if item.trialConvertedAt != nil {
                    Text("Your free trial recently converted to a paid plan.")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.urgencyWarning)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .subWardCard(padding: 16, cornerRadius: 18)
    }

    // MARK: - Honest 1-Tap Cancel Guide CTA

    private var primaryCancelActionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                HapticEngine.impact(.medium)
                showCancelGuide = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.up.right.square.fill")
                    Text("Open Honest Cancel Guide")
                }
            }
            .buttonStyle(
                SubWardPrimaryButtonStyle(
                    backgroundColor: item.status == .trial ? ThemeColors.urgencyCritical : ThemeColors.brandPrimary,
                    foregroundColor: item.status == .trial ? ThemeColors.onUrgencyForeground(for: .critical) : .white
                )
            )

            Text("Takes you straight to the official \(item.billingPlatform.displayName) cancellation flow—no bank logins.")
                .font(.caption)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    private var canceledSavingsCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.title2)
                .foregroundStyle(ThemeColors.urgencySafe)

            VStack(alignment: .leading, spacing: 2) {
                let saved = CurrencyFormatting.format(item.savedAnnualAmount, currencyCode: item.currencyCode, locale: locale)
                Text("Canceled · Saving \(saved)/yr")
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(ThemeColors.urgencySafe)
                if let canceledAt = item.canceledAt {
                    let canceledDateStr = canceledAt.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale))
                    Text("Marked canceled on \(canceledDateStr)")
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }
            Spacer()
        }
        .subWardCard(
            padding: 16,
            cornerRadius: 18,
            fill: ThemeColors.urgencySafeBg,
            border: ThemeColors.urgencySafe.opacity(0.25),
            showsShadow: false
        )
    }

    // MARK: - Billing Metadata

    private var billingDetailsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Billing Details")
                .font(SubWardTypography.cardTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            detailRow(label: L10n.tr("Billed via", locale: locale), value: item.billingPlatform.displayName, icon: item.billingPlatform.sfSymbol)
            detailRow(label: L10n.tr("Cycle", locale: locale), value: item.billingCycle.localizedDisplayName, icon: "arrow.triangle.2.circlepath")
            detailRow(label: L10n.tr("Currency", locale: locale), value: item.currencyCode, icon: "coloncurrencysign.circle")

            if item.status == .trial, let trialEnd = item.trialEndDate {
                detailRow(
                    label: L10n.tr("Trial ends", locale: locale),
                    value: trialEnd.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale)),
                    icon: "clock"
                )
            }

            if !item.paymentMethodLabel.isEmpty {
                detailRow(label: L10n.tr("Payment method", locale: locale), value: item.paymentMethodLabel, icon: "creditcard")
            }

            if !item.notes.isEmpty {
                Divider().overlay(ThemeColors.hairlineBorder)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Notes")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text(item.notes)
                        .font(.subheadline)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .subWardCard(padding: 16, cornerRadius: 18)
    }

    private func detailRow(label: String, value: String, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(ThemeColors.textTertiary)
                .frame(width: 20)
            Text(label)
                .font(.subheadline)
                .foregroundStyle(ThemeColors.textSecondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ThemeColors.textPrimary)
                .multilineTextAlignment(.trailing)
        }
    }

    // MARK: - Reminders Card

    private var remindersCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Scheduled Reminders", systemImage: "bell.badge.fill")
                    .font(SubWardTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                if !revenueCat.isPro && item.status == .active && item.reminderOffsetsMinutes.count > 1 {
                    Text("1 active (Free)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ThemeColors.textTertiary)
                }
            }

            if item.reminderOffsetsMinutes.isEmpty || item.status == .canceled || item.status == .paused {
                Text("No active reminders scheduled for this item.")
                    .font(.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
            } else {
                FlowTagsLayout(spacing: 8) {
                    ForEach(item.reminderOffsetsMinutes.sorted(by: >), id: \.self) { offset in
                        let title = ReminderOffsetOption(rawValue: offset)?.label
                            ?? L10n.tr("%lldh before", locale: locale, arguments: [Int64(max(1, offset / 60))])
                        Text(title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(ThemeColors.brandTint))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .subWardCard(padding: 16, cornerRadius: 18)
    }

    // MARK: - Pause / Resume / Delete

    private var managementActionsCard: some View {
        VStack(spacing: 10) {
            if item.status == .active || item.status == .trial {
                Button {
                    HapticEngine.impact(.light)
                    item.status = .paused
                    item.updatedAt = Date()
                    try? modelContext.save()
                    syncAfterChange()
                } label: {
                    Label("Pause Tracking", systemImage: "pause.circle")
                }
                .buttonStyle(SubWardSecondaryButtonStyle(tint: ThemeColors.textPrimary, background: ThemeColors.bgSubtle))
            } else {
                Button {
                    if !revenueCat.canAddActiveSubscription(currentActiveCount: activeSlotCount) {
                        HapticEngine.warning()
                        showPaywall = true
                        return
                    }
                    HapticEngine.success()
                    item.status = .active
                    item.canceledAt = nil
                    item.savedAnnualAmountDecimalString = nil
                    item.updatedAt = Date()
                    try? modelContext.save()
                    syncAfterChange()
                } label: {
                    Label("Resume Subscription", systemImage: "play.circle.fill")
                }
                .buttonStyle(SubWardSecondaryButtonStyle())
            }

            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                Label("Delete Subscription", systemImage: "trash")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.urgencyCritical)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
        }
    }

    private func syncAfterChange() {
        SubWardSyncService.syncAll(
            items: allItems,
            preferences: preferences,
            isPro: revenueCat.isPro,
            modelContext: modelContext
        )
    }
}

/// Simple wrapping tag layout for reminder badges so long localized labels never clip.
private struct FlowTagsLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: maxWidth.isFinite ? maxWidth : x, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
