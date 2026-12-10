import SwiftData
import SwiftUI

public struct SessionHistoryView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(AppRouter.self) private var router
    @Environment(DMStoreManager.self) private var storeManager

    @Query(sort: \NoiseSession.startedAt, order: .reverse)
    private var sessions: [NoiseSession]

    @State private var navigationPath: [UUID] = []
    @State private var searchText: String = ""
    @State private var selectedPreset: AcousticEnvironmentPreset? = nil
    @State private var shareFileURL: URL? = nil
    @State private var statusAlertMessage: String? = nil

    public init() {}

    private var nonDemoCount: Int {
        sessions.filter { !$0.isDemo }.count
    }

    private var filteredSessions: [NoiseSession] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return sessions.filter { session in
            if let selectedPreset, session.preset != selectedPreset {
                return false
            }
            guard !query.isEmpty else { return true }
            return session.title.lowercased().contains(query)
                || session.locationLabel.lowercased().contains(query)
                || session.notes.lowercased().contains(query)
                || session.preset.localizedTitle(locale: locale).lowercased().contains(query)
        }
    }

    public var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                List {
                    if !storeManager.isPro {
                        Section {
                            freeTierBanner
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                        }
                    }

                    Section {
                        presetFilterBar
                            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }

                    if filteredSessions.isEmpty {
                        Section {
                            emptyStateCard
                                .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                        }
                    } else {
                        Section {
                            ForEach(filteredSessions) { session in
                                NavigationLink(value: session.id) {
                                    SessionRowView(session: session)
                                }
                                .listRowBackground(ThemeColors.cardBackground)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        deleteSession(session)
                                    } label: {
                                        Label(L10n.tr("Delete", locale: locale), systemImage: "trash")
                                    }
                                }
                            }
                        } header: {
                            Text(L10n.tr("%lld sessions", locale: locale, arguments: [filteredSessions.count]))
                                .font(AppTypography.captionBold)
                                .foregroundStyle(ThemeColors.textSecondary)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .searchable(text: $searchText, prompt: L10n.tr("Search sessions, rooms, or notes", locale: locale))
            }
            .navigationTitle(L10n.tr("Session History", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: UUID.self) { sessionID in
                if let matched = sessions.first(where: { $0.id == sessionID }) {
                    SessionDetailView(session: matched)
                } else {
                    ContentUnavailableView(
                        L10n.tr("Session Not Found", locale: locale),
                        systemImage: "waveform.slash",
                        description: Text(L10n.tr("This measurement session may have been deleted.", locale: locale))
                    )
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        exportSummaryPDF()
                    } label: {
                        Label(L10n.tr("Summary PDF", locale: locale), systemImage: "doc.richtext")
                    }
                    .disabled(filteredSessions.isEmpty)
                }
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
            .onAppear {
                consumePendingSessionDeepLink()
            }
            .onChange(of: router.pendingSessionID) { _, _ in
                consumePendingSessionDeepLink()
            }
        }
    }

    private var freeTierBanner: some View {
        CardSurface(padding: 14, cornerRadius: 16) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(
                        L10n.tr(
                            "Saved Sessions: %lld/%lld Free",
                            locale: locale,
                            arguments: [nonDemoCount, AppConstants.freeSessionLimit]
                        )
                    )
                    .font(AppTypography.cardTitle)
                    .foregroundStyle(ThemeColors.textPrimary)

                    Text(L10n.tr("Demo samples do not count against your 5 free saved sessions.", locale: locale))
                        .font(.caption2)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                Spacer()
                Button(L10n.tr("Upgrade", locale: locale)) {
                    HapticEngine.impact(.light)
                    router.showPaywall = true
                }
                .font(AppTypography.captionBold)
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private var presetFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(
                    title: L10n.tr("All", locale: locale),
                    isSelected: selectedPreset == nil
                ) {
                    selectedPreset = nil
                }

                ForEach(AcousticEnvironmentPreset.allCases) { preset in
                    filterChip(
                        title: preset.localizedTitle(locale: locale),
                        isSelected: selectedPreset == preset
                    ) {
                        selectedPreset = (selectedPreset == preset) ? nil : preset
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            HapticEngine.selection()
            action()
        } label: {
            Text(title)
                .font(AppTypography.captionBold)
                .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(isSelected ? ThemeColors.brandPrimary : ThemeColors.cardBackground)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(isSelected ? Color.clear : ThemeColors.subtleBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private var emptyStateCard: some View {
        CardSurface(padding: 20, cornerRadius: 18) {
            VStack(spacing: 12) {
                Image(systemName: "waveform.and.magnifyingglass")
                    .font(.largeTitle)
                    .foregroundStyle(ThemeColors.brandPrimary)
                Text(L10n.tr("No Saved Sessions Yet", locale: locale))
                    .font(AppTypography.sectionHeader)
                    .foregroundStyle(ThemeColors.textPrimary)
                Text(L10n.tr("Record a session in Live Meter or load sample acoustic sessions to inspect charts and PDF Evidence Reports.", locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                    .multilineTextAlignment(.center)

                HStack(spacing: 10) {
                    Button {
                        HapticEngine.impact(.light)
                        router.selectedTab = .meter
                    } label: {
                        Text(L10n.tr("Open Live Meter", locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(ThemeColors.brandPrimary, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        HapticEngine.impact(.light)
                        _ = DemoDataSeeder.seedIfNeeded(into: modelContext, locale: preferences.effectiveLocale)
                        DMSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
                    } label: {
                        Text(L10n.tr("Load Sample Sessions", locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(ThemeColors.elevatedSurface, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    @MainActor
    private func deleteSession(_ session: NoiseSession) {
        HapticEngine.impact(.light)
        modelContext.delete(session)
        try? modelContext.save()
        DMSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext)
    }

    @MainActor
    private func exportSummaryPDF() {
        HapticEngine.impact(.light)
        guard storeManager.canExportReports() else {
            router.showPaywall = true
            return
        }
        cleanupTempShareFile()
        let rangeTitle = selectedPreset?.localizedTitle(locale: locale) ?? L10n.tr("All Recorded Sessions", locale: locale)
        do {
            shareFileURL = try NoiseReportPDFService.writeSummaryPDFFile(
                sessions: filteredSessions,
                rangeTitle: rangeTitle,
                locale: locale
            )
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

    @MainActor
    private func consumePendingSessionDeepLink() {
        guard let pendingID = router.pendingSessionID else { return }
        router.pendingSessionID = nil
        if sessions.contains(where: { $0.id == pendingID }) {
            navigationPath = [pendingID]
        }
    }
}

private struct SessionRowView: View {
    @Environment(\.locale) private var locale
    let session: NoiseSession

    var body: some View {
        let zone = session.exposureZone
        let zoneColor = ThemeColors.color(for: zone)

        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(zoneColor.opacity(0.15))
                    .frame(width: 48, height: 48)
                VStack(spacing: 1) {
                    Text(String(format: "%.0f", session.laeqDB))
                        .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
                        .foregroundStyle(zoneColor)
                        .minimumScaleFactor(0.75)
                    Text(session.weighting.shortUnit)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(zoneColor)
                        .minimumScaleFactor(0.75)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(session.title)
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                        .lineLimit(1)
                    if session.isDemo {
                        Text(L10n.tr("Demo", locale: locale))
                            .font(AppTypography.badge)
                            .foregroundStyle(ThemeColors.brandPrimary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(ThemeColors.brandPrimary.opacity(0.14), in: Capsule())
                    }
                }

                HStack(spacing: 6) {
                    Text(session.startedAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                    Text("·")
                    Text(session.formattedDuration)
                    if session.exceedanceCount > 0 {
                        Text("·")
                        Text(L10n.tr("%lld exceedances", locale: locale, arguments: [session.exceedanceCount]))
                            .foregroundStyle(ThemeColors.zoneExtreme)
                    }
                }
                .font(.caption2)
                .foregroundStyle(ThemeColors.textSecondary)
                .lineLimit(1)
            }

            Spacer(minLength: 4)
        }
        .padding(.vertical, 4)
    }
}
