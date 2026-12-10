import SwiftUI
import WidgetKit

public struct QuickRemoteTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetSnapshot
}

public struct QuickRemoteTimelineProvider: TimelineProvider {
    public func placeholder(in context: Context) -> QuickRemoteTimelineEntry {
        QuickRemoteTimelineEntry(
            date: Date(),
            snapshot: .placeholder(locale: L10n.activeLocale)
        )
    }

    public func getSnapshot(in context: Context, completion: @escaping (QuickRemoteTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .placeholder(locale: L10n.activeLocale)
        completion(QuickRemoteTimelineEntry(date: Date(), snapshot: loaded))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<QuickRemoteTimelineEntry>) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .empty()
        let entry = QuickRemoteTimelineEntry(date: Date(), snapshot: loaded)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

public struct QuickRemoteWidget: Widget {
    public let kind = "com.helpfulbench.tvremote.quick-remote"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: QuickRemoteTimelineProvider()) { entry in
            QuickRemoteWidgetEntryView(entry: entry)
                .environment(\.locale, L10n.activeLocale)
        }
        .configurationDisplayName(L10n.tr("Quick TV Remote"))
        .description(L10n.tr("Jump straight to your active TV remote, keyboard, or streaming apps."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct QuickRemoteWidgetEntryView: View {
    @Environment(\.locale) private var locale
    @Environment(\.widgetFamily) private var family
    let entry: QuickRemoteTimelineEntry

    private var activeTV: WidgetTVSummary? {
        entry.snapshot.activeDevice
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
                        Color(red: 0.08, green: 0.10, blue: 0.15),
                        Color(red: 0.13, green: 0.16, blue: 0.24)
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
                Image(systemName: activeTV?.brand.sfSymbol ?? "appletvremote.gen4.fill")
                    .font(.headline)
                    .foregroundStyle(Color(red: 0.38, green: 0.74, blue: 0.98))
                    .accessibilityHidden(true)
                Spacer()
                Text(activeTV?.brand.shortName ?? "TV")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))
            }

            Spacer(minLength: 0)

            Text(activeTV?.name ?? L10n.tr("Pair a Smart TV", locale: locale))
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(2)

            Text(activeTV?.displaySubtitle ?? L10n.tr("Tap to open remote", locale: locale))
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.72))
                .lineLimit(1)
        }
        .widgetURL(activeTV.map { AppConstants.deepLinkTVURL(for: $0.id) } ?? AppConstants.deepLinkRemoteURL)
    }

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: activeTV?.brand.sfSymbol ?? "appletvremote.gen4.fill")
                    .font(.title3)
                    .foregroundStyle(Color(red: 0.38, green: 0.74, blue: 0.98))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(activeTV?.name ?? L10n.tr("Pair a Smart TV", locale: locale))
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(activeTV?.displaySubtitle ?? L10n.tr("%d saved TV(s)", locale: locale, arguments: [entry.snapshot.savedDeviceCount]))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                }
                Spacer()
            }

            HStack(spacing: 8) {
                quickLinkTile(
                    title: L10n.tr("Remote", locale: locale),
                    symbol: "appletvremote.gen4.fill",
                    url: activeTV.map { AppConstants.deepLinkTVURL(for: $0.id) } ?? AppConstants.deepLinkRemoteURL
                )
                quickLinkTile(
                    title: L10n.tr("Keyboard", locale: locale),
                    symbol: "keyboard.fill",
                    url: AppConstants.deepLinkKeyboardURL
                )
                quickLinkTile(
                    title: L10n.tr("Apps", locale: locale),
                    symbol: "square.grid.2x2.fill",
                    url: AppConstants.deepLinkAppsURL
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
    }

    private var accessoryCircularView: some View {
        ZStack {
            AccessoryWidgetBackground()
            Image(systemName: "appletvremote.gen4.fill")
                .font(.title3)
                .accessibilityHidden(true)
        }
        .accessibilityLabel(activeTV?.name ?? L10n.tr("Quick TV Remote", locale: locale))
        .widgetURL(AppConstants.deepLinkRemoteURL)
    }

    private var accessoryRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(activeTV?.name ?? AppConstants.appName, systemImage: "tv.fill")
                .font(.caption.weight(.bold))
                .lineLimit(1)
            Text(activeTV?.displaySubtitle ?? L10n.tr("Tap to open remote", locale: locale))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .widgetURL(activeTV.map { AppConstants.deepLinkTVURL(for: $0.id) } ?? AppConstants.deepLinkRemoteURL)
    }
}
