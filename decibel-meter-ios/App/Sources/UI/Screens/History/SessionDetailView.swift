import Charts
import SwiftData
import SwiftUI

public struct SessionDetailView: View {
    @Environment(\.locale) private var locale
    @Environment(AppRouter.self) private var router
    @Environment(DMStoreManager.self) private var storeManager

    public let session: NoiseSession

    @State private var selectedIndex: Int = 0
    @State private var isReplaying: Bool = false
    @State private var replayTask: Task<Void, Never>? = nil
    @State private var shareFileURL: URL? = nil
    @State private var statusAlertMessage: String? = nil

    public init(session: NoiseSession) {
        self.session = session
    }

    private var samples: [NoiseSamplePoint] {
        session.sortedSamplePoints
    }

    private var activeSample: NoiseSamplePoint? {
        guard !samples.isEmpty else { return nil }
        let clamped = min(samples.count - 1, max(0, selectedIndex))
        return samples[clamped]
    }

    public var body: some View {
        ZStack {
            ThemeColors.appBackground
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    headerCard
                    kpiGridCard
                    timelineReplayCard
                    doseBreakdownCard
                    if !session.notes.isEmpty {
                        notesCard
                    }
                    exportActionsCard
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(L10n.tr("Session Detail", locale: locale))
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            stopReplay()
        }
        .sheet(isPresented: Binding(
            get: { shareFileURL != nil },
            set: { isPresented in
                if !isPresented {
                    cleanupTempShareFile()
                }
            }
        )) {
            if let url = shareFileURL {
                ShareSheet(items: [url])
            }
        }
        .alert(L10n.tr("DecibelLab", locale: locale), isPresented: Binding(
            get: { statusAlertMessage != nil },
            set: { if !$0 { statusAlertMessage = nil } }
        )) {
            Button(L10n.tr("OK", locale: locale), role: .cancel) {}
        } message: {
            Text(statusAlertMessage ?? "")
        }
    }

    // MARK: - Header Card

    private var headerCard: some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.title)
                            .font(AppTypography.screenTitle)
                            .foregroundStyle(ThemeColors.textPrimary)

                        let loc = session.locationLabel.isEmpty
                            ? session.preset.localizedTitle(locale: locale)
                            : session.locationLabel
                        Label(loc, systemImage: session.preset.sfSymbol)
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.textSecondary)
                    }
                    Spacer()
                    NoiseZoneBadge(zone: session.exposureZone)
                }

                Divider()

                HStack(spacing: 10) {
                    Label {
                        Text(session.startedAt, format: .dateTime.year().month(.abbreviated).day().hour().minute())
                    } icon: {
                        Image(systemName: "calendar")
                    }
                    Spacer()
                    Text("\(session.weighting.shortUnit) · \(session.responseSpeed.shortTitle(locale: locale))")
                        .font(AppTypography.badge)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ThemeColors.elevatedSurface, in: Capsule())
                }
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
            }
        }
    }

    // MARK: - KPI Summary Grid

    private var kpiGridCard: some View {
        let columns = [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]

        return LazyVGrid(columns: columns, spacing: 10) {
            detailMetricTile(
                title: "LAeq",
                value: String(format: "%.1f %@", session.laeqDB, session.weighting.shortUnit),
                color: ThemeColors.color(for: session.exposureZone)
            )
            detailMetricTile(
                title: L10n.tr("Peak Max", locale: locale),
                value: String(format: "%.1f %@", session.maxDB, session.weighting.shortUnit),
                color: ThemeColors.zoneHazardous
            )
            detailMetricTile(
                title: L10n.tr("Average", locale: locale),
                value: String(format: "%.1f", session.avgDB),
                color: ThemeColors.brandPrimary
            )
            detailMetricTile(
                title: L10n.tr("Min", locale: locale),
                value: String(format: "%.1f", session.minDB),
                color: ThemeColors.zoneQuiet
            )
            detailMetricTile(
                title: L10n.tr("Duration", locale: locale),
                value: session.formattedDuration,
                color: ThemeColors.textPrimary
            )
            detailMetricTile(
                title: L10n.tr("Exceedances", locale: locale),
                value: "\(session.exceedanceCount)",
                color: session.exceedanceCount > 0 ? ThemeColors.zoneExtreme : ThemeColors.textPrimary
            )
        }
    }

    private func detailMetricTile(title: String, value: String, color: Color) -> some View {
        CardSurface(padding: 12, cornerRadius: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(ThemeColors.textSecondary)
                Text(value)
                    .font(AppTypography.cardTitle.monospacedDigit())
                    .foregroundStyle(color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Swift Charts Timeline Replay

    private var timelineReplayCard: some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.tr("Timeline Replay", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    if samples.count > 1 {
                        Button {
                            HapticEngine.impact(.light)
                            toggleReplay()
                        } label: {
                            Label(
                                isReplaying ? L10n.tr("Pause", locale: locale) : L10n.tr("Replay", locale: locale),
                                systemImage: isReplaying ? "pause.fill" : "play.fill"
                            )
                            .font(AppTypography.captionBold)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(ThemeColors.brandPrimary, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                if samples.isEmpty {
                    Text(L10n.tr("Summary session stored without per-second sample points.", locale: locale))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 110, alignment: .center)
                } else {
                    if let activeSample {
                        HStack {
                            Text(String(format: "%.0fs", activeSample.elapsedSeconds))
                                .font(AppTypography.monoDigit)
                                .foregroundStyle(ThemeColors.textSecondary)
                            Text("·")
                                .foregroundStyle(ThemeColors.textSecondary)
                            Text(String(format: "%.1f %@", activeSample.decibelValue, activeSample.weighting.shortUnit))
                                .font(AppTypography.cardTitle.monospacedDigit())
                                .foregroundStyle(ThemeColors.color(for: activeSample.exposureZone))
                            Spacer()
                            Text(L10n.tr("Peak %.1f", locale: locale, arguments: [activeSample.peakDecibelValue]))
                                .font(AppTypography.caption)
                                .foregroundStyle(ThemeColors.textSecondary)
                            NoiseZoneBadge(zone: activeSample.exposureZone, compact: true)
                        }
                        .padding(10)
                        .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    Chart {
                        ForEach(samples) { point in
                            AreaMark(
                                x: .value("Elapsed", point.elapsedSeconds),
                                yStart: .value("Floor", AppConstants.minDisplayDB),
                                yEnd: .value("dB", point.decibelValue)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        ThemeColors.brandPrimary.opacity(0.28),
                                        ThemeColors.brandPrimary.opacity(0.02)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .interpolationMethod(.catmullRom)

                            LineMark(
                                x: .value("Elapsed", point.elapsedSeconds),
                                y: .value("dB", point.decibelValue)
                            )
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .lineStyle(StrokeStyle(lineWidth: 2.0, lineCap: .round))
                            .interpolationMethod(.catmullRom)

                            if point.isExceedance {
                                PointMark(
                                    x: .value("Elapsed", point.elapsedSeconds),
                                    y: .value("dB", point.decibelValue)
                                )
                                .foregroundStyle(ThemeColors.zoneExtreme)
                                .symbolSize(26)
                            }
                        }

                        RuleMark(y: .value("Threshold", session.thresholdDB))
                            .foregroundStyle(ThemeColors.zoneLoud.opacity(0.85))
                            .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [5, 4]))

                        if let activeSample {
                            RuleMark(x: .value("Cursor", activeSample.elapsedSeconds))
                                .foregroundStyle(ThemeColors.textPrimary.opacity(0.45))
                                .lineStyle(StrokeStyle(lineWidth: 1.2))

                            PointMark(
                                x: .value("Cursor", activeSample.elapsedSeconds),
                                y: .value("dB", activeSample.decibelValue)
                            )
                            .foregroundStyle(ThemeColors.color(for: activeSample.exposureZone))
                            .symbolSize(64)
                        }
                    }
                    .chartYScale(domain: AppConstants.minDisplayDB...AppConstants.maxDisplayDB)
                    .chartYAxis {
                        AxisMarks(position: .leading, values: [30, 50, 70, 90, 110])
                    }
                    .frame(height: 190)

                    if samples.count > 1 {
                        Slider(
                            value: Binding(
                                get: { Double(min(samples.count - 1, max(0, selectedIndex))) },
                                set: { newVal in
                                    stopReplay()
                                    selectedIndex = Int(newVal.rounded())
                                }
                            ),
                            in: 0...Double(samples.count - 1),
                            step: 1
                        )
                        .tint(ThemeColors.brandPrimary)
                    }
                }
            }
        }
    }

    // MARK: - OSHA / NIOSH Dose Breakdown

    private var doseBreakdownCard: some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L10n.tr("Exposure Dose & Calibration", locale: locale))
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(ThemeColors.textPrimary)

                doseBarRow(
                    title: DosimeterStandard.niosh.localizedTitle(locale: locale),
                    percent: session.nioshDosePercent
                )

                doseBarRow(
                    title: DosimeterStandard.osha.localizedTitle(locale: locale),
                    percent: session.oshaDosePercent
                )

                Divider()

                HStack {
                    Text(L10n.tr("Threshold %.0f dB", locale: locale, arguments: [session.thresholdDB]))
                    Spacer()
                    Text(L10n.tr("Mic Calibration: %@", locale: locale, arguments: [String(format: "%+.1f dB", session.calibrationOffsetDB)]))
                }
                .font(AppTypography.caption)
                .foregroundStyle(ThemeColors.textSecondary)
            }
        }
    }

    private func doseBarRow(title: String, percent: Double) -> some View {
        let clamped = min(1.0, max(0.0, percent / 100.0))
        let color: Color = percent >= 100.0 ? ThemeColors.zoneExtreme : (percent >= 50.0 ? ThemeColors.zoneLoud : ThemeColors.zoneQuiet)

        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(AppTypography.captionBold)
                    .foregroundStyle(ThemeColors.textPrimary)
                Spacer()
                Text(String(format: "%.2f%%", percent))
                    .font(AppTypography.monoDigit)
                    .foregroundStyle(color)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(ThemeColors.elevatedSurface)
                    Capsule()
                        .fill(color)
                        .frame(width: max(4, geo.size.width * CGFloat(clamped)))
                }
            }
            .frame(height: 8)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Notes Card

    private var notesCard: some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.tr("Notes", locale: locale))
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(ThemeColors.textPrimary)
                Text(session.notes)
                    .font(AppTypography.body)
                    .foregroundStyle(ThemeColors.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - PDF Evidence Report & CSV Export

    private var exportActionsCard: some View {
        CardSurface(padding: 16, cornerRadius: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(L10n.tr("Noise Evidence Export", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    if !storeManager.canExportReports() {
                        Text(L10n.tr("Pro", locale: locale))
                            .font(AppTypography.badge)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(ThemeColors.brandPrimary, in: Capsule())
                    }
                }

                Text(L10n.tr("Generate a timestamped PDF Noise Evidence Report with LAeq, peak spikes, SPL timeline chart, and calibration metadata.", locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)

                Button {
                    exportEvidencePDF()
                } label: {
                    Label(L10n.tr("Export PDF Evidence Report", locale: locale), systemImage: "doc.richtext.fill")
                        .font(AppTypography.sectionHeader)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(ThemeColors.brandPrimary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    exportSessionCSV()
                } label: {
                    Label(L10n.tr("Export Session CSV", locale: locale), systemImage: "tablecells")
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.brandPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(ThemeColors.elevatedSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Helpers

    @MainActor
    private func toggleReplay() {
        if isReplaying {
            stopReplay()
            return
        }
        guard samples.count > 1 else { return }
        if selectedIndex >= samples.count - 1 {
            selectedIndex = 0
        }
        isReplaying = true
        replayTask = Task { @MainActor in
            while !Task.isCancelled && isReplaying {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { break }
                if selectedIndex + 1 < samples.count {
                    selectedIndex += 1
                } else {
                    isReplaying = false
                    break
                }
            }
        }
    }

    @MainActor
    private func stopReplay() {
        isReplaying = false
        replayTask?.cancel()
        replayTask = nil
    }

    @MainActor
    private func exportEvidencePDF() {
        HapticEngine.impact(.medium)
        guard storeManager.canExportReports() else {
            router.showPaywall = true
            return
        }
        cleanupTempShareFile()
        do {
            shareFileURL = try NoiseReportPDFService.writeEvidencePDFFile(session: session, locale: locale)
        } catch {
            statusAlertMessage = error.localizedDescription
        }
    }

    @MainActor
    private func exportSessionCSV() {
        HapticEngine.impact(.light)
        guard storeManager.canExportReports() else {
            router.showPaywall = true
            return
        }
        cleanupTempShareFile()
        do {
            shareFileURL = try NoiseReportPDFService.writeCSVFile(sessions: [session], locale: locale)
        } catch {
            statusAlertMessage = error.localizedDescription
        }
    }

    @MainActor
    private func cleanupTempShareFile() {
        if let staleURL = shareFileURL {
            try? FileManager.default.removeItem(at: staleURL)
        }
        shareFileURL = nil
    }
}
