import SwiftData
import SwiftUI

private enum TimelineEntryPayload: Identifiable {
    case feeding(FeedingLog)
    case sleep(SleepSession)
    case diaper(DiaperLog)
    case pumping(PumpingLog)
    case growth(GrowthMeasurement)

    var id: String {
        switch self {
        case .feeding(let item): return "f-\(item.id.uuidString)"
        case .sleep(let item): return "s-\(item.id.uuidString)"
        case .diaper(let item): return "d-\(item.id.uuidString)"
        case .pumping(let item): return "p-\(item.id.uuidString)"
        case .growth(let item): return "g-\(item.id.uuidString)"
        }
    }

    var sortDate: Date {
        switch self {
        case .feeding(let item): return item.timestamp
        case .sleep(let item): return item.startedAt
        case .diaper(let item): return item.timestamp
        case .pumping(let item): return item.timestamp
        case .growth(let item): return item.measuredAt
        }
    }

    var filterKind: TimelineFilterKind {
        switch self {
        case .feeding: return .feeding
        case .sleep: return .sleep
        case .diaper: return .diaper
        case .pumping: return .pumping
        case .growth: return .growth
        }
    }
}

private struct TimelineDaySection: Identifiable {
    let id: Date
    let dayStart: Date
    let entries: [TimelineEntryPayload]
}

public struct TimelineLogView: View {
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(CNStoreManager.self) private var storeManager
    @Environment(BabyTimerEngine.self) private var timerEngine

    @Query(sort: \BabyProfile.createdAt, order: .forward) private var babies: [BabyProfile]

    private enum ActiveSheet: Identifiable {
        case bottle
        case solids
        case pumping
        case nursing
        case sleep
        case growth

        var id: Int {
            switch self {
            case .bottle: return 1
            case .solids: return 2
            case .pumping: return 3
            case .nursing: return 4
            case .sleep: return 5
            case .growth: return 6
            }
        }
    }

    @State private var selectedFilter: TimelineFilterKind = .all
    @State private var activeSheet: ActiveSheet? = nil

    public init() {}

    private var activeBaby: BabyProfile? {
        BabySelectorHelper.resolveActiveBaby(babies: babies, preferredID: preferences.activeBabyID)
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ThemeColors.appBackground
                    .ignoresSafeArea()

                if let baby = activeBaby {
                    let sections = buildSections(for: baby)
                    VStack(spacing: 0) {
                        filterBar
                            .padding(.vertical, 10)
                            .background(ThemeColors.appBackground)

                        if sections.isEmpty {
                            ContentUnavailableView(
                                L10n.tr("No Logs Matching Filter", locale: locale),
                                systemImage: "tray",
                                description: Text(L10n.tr("Log a feed, nap, diaper, pump, or growth measurement to see it here.", locale: locale))
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            List {
                                ForEach(sections) { section in
                                    Section(daySectionTitle(section.dayStart)) {
                                        ForEach(section.entries) { entry in
                                            timelineRow(entry, baby: baby)
                                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                                    Button(role: .destructive) {
                                                        deleteEntry(entry, from: baby)
                                                    } label: {
                                                        Label(L10n.tr("Delete", locale: locale), systemImage: "trash")
                                                    }
                                                }
                                        }
                                    }
                                }
                            }
                            .listStyle(.insetGrouped)
                            .scrollContentBackground(.hidden)
                        }
                    }
                } else {
                    ContentUnavailableView(
                        L10n.tr("No Baby Profile Yet", locale: locale),
                        systemImage: "list.bullet.rectangle.portrait",
                        description: Text(L10n.tr("Set up a baby profile first to record care logs.", locale: locale))
                    )
                }
            }
            .navigationTitle(L10n.tr("Timeline", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let baby = activeBaby {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button { activeSheet = .nursing } label: {
                                Label(L10n.tr("Log Nursing", locale: locale), systemImage: "heart.circle")
                            }
                            Button { activeSheet = .bottle } label: {
                                Label(L10n.tr("Log Bottle", locale: locale), systemImage: "drop.fill")
                            }
                            Button { activeSheet = .sleep } label: {
                                Label(L10n.tr("Log Sleep", locale: locale), systemImage: "moon.stars")
                            }
                            Button { activeSheet = .pumping } label: {
                                Label(L10n.tr("Log Pumping", locale: locale), systemImage: "waveform.path.ecg")
                            }
                            Button { activeSheet = .solids } label: {
                                Label(L10n.tr("Log Solids", locale: locale), systemImage: "fork.knife")
                            }
                            Button { activeSheet = .growth } label: {
                                Label(L10n.tr("Log Growth", locale: locale), systemImage: "ruler")
                            }
                            Divider()
                            Button { quickDiaper(.wet, baby: baby) } label: {
                                Label(L10n.tr("Wet Diaper", locale: locale), systemImage: "drop.circle")
                            }
                            Button { quickDiaper(.dirty, baby: baby) } label: {
                                Label(L10n.tr("Dirty Diaper", locale: locale), systemImage: "leaf.circle")
                            }
                            Button { quickDiaper(.mixed, baby: baby) } label: {
                                Label(L10n.tr("Mixed Diaper", locale: locale), systemImage: "sparkles")
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                    }
                }
            }
            .sheet(item: $activeSheet) { sheet in
                if let baby = activeBaby {
                    switch sheet {
                    case .bottle: BottleLogSheet(baby: baby)
                    case .solids: SolidLogSheet(baby: baby)
                    case .pumping: PumpingLogSheet(baby: baby)
                    case .nursing: ManualNursingSheet(baby: baby)
                    case .sleep: ManualSleepSheet(baby: baby)
                    case .growth: GrowthMeasurementSheet(baby: baby)
                    }
                }
            }
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TimelineFilterKind.allCases) { kind in
                    let isSelected = selectedFilter == kind
                    Button {
                        HapticEngine.selection()
                        selectedFilter = kind
                    } label: {
                        Text(kind.localizedTitle(locale: locale))
                            .font(AppTypography.captionBold)
                            .foregroundStyle(isSelected ? .white : ThemeColors.textPrimary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(
                                isSelected ? ThemeColors.brandPrimary : ThemeColors.cardBackground,
                                in: Capsule()
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(isSelected ? Color.clear : ThemeColors.subtleBorder, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func timelineRow(_ entry: TimelineEntryPayload, baby: BabyProfile) -> some View {
        let meta = rowMetadata(for: entry, baby: baby)
        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(meta.color.opacity(0.15))
                    .frame(width: 38, height: 38)
                Image(systemName: meta.symbol)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(meta.color)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(meta.title)
                        .font(AppTypography.cardTitle)
                        .foregroundStyle(ThemeColors.textPrimary)
                    Spacer()
                    Text(formatTime(entry.sortDate))
                        .font(AppTypography.caption)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                Text(meta.detail)
                    .font(AppTypography.caption)
                    .foregroundStyle(ThemeColors.textSecondary)
                if !meta.note.isEmpty {
                    Text(meta.note)
                        .font(.caption2)
                        .foregroundStyle(ThemeColors.textSecondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func rowMetadata(
        for entry: TimelineEntryPayload,
        baby: BabyProfile
    ) -> (title: String, detail: String, note: String, symbol: String, color: Color) {
        switch entry {
        case .feeding(let f):
            return (
                f.feedingType.localizedTitle(locale: locale),
                f.summaryText(volumeUnit: preferences.preferredVolumeUnit, locale: locale),
                f.notes,
                f.feedingType.sfSymbol,
                ThemeColors.feedingAmber
            )
        case .sleep(let s):
            return (
                s.sleepType.localizedTitle(locale: locale),
                "\(formatTime(s.startedAt)) – \(formatTime(s.endedAt)) · \(s.formattedDuration(locale: locale))",
                s.notes,
                s.sleepType.sfSymbol,
                ThemeColors.sleepIndigo
            )
        case .diaper(let d):
            return (
                L10n.tr("Diaper", locale: locale),
                d.kind.localizedTitle(locale: locale),
                d.notes,
                d.kind.sfSymbol,
                ThemeColors.diaperSky
            )
        case .pumping(let p):
            return (
                L10n.tr("Pumping", locale: locale),
                p.summaryText(volumeUnit: preferences.preferredVolumeUnit, locale: locale),
                p.notes,
                "waveform.path.ecg",
                ThemeColors.pumpingRose
            )
        case .growth(let g):
            var parts: [String] = []
            let unit = preferences.preferredGrowthUnitSystem
            if let w = g.weightKg {
                let p = WHOGrowthCalculator.percentile(value: w, metric: .weightKg, sex: baby.sex, ageMonths: baby.ageInMonthsWHO(at: g.measuredAt))
                parts.append("\(unit.formatWeight(kg: w, locale: locale)) (P\(Int(p.rounded())))")
            }
            if let l = g.lengthCm {
                parts.append(unit.formatLength(cm: l, locale: locale))
            }
            if let h = g.headCircumferenceCm {
                parts.append(L10n.tr("HC %@", locale: locale, arguments: [unit.formatLength(cm: h, locale: locale)]))
            }
            return (
                L10n.tr("Growth Check", locale: locale),
                parts.joined(separator: " · "),
                g.notes,
                "ruler.fill",
                ThemeColors.growthEmerald
            )
        }
    }

    private func buildSections(for baby: BabyProfile) -> [TimelineDaySection] {
        var all: [TimelineEntryPayload] = []
        all.append(contentsOf: baby.feedingLogs.map(TimelineEntryPayload.feeding))
        all.append(contentsOf: baby.sleepSessions.map(TimelineEntryPayload.sleep))
        all.append(contentsOf: baby.diaperLogs.map(TimelineEntryPayload.diaper))
        all.append(contentsOf: baby.pumpingLogs.map(TimelineEntryPayload.pumping))
        all.append(contentsOf: baby.growthMeasurements.map(TimelineEntryPayload.growth))

        let filtered = selectedFilter == .all ? all : all.filter { $0.filterKind == selectedFilter }
        let sorted = filtered.sorted { $0.sortDate > $1.sortDate }

        let calendar = Calendar.current
        var grouped: [Date: [TimelineEntryPayload]] = [:]
        for item in sorted {
            let dayStart = calendar.startOfDay(for: item.sortDate)
            grouped[dayStart, default: []].append(item)
        }

        return grouped.keys
            .sorted(by: >)
            .map { day in
                TimelineDaySection(id: day, dayStart: day, entries: grouped[day] ?? [])
            }
    }

    private func daySectionTitle(_ dayStart: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(dayStart) {
            return L10n.tr("Today", locale: locale)
        }
        if calendar.isDateInYesterday(dayStart) {
            return L10n.tr("Yesterday", locale: locale)
        }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: dayStart)
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    @MainActor
    private func quickDiaper(_ kind: DiaperKind, baby: BabyProfile) {
        let log = DiaperLog(babyID: baby.id, timestamp: Date(), kind: kind, baby: baby)
        modelContext.insert(log)
        baby.diaperLogs.append(log)
        try? modelContext.save()
        HapticEngine.success()
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
    }

    @MainActor
    private func deleteEntry(_ entry: TimelineEntryPayload, from baby: BabyProfile) {
        switch entry {
        case .feeding(let f):
            baby.feedingLogs.removeAll { $0.id == f.id }
            modelContext.delete(f)
        case .sleep(let s):
            baby.sleepSessions.removeAll { $0.id == s.id }
            modelContext.delete(s)
        case .diaper(let d):
            baby.diaperLogs.removeAll { $0.id == d.id }
            modelContext.delete(d)
        case .pumping(let p):
            baby.pumpingLogs.removeAll { $0.id == p.id }
            modelContext.delete(p)
        case .growth(let g):
            baby.growthMeasurements.removeAll { $0.id == g.id }
            modelContext.delete(g)
        }
        try? modelContext.save()
        HapticEngine.warning()
        CNSyncService.syncAll(preferences: preferences, isPro: storeManager.isPro, modelContext: modelContext, timerEngine: timerEngine)
    }
}
