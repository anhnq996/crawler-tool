import Charts
import SwiftData
import SwiftUI

/// Tab 4: Wardrobe Insights — Total Closet Value, Best Cost-Per-Wear leaderboard,
/// Unworn/Neglected pieces alert (with 1-tap Pin to Suggester), Swift Charts Category & Color
/// breakdowns, plus top-right Settings access.
struct WardrobeInsightsView: View {
    @Environment(\.locale) private var locale
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(ClosetStoreManager.self) private var storeManager

    @Query(sort: \ClothingItem.createdAt, order: .reverse) private var allItems: [ClothingItem]
    @Query(sort: \OutfitCombination.updatedAt, order: .reverse) private var allOutfits: [OutfitCombination]
    @Query(sort: \OutfitLogEntry.date, order: .reverse) private var allLogs: [OutfitLogEntry]

    private var summary: WardrobeSummary {
        WardrobeAnalyticsService.summary(
            items: allItems,
            outfits: allOutfits,
            logs: allLogs
        )
    }

    private var bestValue: [CostPerWearEntry] {
        WardrobeAnalyticsService.bestValueItems(from: allItems, limit: 8)
    }

    private var neglected: [CostPerWearEntry] {
        WardrobeAnalyticsService.neglectedItems(from: allItems, limit: 8)
    }

    private var categoryData: [CategoryBreakdown] {
        WardrobeAnalyticsService.categoryBreakdown(from: allItems)
    }

    private var colorData: [ColorBreakdown] {
        WardrobeAnalyticsService.colorBreakdown(from: allItems)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    heroValuationCard
                    kpiGrid

                    if allItems.isEmpty {
                        emptyInsightsCard
                    } else if storeManager.isPro {
                        bestCostPerWearCard
                        neglectedGarmentsCard
                        categoryBreakdownCard
                        colorPaletteCard
                    } else {
                        proLockedInsightsPreview
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .background(ThemeColors.bgPrimary.ignoresSafeArea())
            .navigationTitle(L10n.tr("Wardrobe Insights", locale: locale))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView(showsDismissButton: false)
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(ThemeColors.textPrimary)
                    }
                    .accessibilityLabel(L10n.tr("Settings", locale: locale))
                }
            }
        }
    }

    // MARK: - Hero Total Closet Value Card

    private var heroValuationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(ThemeColors.accentTint)
                        .frame(width: 48, height: 48)
                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(ThemeColors.accentPrimary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Total Closet Value", locale: locale))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(CurrencyFormatting.format(summary.totalClosetValue, currencyCode: preferences.currencyCode, locale: locale))
                        .closetHeroMetricStyle()
                        .foregroundStyle(ThemeColors.textPrimary)
                }

                Spacer(minLength: 4)
            }

            Divider().overlay(ThemeColors.hairlineBorder)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("Average Cost / Wear", locale: locale))
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    if let avg = summary.averageCostPerWear {
                        Text(CurrencyFormatting.format(avg, currencyCode: preferences.currencyCode, locale: locale))
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.statusClean)
                    } else {
                        Text("—")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(ThemeColors.textTertiary)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(L10n.tr("Wear Count", locale: locale))
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    Text(L10n.tr("%lld wears", locale: locale, arguments: [Int64(summary.totalWearsLogged)]))
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                }
            }
        }
        .closetCard(padding: 18, cornerRadius: 20)
    }

    // MARK: - 2x2 Summary KPI Grid

    private var kpiGrid: some View {
        let columns = [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]

        return LazyVGrid(columns: columns, spacing: 10) {
            kpiTile(
                title: L10n.tr("Garments in Closet", locale: locale),
                value: "\(summary.totalItems)",
                icon: "tshirt.fill",
                tint: ThemeColors.accentPrimary
            )
            kpiTile(
                title: L10n.tr("Saved Outfits", locale: locale),
                value: "\(summary.totalOutfits)",
                icon: "square.stack.3d.up.fill",
                tint: ThemeColors.accentPrimary
            )
            kpiTile(
                title: L10n.tr("Unworn Pieces", locale: locale),
                value: "\(summary.unwornItemCount)",
                icon: "tag.fill",
                tint: summary.unwornItemCount > 0 ? ThemeColors.statusUnworn : ThemeColors.statusClean
            )
            kpiTile(
                title: L10n.tr("In Laundry", locale: locale),
                value: "\(summary.inLaundryCount)",
                icon: "washer.fill",
                tint: summary.inLaundryCount > 0 ? ThemeColors.statusLaundry : ThemeColors.statusClean
            )
        }
    }

    private func kpiTile(title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                Spacer()
            }

            Text(value)
                .font(ClosetTypography.compactMetric)
                .monospacedDigit()
                .foregroundStyle(ThemeColors.textPrimary)

            Text(title)
                .font(.caption)
                .foregroundStyle(ThemeColors.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .closetCard(padding: 14, cornerRadius: 16, showsShadow: false)
    }

    // MARK: - Best Cost-Per-Wear Leaderboard

    private var bestCostPerWearCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(L10n.tr("Best Cost-Per-Wear", locale: locale), systemImage: "rosette")
                    .font(ClosetTypography.sectionTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
            }

            if bestValue.isEmpty {
                Text(L10n.tr("Tap Log Outfit to record one or multiple looks for this day.", locale: locale))
                    .font(.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
            } else {
                VStack(spacing: 10) {
                    ForEach(Array(bestValue.enumerated()), id: \.element.id) { index, entry in
                        HStack(spacing: 12) {
                            Text("#\(index + 1)")
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(index == 0 ? ThemeColors.statusClean : ThemeColors.textTertiary)
                                .frame(width: 24)

                            GarmentImageView(
                                filename: entry.thumbnailFilename,
                                colorHex: entry.colorHex,
                                symbolName: entry.symbolName,
                                contentMode: .fit,
                                cornerRadius: 10,
                                showsStageBackground: true
                            )
                            .frame(width: 44, height: 44)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(ThemeColors.textPrimary)
                                    .lineLimit(1)
                                Text(L10n.tr("%lld wears", locale: locale, arguments: [Int64(entry.wearCount)]))
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }

                            Spacer(minLength: 4)

                            Text(CurrencyFormatting.format(entry.costPerWear, currencyCode: preferences.currencyCode, locale: locale))
                                .closetPriceStyle()
                                .foregroundStyle(ThemeColors.statusClean)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(ThemeColors.statusCleanBg))
                        }
                    }
                }
            }
        }
        .closetCard(padding: 16, cornerRadius: 20)
    }

    // MARK: - Neglected / Unworn Pieces Alert

    private var neglectedGarmentsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(L10n.tr("Needs Styling (Unworn & Neglected)", locale: locale), systemImage: "exclamationmark.circle.fill")
                    .font(ClosetTypography.sectionTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
            }

            if neglected.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(ThemeColors.statusClean)
                    Text(L10n.tr("Clean", locale: locale))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ThemeColors.statusClean)
                }
            } else {
                VStack(spacing: 10) {
                    ForEach(neglected) { entry in
                        HStack(spacing: 12) {
                            GarmentImageView(
                                filename: entry.thumbnailFilename,
                                colorHex: entry.colorHex,
                                symbolName: entry.symbolName,
                                contentMode: .fit,
                                cornerRadius: 10,
                                showsStageBackground: true
                            )
                            .frame(width: 44, height: 44)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(ThemeColors.textPrimary)
                                    .lineLimit(1)

                                if entry.wearCount == 0 {
                                    Text(L10n.tr("Never worn", locale: locale))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(ThemeColors.statusUnworn)
                                } else if let last = entry.lastWornDate {
                                    Text(last.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale)))
                                        .font(.caption)
                                        .foregroundStyle(ThemeColors.textSecondary)
                                }
                            }

                            Spacer(minLength: 4)

                            Button {
                                HapticEngine.selection()
                                router.openSuggester(pinning: entry.itemID)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "pin.fill")
                                        .font(.caption2)
                                    Text(L10n.tr("Studio", locale: locale))
                                        .font(.caption.weight(.semibold))
                                }
                                .foregroundStyle(ThemeColors.accentPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(ThemeColors.accentTint))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .closetCard(padding: 16, cornerRadius: 20)
    }

    // MARK: - Swift Charts Category Breakdown

    private var categoryBreakdownCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.tr("Category Breakdown", locale: locale))
                .font(ClosetTypography.sectionTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            ZStack {
                Chart(categoryData) { slice in
                    SectorMark(
                        angle: .value("Items", slice.itemCount),
                        innerRadius: .ratio(0.60),
                        angularInset: 2
                    )
                    .cornerRadius(6)
                    .foregroundStyle(ThemeColors.color(for: slice.category))
                }
                .frame(height: 200)

                VStack(spacing: 2) {
                    Text("\(summary.totalItems)")
                        .font(ClosetTypography.compactMetric)
                        .monospacedDigit()
                        .foregroundStyle(ThemeColors.textPrimary)
                    Text(L10n.tr("Closet", locale: locale))
                        .font(.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
            }

            VStack(spacing: 8) {
                ForEach(categoryData) { slice in
                    HStack(spacing: 10) {
                        Circle()
                            .fill(ThemeColors.color(for: slice.category))
                            .frame(width: 10, height: 10)

                        Text(slice.category.localizedTitle(locale: locale))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(ThemeColors.textPrimary)

                        Spacer()

                        Text("\(Int((slice.share * 100).rounded()))%")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(ThemeColors.textTertiary)

                        Text(L10n.tr("%lld items", locale: locale, arguments: [Int64(slice.itemCount)]))
                            .closetPriceStyle()
                            .foregroundStyle(ThemeColors.textPrimary)
                    }
                }
            }
        }
        .closetCard(padding: 16, cornerRadius: 20)
    }

    // MARK: - Swift Charts Color Palette Distribution

    private var colorPaletteCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.tr("Color Palette", locale: locale))
                .font(ClosetTypography.sectionTitle)
                .foregroundStyle(ThemeColors.textPrimary)

            Chart(colorData.prefix(8)) { slice in
                BarMark(
                    x: .value("Count", slice.itemCount),
                    y: .value("Color", slice.color.localizedTitle(locale: locale))
                )
                .foregroundStyle(Color(hex: slice.color.hex))
                .cornerRadius(6)
            }
            .chartXAxis {
                AxisMarks(position: .bottom)
            }
            .frame(height: max(150, CGFloat(min(8, colorData.count)) * 32))
        }
        .closetCard(padding: 16, cornerRadius: 20)
    }

    // MARK: - Free User Tasteful Blurred Preview

    private var proLockedInsightsPreview: some View {
        ZStack {
            VStack(spacing: 16) {
                bestCostPerWearCard
                categoryBreakdownCard
            }
            .blur(radius: 8)
            .allowsHitTesting(false)

            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(ThemeColors.proGoldBg)
                        .frame(width: 58, height: 58)
                    Image(systemName: "chart.pie.fill")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(ThemeColors.proGold)
                }

                Text(L10n.tr("Unlock Full Insights", locale: locale))
                    .font(ClosetTypography.editorialTitle)
                    .foregroundStyle(ThemeColors.textPrimary)
                    .multilineTextAlignment(.center)

                Text(L10n.tr("See Cost-Per-Wear rankings, neglected garments, and color analytics with ClosetCraft Pro.", locale: locale))
                    .font(.subheadline)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    HapticEngine.impact(.light)
                    router.showPaywall = true
                } label: {
                    Label(L10n.tr("Upgrade to Pro", locale: locale), systemImage: "crown.fill")
                }
                .buttonStyle(ClosetPrimaryButtonStyle())
            }
            .padding(22)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(ThemeColors.bgElevated.opacity(0.96))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(ThemeColors.hairlineBorder, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.12), radius: 18, y: 8)
            )
            .padding(.horizontal, 12)
        }
    }

    private var emptyInsightsCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.bar.xaxis")
                .font(.largeTitle)
                .foregroundStyle(ThemeColors.textTertiary)
            Text(L10n.tr("No Garments Yet", locale: locale))
                .font(.headline)
                .foregroundStyle(ThemeColors.textPrimary)
            Text(L10n.tr("Add your first piece with on-device background removal or load our sample capsule wardrobe.", locale: locale))
                .font(.caption)
                .foregroundStyle(ThemeColors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .closetCard(padding: 26, cornerRadius: 20, showsShadow: false)
    }
}
