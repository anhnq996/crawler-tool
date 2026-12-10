import SwiftUI
import WidgetKit

public struct CribNoteTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetSnapshot
}

public struct CribNoteTimelineProvider: TimelineProvider {
    public func placeholder(in context: Context) -> CribNoteTimelineEntry {
        CribNoteTimelineEntry(
            date: Date(),
            snapshot: .placeholder(locale: L10n.activeLocale)
        )
    }

    public func getSnapshot(in context: Context, completion: @escaping (CribNoteTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load()
        let snapshot: WidgetSnapshot
        if context.isPreview && loaded == nil {
            snapshot = .placeholder(locale: L10n.activeLocale)
        } else {
            snapshot = loaded ?? .placeholder(locale: L10n.activeLocale)
        }
        completion(CribNoteTimelineEntry(date: Date(), snapshot: snapshot))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<CribNoteTimelineEntry>) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .empty()
        let now = Date()
        let entry = CribNoteTimelineEntry(date: now, snapshot: loaded)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

public struct CribNoteStatusWidget: Widget {
    public let kind = "com.helpfulbench.babytracker.quick-status"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CribNoteTimelineProvider()) { entry in
            CribNoteStatusWidgetEntryView(entry: entry)
                .environment(\.locale, L10n.activeLocale)
        }
        .configurationDisplayName(L10n.tr("CribNote Baby Status"))
        .description(L10n.tr("Glance at last feed side and time, wake-window countdown, and daily diaper count."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct CribNoteStatusWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CribNoteTimelineEntry

    private var activeLocale: Locale {
        L10n.activeLocale
    }

    private var snapshot: WidgetSnapshot {
        entry.snapshot
    }

    private var primaryDeepLink: URL {
        guard snapshot.isPro else { return AppConstants.deepLinkPaywallURL }
        return AppConstants.deepLinkDashboardURL
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallView
            case .systemMedium:
                mediumView
            case .accessoryCircular:
                accessoryCircularView
            case .accessoryRectangular:
                accessoryRectangularView
            @unknown default:
                smallView
            }
        }
        .containerBackground(for: .widget) {
            if family == .accessoryCircular || family == .accessoryRectangular {
                Color.clear
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.059, green: 0.090, blue: 0.118),
                        Color(red: 0.075, green: 0.173, blue: 0.188)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    private var smallView: some View {
        Group {
            if !snapshot.isPro {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "moon.stars.fill")
                            .font(.headline)
                            .foregroundStyle(Color(red: 0.176, green: 0.831, blue: 0.749))
                            .accessibilityHidden(true)
                        Spacer()
                        Text(L10n.tr("Pro", locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color(red: 0.051, green: 0.580, blue: 0.533), in: Capsule())
                    }
                    Spacer(minLength: 0)
                    Text(AppConstants.appName)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                    Text(L10n.tr("Unlock Baby Widgets", locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.78))
                        .lineLimit(2)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(snapshot.babyName)
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer()
                        if snapshot.isNursingTimerRunning, let side = snapshot.activeNursingSide {
                            Text(side.shortBadge(locale: activeLocale))
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color(red: 0.851, green: 0.467, blue: 0.024), in: Capsule())
                        } else if let side = snapshot.lastBreastSide, snapshot.lastFeedType == .nursing {
                            Text(side.shortBadge(locale: activeLocale))
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Color(red: 0.984, green: 0.749, blue: 0.141))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.14), in: Capsule())
                        }
                    }

                    Spacer(minLength: 0)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.tr("Last Feed", locale: activeLocale))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.65))
                        Text(feedDisplayText)
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }

                    HStack(spacing: 4) {
                        Image(systemName: "moon.zzz.fill")
                            .font(.caption2)
                            .foregroundStyle(Color(red: 0.506, green: 0.549, blue: 0.973))
                            .accessibilityHidden(true)
                        Text(wakeStatusShortText)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.88))
                            .lineLimit(1)
                    }

                    Text(L10n.tr("Diapers: %lldW · %lldD", locale: activeLocale, arguments: [snapshot.todayWetCount, snapshot.todayDirtyCount]))
                        .font(.caption2)
                        .foregroundStyle(Color(red: 0.220, green: 0.741, blue: 0.973))
                        .lineLimit(1)
                }
            }
        }
        .widgetURL(primaryDeepLink)
    }

    private var mediumView: some View {
        Group {
            if !snapshot.isPro {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Label(AppConstants.appName, systemImage: "moon.stars.fill")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                        Text(L10n.tr("See last feed side, wake-window countdown, and daily diaper counts right on your Home & Lock Screen with CribNote Pro.", locale: activeLocale))
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.8))
                            .lineLimit(3)
                    }
                    Spacer()
                    Text(L10n.tr("Upgrade", locale: activeLocale))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Color(red: 0.051, green: 0.580, blue: 0.533), in: Capsule())
                }
                .widgetURL(AppConstants.deepLinkPaywallURL)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        HStack(spacing: 6) {
                            Image(systemName: "moon.stars.fill")
                                .foregroundStyle(Color(red: 0.176, green: 0.831, blue: 0.749))
                            Text(snapshot.babyName)
                                .font(.system(.headline, design: .rounded).weight(.bold))
                                .foregroundStyle(.white)
                            if !snapshot.babyAgeLabel.isEmpty {
                                Text("· \(snapshot.babyAgeLabel)")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.7))
                            }
                        }
                        Spacer()
                        Text(L10n.tr("%lld feeds today", locale: activeLocale, arguments: [snapshot.todayFeedCount]))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.75))
                    }

                    HStack(spacing: 8) {
                        metricTile(
                            title: L10n.tr("Last Feed", locale: activeLocale),
                            value: feedDisplayText,
                            symbol: "heart.circle.fill",
                            tint: Color(red: 0.984, green: 0.749, blue: 0.141),
                            url: AppConstants.deepLinkDashboardURL
                        )
                        metricTile(
                            title: L10n.tr("Wake Window", locale: activeLocale),
                            value: wakeStatusShortText,
                            symbol: "sun.min.fill",
                            tint: Color(red: 0.506, green: 0.549, blue: 0.973),
                            url: AppConstants.deepLinkDashboardURL
                        )
                        metricTile(
                            title: L10n.tr("Diapers", locale: activeLocale),
                            value: L10n.tr("%lldW · %lldD", locale: activeLocale, arguments: [snapshot.todayWetCount, snapshot.todayDirtyCount]),
                            symbol: "drop.circle.fill",
                            tint: Color(red: 0.220, green: 0.741, blue: 0.973),
                            url: AppConstants.deepLinkTimelineURL
                        )
                    }
                }
            }
        }
    }

    private func metricTile(title: String, value: String, symbol: String, tint: Color, url: URL) -> some View {
        Link(destination: url) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Image(systemName: symbol)
                        .font(.caption2)
                        .foregroundStyle(tint)
                        .accessibilityHidden(true)
                    Text(title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
                Text(value)
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(10)
            .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var accessoryCircularView: some View {
        ZStack {
            AccessoryWidgetBackground()
            if !snapshot.isPro {
                Image(systemName: "moon.stars.fill")
                    .font(.title3)
                    .accessibilityLabel(AppConstants.appName)
            } else if snapshot.isNursingTimerRunning, let side = snapshot.activeNursingSide {
                VStack(spacing: 0) {
                    Text(side.shortBadge(locale: activeLocale))
                        .font(.system(.callout, design: .rounded).weight(.bold))
                    Text(L10n.tr("LIVE", locale: activeLocale))
                        .font(.caption2.weight(.bold))
                }
            } else {
                VStack(spacing: 0) {
                    Text("\(snapshot.todayDiaperTotal)")
                        .font(.system(.callout, design: .rounded).weight(.bold))
                        .monospacedDigit()
                    Text(snapshot.lastBreastSide?.shortBadge(locale: activeLocale) ?? "CN")
                        .font(.caption2.weight(.bold))
                        .opacity(0.82)
                }
            }
        }
        .widgetURL(primaryDeepLink)
    }

    private var accessoryRectangularView: some View {
        Group {
            if !snapshot.isPro {
                VStack(alignment: .leading, spacing: 2) {
                    Label(AppConstants.appName, systemImage: "moon.stars.fill")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                    Text(L10n.tr("Unlock Pro Widgets", locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .widgetURL(AppConstants.deepLinkPaywallURL)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Label("\(snapshot.babyName) · \(feedDisplayText)", systemImage: "heart.circle.fill")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                    Text("\(wakeStatusShortText) · \(L10n.tr("%lldW/%lldD", locale: activeLocale, arguments: [snapshot.todayWetCount, snapshot.todayDirtyCount]))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .widgetURL(primaryDeepLink)
            }
        }
    }

    private var feedDisplayText: String {
        if snapshot.isNursingTimerRunning, let side = snapshot.activeNursingSide {
            return L10n.tr("Nursing (%@)", locale: activeLocale, arguments: [side.shortBadge(locale: activeLocale)])
        }
        return snapshot.feedSummaryLabel(at: entry.date, locale: activeLocale)
    }

    private var wakeStatusShortText: String {
        switch snapshot.wakeWindowState(at: entry.date) {
        case .sleepingNow:
            return L10n.tr("Sleeping now", locale: activeLocale)
        case .upcoming(let minsRem, _):
            return L10n.tr("Nap in %@", locale: activeLocale, arguments: [BabyDurationFormatting.compactMinutesFromMinutes(minsRem, locale: activeLocale)])
        case .sweetSpot(let minsRem, _):
            return L10n.tr("Sweet spot · %@", locale: activeLocale, arguments: [BabyDurationFormatting.compactMinutesFromMinutes(minsRem, locale: activeLocale)])
        case .overdue(let minsOver, _):
            return L10n.tr("Over by %@", locale: activeLocale, arguments: [BabyDurationFormatting.compactMinutesFromMinutes(minsOver, locale: activeLocale)])
        case .noSleepLoggedYet:
            return L10n.tr("Window %lld–%lldm", locale: activeLocale, arguments: [snapshot.wakeWindowMinMinutes, snapshot.wakeWindowMaxMinutes])
        }
    }
}
