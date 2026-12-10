import SwiftUI
import WidgetKit

public struct StorageCleanerTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetStorageSummary
}

public struct StorageCleanerTimelineProvider: TimelineProvider {
    public func placeholder(in context: Context) -> StorageCleanerTimelineEntry {
        StorageCleanerTimelineEntry(date: Date(), snapshot: .placeholder())
    }

    public func getSnapshot(in context: Context, completion: @escaping (StorageCleanerTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .placeholder()
        completion(StorageCleanerTimelineEntry(date: Date(), snapshot: loaded))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<StorageCleanerTimelineEntry>) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .empty()
        let entry = StorageCleanerTimelineEntry(date: Date(), snapshot: loaded)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

public struct StorageCleanerWidget: Widget {
    public let kind = "com.helpfulbench.photocleaner.storage-cleaner"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StorageCleanerTimelineProvider()) { entry in
            StorageCleanerWidgetEntryView(entry: entry)
                .environment(\.locale, L10n.activeLocale)
        }
        .configurationDisplayName(L10n.tr("Storage & Photo Cleaner"))
        .description(L10n.tr("Monitor reclaimable photo storage and jump straight into Smart Clean, Swipe, or your Review Bin."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct StorageCleanerWidgetEntryView: View {
    @Environment(\.locale) private var locale
    @Environment(\.widgetFamily) private var family
    let entry: StorageCleanerTimelineEntry

    private var summary: WidgetStorageSummary {
        entry.snapshot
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
                        Color(red: 0.055, green: 0.067, blue: 0.098),
                        Color(red: 0.114, green: 0.125, blue: 0.216)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.headline)
                    .foregroundStyle(Color(red: 0.063, green: 0.725, blue: 0.506))
                    .accessibilityHidden(true)
                Spacer()
                Text("\(summary.usedPercentInt)%")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.75))
            }

            Spacer(minLength: 0)

            Text(ByteFormatting.formatCompactMB(summary.reclaimableBytes))
                .font(.system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(Color(red: 0.063, green: 0.725, blue: 0.506))
                .lineLimit(1)

            Text(
                summary.stagedCount > 0
                    ? L10n.tr("%lld staged in Bin", locale: locale, arguments: [summary.stagedCount])
                    : L10n.tr("Reclaimable now", locale: locale)
            )
            .font(.caption2)
            .foregroundStyle(.white.opacity(0.78))
            .lineLimit(1)
        }
        .widgetURL(summary.stagedCount > 0 ? AppConstants.deepLinkBinURL : AppConstants.deepLinkDashboardURL)
        .accessibilityElement(children: .combine)
    }

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.title3)
                    .foregroundStyle(Color(red: 0.063, green: 0.725, blue: 0.506))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        L10n.tr(
                            "%@ Reclaimable",
                            locale: locale,
                            arguments: [ByteFormatting.formatCompactMB(summary.reclaimableBytes)]
                        )
                    )
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                    Text(
                        L10n.tr(
                            "%lld duplicates · %lld large items",
                            locale: locale,
                            arguments: [
                                summary.duplicateCount + summary.similarCount,
                                summary.largeVideoCount + summary.screenshotCount
                            ]
                        )
                    )
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.74))
                    .lineLimit(1)
                }

                Spacer()

                Text("\(summary.usedPercentInt)%")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.12), in: Capsule())
                    .foregroundStyle(.white)
            }

            HStack(spacing: 8) {
                quickLinkTile(
                    title: L10n.tr("Smart Clean", locale: locale),
                    symbol: "square.on.square.fill",
                    url: AppConstants.deepLinkCleanURL
                )
                quickLinkTile(
                    title: L10n.tr("Swipe", locale: locale),
                    symbol: "hand.draw.fill",
                    url: AppConstants.deepLinkSwipeURL
                )
                quickLinkTile(
                    title: L10n.tr("Bin (%lld)", locale: locale, arguments: [summary.stagedCount]),
                    symbol: "trash.circle.fill",
                    url: AppConstants.deepLinkBinURL
                )
            }
        }
    }

    private func quickLinkTile(title: String, symbol: String, url: URL) -> some View {
        Link(destination: url) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .accessibilityLabel(title)
    }

    private var accessoryCircularView: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 1) {
                Image(systemName: "sparkles")
                    .font(.caption2)
                    .accessibilityHidden(true)
                Text("\(summary.usedPercentInt)%")
                    .font(.caption2.weight(.bold))
            }
        }
        .widgetURL(AppConstants.deepLinkDashboardURL)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(AppConstants.appName), \(summary.usedPercentInt)%")
    }

    private var accessoryRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(AppConstants.appName, systemImage: "sparkles.rectangle.stack.fill")
                .font(.caption.weight(.bold))
                .lineLimit(1)
            Text(
                L10n.tr(
                    "%@ reclaimable · %lld bin",
                    locale: locale,
                    arguments: [ByteFormatting.formatCompactMB(summary.reclaimableBytes), summary.stagedCount]
                )
            )
            .font(.caption2)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .widgetURL(summary.stagedCount > 0 ? AppConstants.deepLinkBinURL : AppConstants.deepLinkDashboardURL)
        .accessibilityElement(children: .combine)
    }
}
