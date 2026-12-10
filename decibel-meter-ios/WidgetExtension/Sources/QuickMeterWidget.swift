import SwiftUI
import WidgetKit

public struct QuickMeterTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetSnapshot
}

public struct QuickMeterTimelineProvider: TimelineProvider {
    public func placeholder(in context: Context) -> QuickMeterTimelineEntry {
        QuickMeterTimelineEntry(
            date: Date(),
            snapshot: .placeholder(locale: L10n.activeLocale)
        )
    }

    public func getSnapshot(in context: Context, completion: @escaping (QuickMeterTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load()
        let snapshot: WidgetSnapshot
        if context.isPreview && loaded == nil {
            snapshot = .placeholder(locale: L10n.activeLocale)
        } else {
            snapshot = loaded ?? .placeholder(locale: L10n.activeLocale)
        }
        completion(QuickMeterTimelineEntry(date: Date(), snapshot: snapshot))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<QuickMeterTimelineEntry>) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .empty()
        let now = Date()
        let entry = QuickMeterTimelineEntry(date: now, snapshot: loaded)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

public struct QuickMeterWidget: Widget {
    public let kind = "com.helpfulbench.decibelmeter.quick-meter"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: QuickMeterTimelineProvider()) { entry in
            QuickMeterWidgetEntryView(entry: entry)
                .environment(\.locale, L10n.activeLocale)
        }
        .configurationDisplayName(L10n.tr("DecibelLab Meter"))
        .description(L10n.tr("View your latest noise reading, daily NIOSH/OSHA dose, and jump straight to live metering."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct QuickMeterWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: QuickMeterTimelineEntry

    private var activeLocale: Locale {
        L10n.activeLocale
    }

    private var snapshot: WidgetSnapshot {
        entry.snapshot
    }

    private var latestSession: WidgetSessionSummary? {
        snapshot.latestSession
    }

    private var primaryDB: Double? {
        snapshot.lastMeasuredDB ?? latestSession?.laeqDB
    }

    private var activeZone: NoiseExposureZone {
        if let db = primaryDB {
            return NoiseExposureZone.from(decibels: db)
        }
        return snapshot.currentZone
    }

    private var primaryDeepLink: URL {
        guard snapshot.isPro else { return AppConstants.deepLinkPaywallURL }
        if let latestSession {
            return AppConstants.deepLinkSessionURL(for: latestSession.id)
        }
        return AppConstants.deepLinkMeterURL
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
                        Color(red: 0.043, green: 0.063, blue: 0.094),
                        Color(red: 0.086, green: 0.125, blue: 0.184)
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
                        Image(systemName: "waveform.circle.fill")
                            .font(.headline)
                            .foregroundStyle(Color(red: 0.055, green: 0.647, blue: 0.914))
                        Spacer()
                        Text(L10n.tr("Pro", locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color(red: 0.008, green: 0.518, blue: 0.780), in: Capsule())
                    }
                    Spacer(minLength: 0)
                    Text(AppConstants.appName)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                    Text(L10n.tr("Unlock Acoustic Widgets", locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(2)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: activeZone.sfSymbol)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(zoneColor(for: activeZone))
                        Spacer()
                        Text(snapshot.activeWeighting.shortUnit)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white.opacity(0.72))
                    }

                    Spacer(minLength: 0)

                    if let db = primaryDB {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(String(format: "%.1f", db))
                                .font(.system(.title, design: .rounded).weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text("dB")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(zoneColor(for: activeZone))
                        }

                        Text(activeZone.localizedTitle(locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(zoneColor(for: activeZone))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(zoneColor(for: activeZone).opacity(0.2), in: Capsule())
                    } else {
                        Text(L10n.tr("Ready to Measure", locale: activeLocale))
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                    }

                    Text(latestSession?.title ?? L10n.tr("Tap to open meter", locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.72))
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
                        Label(AppConstants.appName, systemImage: "waveform.circle.fill")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                        Text(L10n.tr("Unlock live sound snapshots, daily NIOSH/OSHA dose, and 1-tap Meter & Monitor shortcuts with DecibelLab Pro.", locale: activeLocale))
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.78))
                            .lineLimit(3)
                    }
                    Spacer()
                    Text(L10n.tr("Upgrade", locale: activeLocale))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Color(red: 0.008, green: 0.518, blue: 0.780), in: Capsule())
                }
                .widgetURL(AppConstants.deepLinkPaywallURL)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: activeZone.sfSymbol)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(zoneColor(for: activeZone))

                        VStack(alignment: .leading, spacing: 2) {
                            if let db = primaryDB {
                                Text(String(format: "%.1f %@ · %@", db, snapshot.activeWeighting.shortUnit, activeZone.localizedTitle(locale: activeLocale)))
                                    .font(.system(.headline, design: .rounded).weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                            } else {
                                Text(AppConstants.appName)
                                    .font(.system(.headline, design: .rounded).weight(.bold))
                                    .foregroundStyle(.white)
                            }
                            Text(
                                L10n.tr(
                                    "Daily Dose: %.0f%% · %lld saved",
                                    locale: activeLocale,
                                    arguments: [snapshot.dailyDosePercent, snapshot.savedSessionsCount]
                                )
                            )
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.74))
                            .lineLimit(1)
                        }
                        Spacer()
                    }

                    HStack(spacing: 8) {
                        quickLinkTile(
                            title: L10n.tr("Live Meter", locale: activeLocale),
                            symbol: "gauge.with.dots.needle.67percent",
                            url: AppConstants.deepLinkMeterURL
                        )
                        quickLinkTile(
                            title: L10n.tr("Monitor", locale: activeLocale),
                            symbol: "waveform.path.ecg",
                            url: AppConstants.deepLinkMonitorURL
                        )
                        quickLinkTile(
                            title: L10n.tr("History", locale: activeLocale),
                            symbol: "clock.arrow.circlepath",
                            url: latestSession.map { AppConstants.deepLinkSessionURL(for: $0.id) } ?? AppConstants.deepLinkHistoryURL
                        )
                    }
                }
            }
        }
    }

    private func quickLinkTile(title: String, symbol: String, url: URL) -> some View {
        Link(destination: url) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                Text(title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var accessoryCircularView: some View {
        ZStack {
            AccessoryWidgetBackground()
            if snapshot.isPro, let db = primaryDB {
                VStack(spacing: 0) {
                    Text(String(format: "%.0f", db))
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("dB")
                        .font(.caption2.weight(.bold))
                        .opacity(0.8)
                        .minimumScaleFactor(0.7)
                }
            } else {
                Image(systemName: "waveform.circle.fill")
                    .font(.title3)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            snapshot.isPro && primaryDB != nil
                ? String(format: "%.0f %@", primaryDB ?? 0, snapshot.activeWeighting.shortUnit)
                : AppConstants.appName
        )
        .widgetURL(snapshot.isPro ? AppConstants.deepLinkMeterURL : AppConstants.deepLinkPaywallURL)
    }

    private var accessoryRectangularView: some View {
        Group {
            if !snapshot.isPro {
                VStack(alignment: .leading, spacing: 2) {
                    Label(AppConstants.appName, systemImage: "waveform")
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
                    Label(
                        latestSession?.title ?? AppConstants.appName,
                        systemImage: activeZone.sfSymbol
                    )
                    .font(.caption.weight(.bold))
                    .lineLimit(1)

                    if let db = primaryDB {
                        Text(String(format: "%.1f %@ · %@", db, snapshot.activeWeighting.shortUnit, activeZone.localizedTitle(locale: activeLocale)))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else {
                        Text(L10n.tr("Tap to open meter", locale: activeLocale))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .widgetURL(primaryDeepLink)
            }
        }
    }

    private func zoneColor(for zone: NoiseExposureZone) -> Color {
        switch zone {
        case .quiet: return Color(red: 0.063, green: 0.725, blue: 0.506)
        case .moderate: return Color(red: 0.055, green: 0.647, blue: 0.914)
        case .loud: return Color(red: 0.961, green: 0.620, blue: 0.043)
        case .hazardous: return Color(red: 0.976, green: 0.451, blue: 0.086)
        case .extreme: return Color(red: 0.937, green: 0.267, blue: 0.267)
        }
    }
}
