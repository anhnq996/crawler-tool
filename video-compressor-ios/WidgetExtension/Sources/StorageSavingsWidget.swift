import SwiftUI
import WidgetKit

public struct StorageSavingsTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetSnapshot
}

public struct StorageSavingsTimelineProvider: TimelineProvider {
    public func placeholder(in context: Context) -> StorageSavingsTimelineEntry {
        StorageSavingsTimelineEntry(
            date: Date(),
            snapshot: .placeholder(locale: L10n.activeLocale)
        )
    }

    public func getSnapshot(in context: Context, completion: @escaping (StorageSavingsTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .placeholder(locale: L10n.activeLocale)
        completion(StorageSavingsTimelineEntry(date: Date(), snapshot: loaded))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<StorageSavingsTimelineEntry>) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .empty()
        let entry = StorageSavingsTimelineEntry(date: Date(), snapshot: loaded)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

public struct StorageSavingsWidget: Widget {
    public let kind = "com.helpfulbench.videocompressor.storage-savings"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StorageSavingsTimelineProvider()) { entry in
            StorageSavingsWidgetEntryView(entry: entry)
                .environment(\.locale, L10n.activeLocale)
        }
        .configurationDisplayName(L10n.tr("Storage Savings"))
        .description(L10n.tr("Track total storage reclaimed and launch ClipSlim presets in one tap."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct StorageSavingsWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: StorageSavingsTimelineEntry

    private var activeLocale: Locale {
        L10n.activeLocale
    }

    private var savedText: String {
        ByteFormatting.formatBytes(entry.snapshot.totalSavedBytes, locale: activeLocale)
    }

    private var averagePercentText: String {
        ByteFormatting.formatSavingsPercent(entry.snapshot.averageSavingsPercent, locale: activeLocale)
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
                        Color(red: 0.059, green: 0.075, blue: 0.125),
                        Color(red: 0.133, green: 0.153, blue: 0.275)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "film.stack.fill")
                    .font(.headline)
                    .foregroundStyle(Color(red: 0.220, green: 0.741, blue: 0.973))
                Spacer()
                Text(AppConstants.appName)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.72))
            }

            Spacer(minLength: 0)

            Text(savedText)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(Color(red: 0.063, green: 0.725, blue: 0.506))
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(L10n.tr("Total Reclaimed", locale: activeLocale))
                .font(.caption2.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(1)

            if let lastJob = entry.snapshot.lastJob {
                Text(
                    L10n.tr(
                        "%@ · -%@",
                        locale: activeLocale,
                        arguments: [
                            lastJob.fileName,
                            ByteFormatting.formatSavingsPercent(lastJob.savingsPercent, locale: activeLocale)
                        ]
                    )
                )
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.68))
                .lineLimit(1)
            } else {
                Text(L10n.tr("Tap to shrink a video", locale: activeLocale))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.68))
                    .lineLimit(1)
            }
        }
        .widgetURL(AppConstants.deepLinkCompressURL)
    }

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: "film.stack.fill")
                            .foregroundStyle(Color(red: 0.220, green: 0.741, blue: 0.973))
                        Text(AppConstants.appName)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white.opacity(0.82))
                    }

                    Text(savedText)
                        .font(.system(.title2, design: .rounded).weight(.bold))
                        .foregroundStyle(Color(red: 0.063, green: 0.725, blue: 0.506))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(L10n.tr("-%@ avg", locale: activeLocale, arguments: [averagePercentText]))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                    Text(L10n.tr("%d video(s)", locale: activeLocale, arguments: [entry.snapshot.totalJobsCount]))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.72))
                }
            }

            HStack(spacing: 8) {
                quickLinkTile(
                    title: CompressionPreset.balancedHEVC.localizedShortName(locale: activeLocale),
                    symbol: CompressionPreset.balancedHEVC.sfSymbol,
                    url: AppConstants.deepLinkPresetURL(for: .balancedHEVC)
                )
                quickLinkTile(
                    title: CompressionPreset.discord10MB.localizedShortName(locale: activeLocale),
                    symbol: CompressionPreset.discord10MB.sfSymbol,
                    url: AppConstants.deepLinkPresetURL(for: .discord10MB)
                )
                quickLinkTile(
                    title: L10n.tr("Batch", locale: activeLocale),
                    symbol: "square.stack.3d.up.fill",
                    url: AppConstants.deepLinkBatchURL
                )
            }
        }
        .widgetURL(AppConstants.deepLinkHistoryURL)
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
            .padding(.vertical, 9)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var accessoryCircularView: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 1) {
                Image(systemName: "film.stack.fill")
                    .font(.caption)
                Text(averagePercentText)
                    .font(.system(.caption2, design: .rounded).weight(.bold))
                    .minimumScaleFactor(0.7)
            }
        }
        .widgetURL(AppConstants.deepLinkCompressURL)
    }

    private var accessoryRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(L10n.tr("ClipSlim Saved", locale: activeLocale), systemImage: "film.stack.fill")
                .font(.caption.weight(.bold))
                .lineLimit(1)
            Text(L10n.tr("%@ · -%@ avg", locale: activeLocale, arguments: [savedText, averagePercentText]))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .widgetURL(AppConstants.deepLinkCompressURL)
    }
}
