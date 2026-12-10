import SwiftUI
import WidgetKit

public struct NearbyDeviceTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetSnapshot
}

public struct NearbyDeviceTimelineProvider: TimelineProvider {
    public func placeholder(in context: Context) -> NearbyDeviceTimelineEntry {
        NearbyDeviceTimelineEntry(
            date: Date(),
            snapshot: .placeholder(locale: L10n.activeLocale)
        )
    }

    public func getSnapshot(in context: Context, completion: @escaping (NearbyDeviceTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .placeholder(locale: L10n.activeLocale)
        completion(NearbyDeviceTimelineEntry(date: Date(), snapshot: loaded))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<NearbyDeviceTimelineEntry>) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .empty()
        let entry = NearbyDeviceTimelineEntry(date: Date(), snapshot: loaded)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

public struct NearbyDeviceWidget: Widget {
    public let kind = "com.helpfulbench.bluetoothfinder.nearby-device"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NearbyDeviceTimelineProvider()) { entry in
            NearbyDeviceWidgetEntryView(entry: entry)
                .environment(\.locale, L10n.activeLocale)
        }
        .configurationDisplayName(L10n.tr("Quick Device Radar"))
        .description(L10n.tr("Jump straight to your pinned Bluetooth device finder, saved pins, or live BLE radar."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct NearbyDeviceWidgetEntryView: View {
    @Environment(\.locale) private var locale
    @Environment(\.widgetFamily) private var family
    let entry: NearbyDeviceTimelineEntry

    private var pinnedDevice: WidgetBLEDeviceSummary? {
        entry.snapshot.pinnedDevice
    }

    private var accentColor: Color {
        Color(red: 0.024, green: 0.714, blue: 0.831)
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
                        Color(red: 0.027, green: 0.051, blue: 0.094),
                        Color(red: 0.055, green: 0.114, blue: 0.200)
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
                Image(systemName: pinnedDevice?.category.sfSymbol ?? "dot.radiowaves.left.and.right")
                    .font(.headline)
                    .foregroundStyle(accentColor)
                    .accessibilityHidden(true)
                Spacer()
                Text(pinnedDevice?.category.shortLabel(locale: locale) ?? L10n.tr("Radar", locale: locale))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.72))
            }

            Spacer(minLength: 0)

            Text(pinnedDevice?.name ?? L10n.tr("Scan Nearby BLE", locale: locale))
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(2)

            Text(pinnedDevice?.displaySubtitle(useMetric: entry.snapshot.usesMetricUnits, locale: locale)
                 ?? L10n.tr("%d nearby detected", locale: locale, arguments: [entry.snapshot.nearbyCount]))
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(1)
        }
        .widgetURL(pinnedDevice.map { AppConstants.deepLinkDeviceURL(for: $0.id) } ?? AppConstants.deepLinkRadarURL)
    }

    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: pinnedDevice?.category.sfSymbol ?? "dot.radiowaves.left.and.right")
                    .font(.title3)
                    .foregroundStyle(accentColor)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(pinnedDevice?.name ?? L10n.tr("Scan Nearby BLE", locale: locale))
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(pinnedDevice?.displaySubtitle(useMetric: entry.snapshot.usesMetricUnits, locale: locale)
                         ?? L10n.tr("%d saved device(s)", locale: locale, arguments: [entry.snapshot.savedDeviceCount]))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                }
                Spacer()
            }

            HStack(spacing: 8) {
                quickLinkTile(
                    title: L10n.tr("Find", locale: locale),
                    symbol: "dot.radiowaves.left.and.right",
                    url: pinnedDevice.map { AppConstants.deepLinkDeviceURL(for: $0.id) } ?? AppConstants.deepLinkRadarURL
                )
                quickLinkTile(
                    title: L10n.tr("Saved", locale: locale),
                    symbol: "bookmark.fill",
                    url: AppConstants.deepLinkSavedURL
                )
                quickLinkTile(
                    title: L10n.tr("Inspector", locale: locale),
                    symbol: "waveform.path.ecg",
                    url: AppConstants.deepLinkInspectorURL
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
            Image(systemName: pinnedDevice?.category.sfSymbol ?? "dot.radiowaves.left.and.right")
                .font(.title3)
                .accessibilityLabel(pinnedDevice?.name ?? L10n.tr("Radar", locale: locale))
        }
        .widgetURL(pinnedDevice.map { AppConstants.deepLinkDeviceURL(for: $0.id) } ?? AppConstants.deepLinkRadarURL)
    }

    private var accessoryRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(pinnedDevice?.name ?? AppConstants.appName, systemImage: "dot.radiowaves.left.and.right")
                .font(.caption.weight(.bold))
                .lineLimit(1)
            Text(pinnedDevice?.displaySubtitle(useMetric: entry.snapshot.usesMetricUnits, locale: locale)
                 ?? L10n.tr("Tap to open radar", locale: locale))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .widgetURL(pinnedDevice.map { AppConstants.deepLinkDeviceURL(for: $0.id) } ?? AppConstants.deepLinkRadarURL)
    }
}
