import SwiftUI
import WidgetKit

public struct QuickPromptTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetSnapshot
}

public struct QuickPromptTimelineProvider: TimelineProvider {
    public func placeholder(in context: Context) -> QuickPromptTimelineEntry {
        QuickPromptTimelineEntry(
            date: Date(),
            snapshot: .placeholder(locale: L10n.activeLocale)
        )
    }

    public func getSnapshot(in context: Context, completion: @escaping (QuickPromptTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load()
        let snapshot: WidgetSnapshot
        if context.isPreview && loaded == nil {
            snapshot = .placeholder(locale: L10n.activeLocale)
        } else {
            snapshot = loaded ?? .placeholder(locale: L10n.activeLocale)
        }
        completion(QuickPromptTimelineEntry(date: Date(), snapshot: snapshot))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<QuickPromptTimelineEntry>) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .empty()
        let now = Date()
        let entry = QuickPromptTimelineEntry(date: now, snapshot: loaded)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

public struct QuickPromptWidget: Widget {
    public let kind = "com.helpfulbench.teleprompter.quick-prompt"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: QuickPromptTimelineProvider()) { entry in
            QuickPromptWidgetEntryView(entry: entry)
                .environment(\.locale, L10n.activeLocale)
        }
        .configurationDisplayName(L10n.tr("CueLens Quick Prompt", locale: L10n.activeLocale))
        .description(L10n.tr("Jump straight into your active teleprompter script and view recorded take counts.", locale: L10n.activeLocale))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct QuickPromptWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: QuickPromptTimelineEntry

    private var activeLocale: Locale {
        L10n.activeLocale
    }

    private var snapshot: WidgetSnapshot {
        entry.snapshot
    }

    private var activeScript: WidgetScriptSummary? {
        snapshot.activeScript
    }

    private var primaryDeepLink: URL {
        guard snapshot.isPro else { return AppConstants.deepLinkPaywallURL }
        if let activeScript {
            return AppConstants.deepLinkScriptURL(for: activeScript.id)
        }
        return AppConstants.deepLinkStudioURL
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
                        Color(red: 0.035, green: 0.051, blue: 0.086),
                        Color(red: 0.094, green: 0.129, blue: 0.235)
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
                        Image(systemName: "text.viewfinder")
                            .font(.headline)
                            .foregroundStyle(Color(red: 0.024, green: 0.714, blue: 0.831))
                        Spacer()
                        Text(L10n.tr("Pro", locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color(red: 0.310, green: 0.275, blue: 0.898), in: Capsule())
                    }
                    Spacer(minLength: 0)
                    Text(AppConstants.appName)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                    Text(L10n.tr("Unlock Quick-Prompt Widgets", locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.76))
                        .lineLimit(2)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: activeScript?.category.sfSymbol ?? "text.viewfinder")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color(red: 0.024, green: 0.714, blue: 0.831))
                        Spacer()
                        Text(String(format: "%.0f WPM", activeScript?.targetWPM ?? snapshot.defaultWPM))
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.78))
                    }

                    Spacer(minLength: 0)

                    if let script = activeScript {
                        Text(script.title)
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(2)

                        Text(
                            L10n.tr(
                                "%lld words · %lld takes",
                                locale: activeLocale,
                                arguments: [script.wordCount, snapshot.totalTakesCount]
                            )
                        )
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                    } else {
                        Text(L10n.tr("Ready to Prompt", locale: activeLocale))
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(2)

                        Text(L10n.tr("Tap to open Studio", locale: activeLocale))
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.72))
                            .lineLimit(1)
                    }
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
                        Label(AppConstants.appName, systemImage: "text.viewfinder")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                        Text(L10n.tr("Unlock 1-tap script launch, active WPM overview, and recorded take counts with CueLens Pro.", locale: activeLocale))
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
                        .background(Color(red: 0.310, green: 0.275, blue: 0.898), in: Capsule())
                }
                .widgetURL(AppConstants.deepLinkPaywallURL)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: activeScript?.category.sfSymbol ?? "text.viewfinder")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color(red: 0.024, green: 0.714, blue: 0.831))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(activeScript?.title ?? AppConstants.appName)
                                .font(.system(.headline, design: .rounded).weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)

                            Text(
                                L10n.tr(
                                    "%lld scripts · %lld takes · %.0f WPM",
                                    locale: activeLocale,
                                    arguments: [snapshot.totalScriptsCount, snapshot.totalTakesCount, activeScript?.targetWPM ?? snapshot.defaultWPM]
                                )
                            )
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(1)
                        }
                        Spacer()
                    }

                    HStack(spacing: 8) {
                        quickLinkTile(
                            title: L10n.tr("Studio", locale: activeLocale),
                            symbol: "video.fill",
                            url: activeScript.map { AppConstants.deepLinkScriptURL(for: $0.id) } ?? AppConstants.deepLinkStudioURL
                        )
                        quickLinkTile(
                            title: L10n.tr("Scripts", locale: activeLocale),
                            symbol: "doc.text.fill",
                            url: AppConstants.deepLinkScriptsURL
                        )
                        quickLinkTile(
                            title: L10n.tr("Takes", locale: activeLocale),
                            symbol: "film.stack.fill",
                            url: AppConstants.deepLinkTakesURL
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
            if snapshot.isPro {
                VStack(spacing: 0) {
                    Text("\(snapshot.totalTakesCount)")
                        .font(.headline.weight(.bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(L10n.tr("takes", locale: activeLocale))
                        .font(.caption2.weight(.bold))
                        .minimumScaleFactor(0.7)
                        .opacity(0.8)
                }
            } else {
                Image(systemName: "text.viewfinder")
                    .font(.title3)
            }
        }
        .widgetURL(primaryDeepLink)
    }

    private var accessoryRectangularView: some View {
        Group {
            if !snapshot.isPro {
                VStack(alignment: .leading, spacing: 2) {
                    Label(AppConstants.appName, systemImage: "text.viewfinder")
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
                        activeScript?.title ?? AppConstants.appName,
                        systemImage: activeScript?.category.sfSymbol ?? "text.viewfinder"
                    )
                    .font(.caption.weight(.bold))
                    .lineLimit(1)

                    Text(
                        L10n.tr(
                            "%.0f WPM · %lld takes",
                            locale: activeLocale,
                            arguments: [activeScript?.targetWPM ?? snapshot.defaultWPM, snapshot.totalTakesCount]
                        )
                    )
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
                .widgetURL(primaryDeepLink)
            }
        }
    }
}
