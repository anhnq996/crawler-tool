import SwiftData
import SwiftUI

/// Tab 1: Today Dashboard — Profile switcher (Self/Mom/Dad), Latest Reading Hero Card with AHA pill,
/// quick Manual & Camera OCR actions, 7-day average, Morning vs Evening split, and Recent Readings.
struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(BPStoreManager.self) private var storeManager

    @Query(sort: \BPProfile.createdAt, order: .forward) private var profiles: [BPProfile]
    @Query(sort: \BPReading.measuredAt, order: .reverse) private var allReadings: [BPReading]

    @State private var readingPendingDelete: BPReading? = nil
    @State private var showAddProfileSheet = false

    private var activeProfile: BPProfile? {
        ActiveProfileResolver.resolve(profiles: profiles, preferences: preferences)
    }

    private var profileReadings: [BPReading] {
        guard let activeProfile else { return allReadings }
        return allReadings.filter { $0.profileID == activeProfile.id }
    }

    private var latestReading: BPReading? {
        profileReadings.first
    }

    private var sevenDaySummary: BPPeriodSummary {
        BPAnalytics.summarize(
            readings: profileReadings,
            profileID: nil,
            range: .sevenDays,
            referenceDate: Date(),
            calendar: .current
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let latest = latestReading {
                        latestReadingHeroCard(latest)
                    } else {
                        emptyStateHeroCard
                    }

                    quickActionsStrip

                    if !profileReadings.isEmpty {
                        sevenDayMetricsSection
                        morningEveningCard
                        recentReadingsSection
                    }

                    medicalCompanionNoticeFooter
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle(L10n.tr("Today", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    profileSwitcherMenu
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        HapticEngine.impact(.light)
                        router.presentLog(mode: .manual)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                            Text(L10n.tr("Quick Log", locale: locale))
                                .font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(ThemeColors.brandPrimary)
                    }
                    .accessibilityLabel(L10n.tr("Log Reading", locale: locale))
                }
            }
            .sheet(isPresented: $showAddProfileSheet) {
                ProfileEditorSheet(
                    existingProfile: nil,
                    onSave: { created in
                        preferences.selectedProfileID = created.id
                        BPSyncService.syncAll(
                            preferences: preferences,
                            isPro: storeManager.isPro,
                            modelContext: modelContext
                        )
                    }
                )
                .environment(\.locale, locale)
            }
            .confirmationDialog(
                L10n.tr("Delete Reading?", locale: locale),
                isPresented: Binding(
                    get: { readingPendingDelete != nil },
                    set: { if !$0 { readingPendingDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button(L10n.tr("Delete", locale: locale), role: .destructive) {
                    if let target = readingPendingDelete {
                        deleteReading(target)
                    }
                    readingPendingDelete = nil
                }
                Button(L10n.tr("Cancel", locale: locale), role: .cancel) {
                    readingPendingDelete = nil
                }
            } message: {
                Text(L10n.tr("This reading will be permanently removed from this device.", locale: locale))
            }
        }
    }

    // MARK: - Profile Switcher

    private var profileSwitcherMenu: some View {
        Menu {
            ForEach(profiles) { profile in
                Button {
                    HapticEngine.selection()
                    preferences.selectedProfileID = profile.id
                } label: {
                    HStack {
                        Text(profile.displayTitle)
                        if profile.id == activeProfile?.id {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }

            Divider()

            Button {
                HapticEngine.selection()
                if storeManager.canAddProfile(currentCount: profiles.count) {
                    showAddProfileSheet = true
                } else {
                    router.showPaywall = true
                }
            } label: {
                Label(
                    storeManager.canAddProfile(currentCount: profiles.count)
                        ? L10n.tr("Add Profile", locale: locale)
                        : "\(L10n.tr("Add Profile", locale: locale)) (\(L10n.tr("Pro", locale: locale)))",
                    systemImage: "person.badge.plus"
                )
            }
        } label: {
            HStack(spacing: 7) {
                BPProfileAvatar(
                    initials: activeProfile?.initials ?? "ME",
                    accentHex: activeProfile?.accentColorHex ?? ProfileAvatarColor.blue.hex,
                    size: 26
                )
                Text(activeProfile?.displayTitle ?? L10n.tr("Me", locale: locale))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ThemeColors.textPrimary)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(ThemeColors.textTertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .fill(ThemeColors.bgElevated)
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                    )
            )
        }
        .accessibilityLabel(L10n.tr("Switch Profile", locale: locale))
    }

    // MARK: - Latest Reading Hero Card

    private func latestReadingHeroCard(_ reading: BPReading) -> some View {
        Button {
            HapticEngine.selection()
            router.presentReadingDetail(reading.id)
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.tr("Latest Reading", locale: locale))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ThemeColors.textSecondary)
                        Text(BPFormatting.formatDateTime(reading.measuredAt, locale: locale))
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textTertiary)
                    }
                    Spacer(minLength: 8)
                    BPCategoryBadge(category: reading.category)
                }

                // Oversized Senior-Legible Vitals Readout
                HStack(alignment: .lastTextBaseline, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(reading.formattedReading)
                            .pulseHeroReadingStyle()
                            .foregroundStyle(ThemeColors.textPrimary)
                        Text(L10n.tr("mmHg", locale: locale))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ThemeColors.textTertiary)
                    }

                    Spacer(minLength: 6)

                    if let pulse = reading.pulse {
                        VStack(alignment: .trailing, spacing: 2) {
                            HStack(spacing: 4) {
                                Image(systemName: "heart.fill")
                                    .font(.caption)
                                    .foregroundStyle(ThemeColors.pulseRose)
                                Text("\(pulse)")
                                    .font(.system(.title2, design: .rounded).weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(ThemeColors.textPrimary)
                            }
                            Text(L10n.tr("bpm", locale: locale))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(ThemeColors.textTertiary)
                        }
                    }
                }

                // Metadata strip (Arm, Posture, Target, Low BP Notice)
                HStack(spacing: 8) {
                    Label(L10n.tr(reading.arm.localizedTitleKey, locale: locale), systemImage: reading.arm.sfSymbol)
                    Text("·")
                    Label(L10n.tr(reading.posture.localizedTitleKey, locale: locale), systemImage: reading.posture.sfSymbol)
                    Spacer(minLength: 4)
                    if reading.isLowBloodPressure {
                        LowBPBadge()
                    }
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(ThemeColors.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

                // Clinical Guidance Banner (highlighted strongly for Crisis or Low BP)
                if reading.category.isCrisis {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "cross.circle.fill")
                            .font(.headline)
                            .foregroundStyle(ThemeColors.bpCrisis)
                        Text(L10n.tr(reading.category.localizedGuidanceKey, locale: locale))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ThemeColors.bpCrisis)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(ThemeColors.bpCrisisBg)
                    )
                } else if reading.isLowBloodPressure {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "info.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(ThemeColors.lowBP)
                        Text(L10n.tr("This reading is below 90/60 mmHg. If you feel dizzy or faint, rest and consult a healthcare professional.", locale: locale))
                            .font(.caption)
                            .foregroundStyle(ThemeColors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(11)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(ThemeColors.lowBPBg)
                    )
                }
            }
            .pulseCard(
                padding: 18,
                cornerRadius: 20,
                border: reading.category.isCrisis
                    ? ThemeColors.bpCrisis.opacity(0.45)
                    : ThemeColors.hairlineBorder
            )
        }
        .buttonStyle(PulseCardPressStyle())
    }

    // MARK: - Empty State Hero

    private var emptyStateHeroCard: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(ThemeColors.brandTint)
                    .frame(width: 64, height: 64)
                Image(systemName: "heart.text.square.fill")
                    .font(.title.weight(.semibold))
                    .foregroundStyle(ThemeColors.brandPrimary)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 6) {
                Text(L10n.tr("No Readings Yet", locale: locale))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(ThemeColors.textPrimary)
                Text(L10n.tr("Log your first blood pressure reading from your cuff monitor to see your AHA category and trends.", locale: locale))
                    .font(.subheadline)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 10) {
                Button {
                    HapticEngine.impact(.light)
                    router.presentLog(mode: .manual)
                } label: {
                    Label(L10n.tr("Add First Reading", locale: locale), systemImage: "plus")
                }
                .buttonStyle(PulsePrimaryButtonStyle())

                Button {
                    HapticEngine.impact(.light)
                    _ = DemoDataSeeder.seedIfNeeded(into: modelContext, locale: locale, forceReset: false)
                    try? modelContext.save()
                    BPSyncService.syncAll(
                        preferences: preferences,
                        isPro: storeManager.isPro,
                        modelContext: modelContext
                    )
                } label: {
                    Text(L10n.tr("Explore with Sample Data", locale: locale))
                }
                .buttonStyle(PulseSecondaryButtonStyle())
            }
        }
        .pulseCard(padding: 22, cornerRadius: 20)
    }

    // MARK: - Quick Actions Strip (Manual + Camera OCR)

    private var quickActionsStrip: some View {
        HStack(spacing: 12) {
            Button {
                HapticEngine.impact(.light)
                router.presentLog(mode: .manual)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .font(.headline)
                    Text(L10n.tr("Log Reading", locale: locale))
                }
            }
            .buttonStyle(PulsePrimaryButtonStyle())

            Button {
                HapticEngine.impact(.light)
                router.presentLog(mode: .scanner)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "camera.viewfinder")
                        .font(.headline)
                    Text(L10n.tr("Scan Monitor", locale: locale))
                }
            }
            .buttonStyle(PulseSecondaryButtonStyle())
        }
    }

    // MARK: - 7-Day Average + Hemodynamics Summary

    private var sevenDayMetricsSection: some View {
        let overall = sevenDaySummary.overall
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.tr("7-Day Average", locale: locale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)

                if let overall {
                    Text(overall.formattedAverage)
                        .font(PulseTypography.metricValue)
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    BPCategoryBadge(category: overall.category, compact: true)
                } else {
                    Text("—")
                        .font(PulseTypography.metricValue)
                        .foregroundStyle(ThemeColors.textTertiary)
                    Text(L10n.tr("No data for this range", locale: locale))
                        .font(.caption2)
                        .foregroundStyle(ThemeColors.textTertiary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .pulseCard(padding: 15, cornerRadius: 16)

            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.tr("Period Trend", locale: locale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)

                if let overall {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("PP", locale: locale))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(ThemeColors.textTertiary)
                            Text("\(Int(overall.avgPulsePressure.rounded()))")
                                .font(.system(.title3, design: .rounded).weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(ThemeColors.textPrimary)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("MAP", locale: locale))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(ThemeColors.textTertiary)
                            Text("\(Int(overall.avgMAP.rounded()))")
                                .font(.system(.title3, design: .rounded).weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(ThemeColors.textPrimary)
                        }
                    }

                    trendBadge(for: sevenDaySummary.trendDelta)
                } else {
                    Text("—")
                        .font(PulseTypography.metricValue)
                        .foregroundStyle(ThemeColors.textTertiary)
                    Text(L10n.tr("Steady", locale: locale))
                        .font(.caption2)
                        .foregroundStyle(ThemeColors.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .pulseCard(padding: 15, cornerRadius: 16)
        }
    }

    @ViewBuilder
    private func trendBadge(for delta: BPTrendDelta?) -> some View {
        if let delta {
            let label: String
            let color: Color
            let symbol: String
            if delta.isImproving {
                label = L10n.tr("Improving", locale: locale)
                color = ThemeColors.bpNormal
                symbol = "arrow.down.right"
            } else if delta.isRising {
                label = L10n.tr("Rising", locale: locale)
                color = ThemeColors.bpStage1
                symbol = "arrow.up.right"
            } else {
                label = L10n.tr("Steady", locale: locale)
                color = ThemeColors.brandPrimary
                symbol = "arrow.right"
            }

            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.caption2.weight(.bold))
                Text("\(label) \(BPFormatting.formatDelta(delta.systolicDelta, locale: locale))")
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(color)
        } else {
            Text(L10n.tr("%lld readings logged", locale: locale, arguments: [Int64(sevenDaySummary.readingsCount)]))
                .font(.caption2.weight(.medium))
                .foregroundStyle(ThemeColors.textTertiary)
                .lineLimit(1)
        }
    }

    // MARK: - Morning vs Evening Split Card

    private var morningEveningCard: some View {
        let split = sevenDaySummary.morningEvening
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.tr("Morning vs. Evening", locale: locale))
                    .font(PulseTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Text(L10n.tr("7D", locale: locale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textTertiary)
            }

            HStack(spacing: 12) {
                timeOfDayColumn(
                    symbol: "sunrise.fill",
                    symbolColor: ThemeColors.bpElevated,
                    title: L10n.tr("Morning", locale: locale),
                    metrics: split.morning,
                    emptyText: L10n.tr("No morning readings", locale: locale)
                )

                Divider()
                    .frame(height: 52)
                    .overlay(ThemeColors.hairlineBorder)

                timeOfDayColumn(
                    symbol: "moon.stars.fill",
                    symbolColor: ThemeColors.brandPrimary,
                    title: L10n.tr("Evening", locale: locale),
                    metrics: split.evening,
                    emptyText: L10n.tr("No evening readings", locale: locale)
                )
            }
        }
        .pulseCard(padding: 16, cornerRadius: 18)
    }

    private func timeOfDayColumn(
        symbol: String,
        symbolColor: Color,
        title: String,
        metrics: BPAverageMetrics?,
        emptyText: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(symbolColor)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)
            }

            if let metrics {
                Text(metrics.formattedAverage)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(ThemeColors.textPrimary)
                BPCategoryBadge(category: metrics.category, compact: true)
            } else {
                Text("—")
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(ThemeColors.textTertiary)
                Text(emptyText)
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Recent Readings Preview

    private var recentReadingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.tr("Recent Readings", locale: locale))
                    .font(PulseTypography.sectionTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Button(L10n.tr("History", locale: locale)) {
                    HapticEngine.selection()
                    router.selectedTab = .history
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ThemeColors.brandPrimary)
            }

            VStack(spacing: 0) {
                let recent = Array(profileReadings.prefix(5))
                ForEach(Array(recent.enumerated()), id: \.element.id) { index, reading in
                    Button {
                        HapticEngine.selection()
                        router.presentReadingDetail(reading.id)
                    } label: {
                        BPReadingCompactRow(reading: reading)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button {
                            router.presentEditReading(reading.id)
                        } label: {
                            Label(L10n.tr("Edit", locale: locale), systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            readingPendingDelete = reading
                        } label: {
                            Label(L10n.tr("Delete", locale: locale), systemImage: "trash")
                        }
                    }

                    if index < recent.count - 1 {
                        Divider()
                            .padding(.leading, 22)
                            .overlay(ThemeColors.hairlineBorder)
                    }
                }
            }
            .pulseCard(padding: 0, cornerRadius: 18)
        }
    }

    private func deleteReading(_ reading: BPReading) {
        modelContext.delete(reading)
        try? modelContext.save()
        BPSyncService.syncAll(
            preferences: preferences,
            isPro: storeManager.isPro,
            modelContext: modelContext
        )
        HapticEngine.success()
    }

    // MARK: - In-App Non-Medical / Cuff-Only Notice

    private var medicalCompanionNoticeFooter: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "stethoscope")
                .font(.subheadline)
                .foregroundStyle(ThemeColors.brandPrimary)
                .padding(.top, 1)
                .accessibilityHidden(true)
            Text(L10n.tr("Informational cuff logbook only—PulseLog does not measure blood pressure with your phone or camera and does not provide medical diagnoses.", locale: locale))
                .font(.caption)
                .foregroundStyle(ThemeColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .pulseCard(padding: 14, cornerRadius: 16, showsShadow: false)
    }
}

/// Shared senior-legible compact reading row used on Dashboard and History.
struct BPReadingCompactRow: View {
    let reading: BPReading

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(ThemeColors.foreground(for: reading.category))
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(reading.formattedReading)
                        .pulseRowReadingStyle()
                        .foregroundStyle(ThemeColors.textPrimary)

                    if let pulse = reading.pulse {
                        HStack(spacing: 3) {
                            Image(systemName: "heart.fill")
                                .font(.caption2)
                                .foregroundStyle(ThemeColors.pulseRose)
                            Text("\(pulse)")
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                }

                HStack(spacing: 6) {
                    Text(BPFormatting.formatDateTime(reading.measuredAt, locale: locale))
                    if !reading.medicationNote.isEmpty {
                        Text("·")
                        Text(reading.medicationNote)
                            .lineLimit(1)
                    }
                }
                .font(.caption)
                .foregroundStyle(ThemeColors.textSecondary)
            }

            Spacer(minLength: 6)

            BPCategoryBadge(category: reading.category, compact: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}
