import Charts
import SwiftData
import SwiftUI

private struct DailySavingsPoint: Identifiable {
    let id: Date
    let date: Date
    let savedMB: Double
    let jobCount: Int
}

public struct CompressionHistoryView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(VCStoreManager.self) private var storeManager

    @Query(sort: [SortDescriptor(\CompressionJobRecord.createdAt, order: .reverse)])
    private var jobs: [CompressionJobRecord]

    @State private var showClearAllConfirm = false

    public init() {}

    private var totalSourceBytes: Int64 {
        jobs.reduce(Int64(0)) { $0 + $1.sourceBytes }
    }

    private var totalOutputBytes: Int64 {
        jobs.reduce(Int64(0)) { $0 + $1.outputBytes }
    }

    private var totalSavedBytes: Int64 {
        jobs.reduce(Int64(0)) { $0 + $1.savedBytes }
    }

    private var averageSavingsPercent: Double {
        ByteFormatting.savingsPercentage(
            sourceBytes: totalSourceBytes,
            outputBytes: totalOutputBytes
        )
    }

    private var dailyPoints: [DailySavingsPoint] {
        let calendar = Calendar.current
        var groupedBytes: [Date: Int64] = [:]
        var groupedCounts: [Date: Int] = [:]

        for job in jobs {
            let day = calendar.startOfDay(for: job.createdAt)
            groupedBytes[day, default: 0] += job.savedBytes
            groupedCounts[day, default: 0] += 1
        }

        return groupedBytes.keys
            .sorted()
            .suffix(14)
            .map { day in
                let saved = groupedBytes[day] ?? 0
                return DailySavingsPoint(
                    id: day,
                    date: day,
                    savedMB: Double(saved) / 1_000_000.0,
                    jobCount: groupedCounts[day] ?? 0
                )
            }
    }

    public var body: some View {
        let _ = preferences.selectedLanguageCode

        NavigationStack {
            Group {
                if jobs.isEmpty {
                    emptyStateView
                } else {
                    historyListView
                }
            }
            .background(ThemeColors.appBackground)
            .navigationTitle(L10n.tr("History"))
            .toolbar {
                if !jobs.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(L10n.tr("Clear All"), role: .destructive) {
                            showClearAllConfirm = true
                        }
                        .foregroundStyle(ThemeColors.statusError)
                    }
                }
            }
            .alert(L10n.tr("Clear Compression History?"), isPresented: $showClearAllConfirm) {
                Button(L10n.tr("Clear All"), role: .destructive) {
                    clearAllHistory()
                }
                Button(L10n.tr("Cancel"), role: .cancel) {}
            } message: {
                Text(L10n.tr("This removes all compression job history records and resets storage savings stats."))
            }
        }
    }

    private var emptyStateView: some View {
        ScrollView {
            VStack(spacing: 18) {
                Spacer(minLength: 40)

                ZStack {
                    Circle()
                        .fill(ThemeColors.brandPrimary.opacity(0.14))
                        .frame(width: 96, height: 96)
                    Image(systemName: "chart.bar.doc.horizontal.fill")
                        .font(.largeTitle)
                        .foregroundStyle(ThemeColors.brandPrimary)
                }

                VStack(spacing: 8) {
                    Text(L10n.tr("No Compression History Yet"))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("Compress a video or generate a Simulator sample clip to see your before/after savings and storage chart here."))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 24)

                VStack(spacing: 10) {
                    Button {
                        HapticEngine.impact(.light)
                        router.selectedTab = .compress
                    } label: {
                        Label(L10n.tr("Compress a Video"), systemImage: "film.stack.fill")
                            .font(AppTypography.sectionHeader)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    Button {
                        HapticEngine.impact(.light)
                        DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                        VCSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                    } label: {
                        Text(L10n.tr("Seed Demo History"))
                            .font(AppTypography.cardTitle)
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(ThemeColors.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(ThemeColors.subtleBorder, lineWidth: 1)
                            )
                    }
                }
                .padding(.horizontal, 24)
            }
            .padding(20)
        }
    }

    private var historyListView: some View {
        List {
            Section {
                kpiSummaryCard
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)

                if !dailyPoints.isEmpty {
                    storageSavedChartCard
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            }

            Section {
                ForEach(jobs) { job in
                    jobRow(job: job)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                deleteJob(job)
                            } label: {
                                Label(L10n.tr("Delete"), systemImage: "trash")
                            }
                        }
                }
                .onDelete(perform: deleteOffsets)
            } header: {
                Text(L10n.tr("Compressed Clips (%d)", jobs.count))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private var kpiSummaryCard: some View {
        CardSurface {
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    kpiMetric(
                        title: L10n.tr("Total MB Saved"),
                        value: ByteFormatting.formatBytes(totalSavedBytes, locale: preferences.effectiveLocale),
                        color: ThemeColors.savingsEmerald
                    )

                    Divider()
                        .frame(height: 40)

                    kpiMetric(
                        title: L10n.tr("Avg Reduction"),
                        value: ByteFormatting.formatSavingsPercent(averageSavingsPercent, locale: preferences.effectiveLocale),
                        color: ThemeColors.brandPrimary
                    )

                    Divider()
                        .frame(height: 40)

                    kpiMetric(
                        title: L10n.tr("Videos"),
                        value: "\(jobs.count)",
                        color: ThemeColors.brandAccent
                    )
                }

                Divider()

                HStack {
                    Text(L10n.tr("Total Original vs Output"))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                    Spacer()
                    Text(
                        "\(ByteFormatting.formatBytes(totalSourceBytes, locale: preferences.effectiveLocale)) → \(ByteFormatting.formatBytes(totalOutputBytes, locale: preferences.effectiveLocale))"
                    )
                    .font(AppTypography.monoMetric)
                    .foregroundStyle(ThemeColors.textPrimary)
                }
            }
        }
    }

    private var storageSavedChartCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.tr("Storage Saved by Day (MB)"))
                        .font(AppTypography.sectionHeader)
                    Spacer()
                    Text(L10n.tr("Last %d day(s)", dailyPoints.count))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }

                Chart(dailyPoints) { point in
                    BarMark(
                        x: .value(L10n.tr("Date"), point.date, unit: .day),
                        y: .value(L10n.tr("Saved MB"), point.savedMB)
                    )
                    .foregroundStyle(ThemeColors.savingsEmerald.gradient)
                    .cornerRadius(6)
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { value in
                        AxisGridLine()
                        if let date = value.as(Date.self) {
                            AxisValueLabel {
                                Text(date, format: .dateTime.month(.abbreviated).day())
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
                .frame(height: 170)
            }
        }
    }

    private func jobRow(job: CompressionJobRecord) -> some View {
        HStack(spacing: 12) {
            Image(systemName: job.preset.sfSymbol)
                .font(.headline)
                .foregroundStyle(ThemeColors.fromHex(job.preset.accentHex))
                .frame(width: 34, height: 34)
                .background(
                    ThemeColors.fromHex(job.preset.accentHex).opacity(0.14),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(job.fileName)
                        .font(AppTypography.cardTitle)
                        .lineLimit(1)
                    if job.isDemoSample {
                        StatusPillBadge(text: L10n.tr("SAMPLE"), color: ThemeColors.brandAccent)
                    }
                }

                Text(
                    L10n.tr(
                        "%@ · %@ · %@ · %@",
                        job.preset.localizedShortName(locale: preferences.effectiveLocale),
                        job.codec.shortName,
                        job.resolutionLabel,
                        ByteFormatting.formatDuration(job.durationSeconds)
                    )
                )
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
                .lineLimit(1)

                Text(
                    "\(ByteFormatting.formatBytes(job.sourceBytes, locale: preferences.effectiveLocale)) → \(ByteFormatting.formatBytes(job.outputBytes, locale: preferences.effectiveLocale))"
                )
                .font(AppTypography.monoMetric)
                .foregroundStyle(ThemeColors.textSecondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                StatusPillBadge(
                    text: "-\(ByteFormatting.formatSavingsPercent(job.savingsPercent, locale: preferences.effectiveLocale))",
                    color: ThemeColors.savingsEmerald
                )
                Text(ByteFormatting.formatBytes(job.savedBytes, locale: preferences.effectiveLocale))
                    .font(AppTypography.caption.weight(.semibold))
                    .foregroundStyle(ThemeColors.textPrimary)
                Text(job.createdAt, format: .dateTime.month(.abbreviated).day().year())
                    .font(.caption2)
                    .foregroundStyle(ThemeColors.textSecondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func kpiMetric(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
            Text(value)
                .font(AppTypography.sectionHeader)
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func deleteJob(_ job: CompressionJobRecord) {
        HapticEngine.impact(.light)
        modelContext.delete(job)
        try? modelContext.save()
        VCSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }

    private func deleteOffsets(at offsets: IndexSet) {
        HapticEngine.impact(.light)
        for index in offsets {
            guard jobs.indices.contains(index) else { continue }
            modelContext.delete(jobs[index])
        }
        try? modelContext.save()
        VCSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }

    private func clearAllHistory() {
        HapticEngine.warning()
        let fresh = (try? modelContext.fetch(FetchDescriptor<CompressionJobRecord>())) ?? []
        for record in fresh {
            modelContext.delete(record)
        }
        try? modelContext.save()
        VCSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }
}
