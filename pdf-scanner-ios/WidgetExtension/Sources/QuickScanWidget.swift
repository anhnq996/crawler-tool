import SwiftUI
import WidgetKit

public struct QuickScanTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetSnapshot
}

public struct QuickScanTimelineProvider: TimelineProvider {
    public func placeholder(in context: Context) -> QuickScanTimelineEntry {
        QuickScanTimelineEntry(
            date: Date(),
            snapshot: .placeholder(locale: L10n.activeLocale)
        )
    }

    public func getSnapshot(in context: Context, completion: @escaping (QuickScanTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .placeholder(locale: L10n.activeLocale)
        completion(QuickScanTimelineEntry(date: Date(), snapshot: loaded))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<QuickScanTimelineEntry>) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .empty()
        let entry = QuickScanTimelineEntry(date: Date(), snapshot: loaded)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

public struct QuickScanWidget: Widget {
    public let kind = "com.helpfulbench.pdfscanner.quick-scan"

    public init() {}

    public var body: some WidgetConfiguration {
        let activeLocale = L10n.activeLocale
        return StaticConfiguration(kind: kind, provider: QuickScanTimelineProvider()) { entry in
            QuickScanWidgetEntryView(entry: entry)
                .environment(\.locale, L10n.activeLocale)
        }
        .configurationDisplayName(L10n.tr("Quick PDF Scan", locale: activeLocale))
        .description(L10n.tr("Launch the offline document scanner, jump to OCR search, or open your latest scan.", locale: activeLocale))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct QuickScanWidgetEntryView: View {
    @Environment(\.locale) private var locale
    @Environment(\.widgetFamily) private var family
    let entry: QuickScanTimelineEntry

    private var recentDoc: WidgetDocumentSummary? {
        guard !entry.snapshot.isLocked else { return nil }
        return entry.snapshot.recentDocument
    }

    private var quickScanURL: URL {
        entry.snapshot.isPro ? AppConstants.deepLinkScanURL : AppConstants.deepLinkPaywallURL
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
                        Color(red: 0.06, green: 0.07, blue: 0.09),
                        Color(red: 0.10, green: 0.14, blue: 0.24)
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
                Image(systemName: entry.snapshot.isLocked ? "lock.doc.fill" : "doc.viewfinder.fill")
                    .font(.headline)
                    .foregroundStyle(Color(red: 0.23, green: 0.51, blue: 0.96))
                    .accessibilityHidden(true)
                Spacer()
                Text(entry.snapshot.isPro ? L10n.tr("PRO", locale: locale) : L10n.tr("OFFLINE", locale: locale))
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color(red: 0.96, green: 0.62, blue: 0.04))
            }

            Spacer(minLength: 0)

            if entry.snapshot.isLocked {
                Text(L10n.tr("Vault Locked", locale: locale))
                    .font(.system(.subheadline, design: .default).weight(.bold))
                    .foregroundStyle(.white)
                Text(L10n.tr("Tap to unlock VaultScan", locale: locale))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.72))
            } else {
                Text(recentDoc?.title ?? L10n.tr("Scan Document", locale: locale))
                    .font(.system(.subheadline, design: .default).weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)

                Text(recentDoc?.displaySubtitle(locale: locale) ?? L10n.tr("%d saved doc(s)", locale: locale, arguments: [entry.snapshot.totalDocuments]))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(1)
            }
        }
        .widgetURL(quickScanURL)
    }

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: entry.snapshot.isLocked ? "lock.doc.fill" : "doc.viewfinder.fill")
                    .font(.title3)
                    .foregroundStyle(Color(red: 0.23, green: 0.51, blue: 0.96))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.snapshot.isLocked
                         ? L10n.tr("VaultScan Locked", locale: locale)
                         : (recentDoc?.title ?? L10n.tr("VaultScan Offline Vault", locale: locale)))
                        .font(.system(.headline, design: .default).weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text(entry.snapshot.isLocked
                         ? L10n.tr("Protected by Face ID / Passcode", locale: locale)
                         : L10n.tr("%d doc(s) · %d OCR page(s)", locale: locale, arguments: [entry.snapshot.totalDocuments, entry.snapshot.indexedOCRPages]))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                }
                Spacer()
            }

            HStack(spacing: 8) {
                quickLinkTile(
                    title: L10n.tr("Scan", locale: locale),
                    symbol: "camera.viewfinder",
                    url: quickScanURL
                )
                quickLinkTile(
                    title: L10n.tr("Search", locale: locale),
                    symbol: "doc.text.magnifyingglass",
                    url: entry.snapshot.isPro ? AppConstants.deepLinkSearchURL : AppConstants.deepLinkPaywallURL
                )
                quickLinkTile(
                    title: recentDoc == nil ? L10n.tr("Library", locale: locale) : L10n.tr("Latest", locale: locale),
                    symbol: "doc.richtext",
                    url: recentDoc.map { AppConstants.deepLinkDocumentURL(for: $0.id) } ?? AppConstants.deepLinkLibraryURL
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
            Image(systemName: "doc.viewfinder.fill")
                .font(.title3)
                .accessibilityLabel(L10n.tr("Quick PDF Scan", locale: locale))
        }
        .widgetURL(quickScanURL)
    }

    private var accessoryRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(AppConstants.appName, systemImage: "doc.viewfinder")
                .font(.caption.weight(.bold))
                .lineLimit(1)
            Text(entry.snapshot.isLocked
                 ? L10n.tr("Vault Locked", locale: locale)
                 : L10n.tr("%d doc(s) · Tap to scan", locale: locale, arguments: [entry.snapshot.totalDocuments]))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .widgetURL(quickScanURL)
    }
}
