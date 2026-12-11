import SwiftUI
import WidgetKit

public struct QuickSoundscapeTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetSnapshot
}

public struct QuickSoundscapeTimelineProvider: TimelineProvider {
    public func placeholder(in context: Context) -> QuickSoundscapeTimelineEntry {
        QuickSoundscapeTimelineEntry(
            date: Date(),
            snapshot: .placeholder(locale: L10n.activeLocale)
        )
    }

    public func getSnapshot(in context: Context, completion: @escaping (QuickSoundscapeTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load()
        let snapshot: WidgetSnapshot
        if context.isPreview && loaded == nil {
            snapshot = .placeholder(locale: L10n.activeLocale)
        } else {
            snapshot = loaded ?? .placeholder(locale: L10n.activeLocale)
        }
        completion(QuickSoundscapeTimelineEntry(date: Date(), snapshot: snapshot))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<QuickSoundscapeTimelineEntry>) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .empty(locale: L10n.activeLocale)
        let now = Date()
        var entries = [QuickSoundscapeTimelineEntry(date: now, snapshot: loaded)]
        var nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)

        if loaded.isPlaying, let endDate = loaded.timerEndDate, endDate > now {
            let standbySnapshot = WidgetSnapshot(
                isPlaying: false,
                activeMixTitle: loaded.activeMixTitle,
                activeLayers: loaded.activeLayers,
                timerRemainingSeconds: loaded.timerTotalSeconds,
                timerTotalSeconds: loaded.timerTotalSeconds,
                timerEndDate: nil,
                quickPresets: loaded.quickPresets,
                savedMixCount: loaded.savedMixCount,
                totalSleepMinutesThisWeek: loaded.totalSleepMinutesThisWeek,
                isPro: loaded.isPro,
                updatedAt: endDate
            )
            entries.append(QuickSoundscapeTimelineEntry(date: endDate, snapshot: standbySnapshot))
            if endDate < nextRefresh {
                nextRefresh = endDate.addingTimeInterval(1)
            }
        }

        completion(Timeline(entries: entries, policy: .after(nextRefresh)))
    }
}

public struct QuickSoundscapeWidget: Widget {
    public let kind = "com.helpfulbench.whitenoise.quick-soundscape"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: QuickSoundscapeTimelineProvider()) { entry in
            QuickSoundscapeWidgetEntryView(entry: entry)
                .environment(\.locale, L10n.activeLocale)
        }
        .configurationDisplayName(L10n.tr("HushDrift Soundscape"))
        .description(L10n.tr("Check your active sleep timer, jump to favorite soundscapes, and launch HushDrift in 1 tap."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct QuickSoundscapeWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: QuickSoundscapeTimelineEntry

    private var activeLocale: Locale {
        L10n.activeLocale
    }

    private var snapshot: WidgetSnapshot {
        entry.snapshot
    }

    private var primaryDeepLink: URL {
        guard snapshot.isPro else { return AppConstants.deepLinkPaywallURL }
        if let firstLayer = snapshot.activeLayers.first {
            return AppConstants.deepLinkSoundURL(for: firstLayer.soundType)
        }
        return AppConstants.deepLinkMixerURL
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
            default:
                smallView
            }
        }
        .containerBackground(for: .widget) {
            if family == .accessoryCircular || family == .accessoryRectangular {
                Color.clear
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.035, green: 0.055, blue: 0.118),
                        Color(red: 0.082, green: 0.114, blue: 0.235)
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
                            .foregroundStyle(Color(red: 0.220, green: 0.741, blue: 0.973))
                        Spacer()
                        Text(L10n.tr("Pro", locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color(red: 0.357, green: 0.373, blue: 0.937), in: Capsule())
                    }
                    Spacer(minLength: 0)
                    Text(AppConstants.appName)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                    Text(L10n.tr("Unlock Soundscape Widgets", locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(2)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: snapshot.isPlaying ? "waveform" : "moon.stars.fill")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(snapshot.isPlaying ? Color(red: 0.063, green: 0.725, blue: 0.506) : Color(red: 0.220, green: 0.741, blue: 0.973))
                        Spacer()
                        Text(snapshot.isPlaying ? L10n.tr("Playing", locale: activeLocale) : L10n.tr("Standby", locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white.opacity(0.76))
                    }

                    Spacer(minLength: 0)

                    Text(snapshot.activeMixTitle)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)

                    if snapshot.isPlaying, let endDate = snapshot.timerEndDate, endDate > entry.date {
                        HStack(spacing: 4) {
                            Image(systemName: "timer")
                                .font(.caption2)
                            Text(endDate, style: .timer)
                                .font(.caption2.weight(.bold))
                                .monospacedDigit()
                        }
                        .foregroundStyle(Color(red: 0.220, green: 0.741, blue: 0.973))
                    } else if let remaining = snapshot.timerRemainingSeconds {
                        Text(formatMinutesOrClock(remaining))
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.78))
                    } else {
                        Text(L10n.tr("All Night", locale: activeLocale))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.78))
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
                        Label(AppConstants.appName, systemImage: "moon.stars.fill")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                        Text(L10n.tr("Unlock 1-tap sleep presets, live countdown widgets, and 6-layer soundscapes with HushDrift Pro.", locale: activeLocale))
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
                        .background(Color(red: 0.357, green: 0.373, blue: 0.937), in: Capsule())
                }
                .widgetURL(AppConstants.deepLinkPaywallURL)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: snapshot.isPlaying ? "waveform" : "moon.stars.fill")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(snapshot.isPlaying ? Color(red: 0.063, green: 0.725, blue: 0.506) : Color(red: 0.220, green: 0.741, blue: 0.973))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(snapshot.activeMixTitle)
                                .font(.system(.headline, design: .rounded).weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)

                            if snapshot.isPlaying, let endDate = snapshot.timerEndDate, endDate > entry.date {
                                HStack(spacing: 4) {
                                    Text(L10n.tr("Sleep timer:", locale: activeLocale))
                                    Text(endDate, style: .timer)
                                        .monospacedDigit()
                                }
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.76))
                            } else {
                                Text(
                                    L10n.tr(
                                        "%lld mixes · %.0f min this week",
                                        locale: activeLocale,
                                        arguments: [snapshot.savedMixCount, snapshot.totalSleepMinutesThisWeek]
                                    )
                                )
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.76))
                                .lineLimit(1)
                            }
                        }
                        Spacer()
                    }

                    HStack(spacing: 8) {
                        if let firstPreset = snapshot.quickPresets.first {
                            quickTile(
                                title: firstPreset.name,
                                symbol: firstPreset.primarySound.sfSymbol,
                                url: AppConstants.deepLinkPresetURL(for: firstPreset.id)
                            )
                        } else {
                            quickTile(
                                title: L10n.tr("Pink Noise", locale: activeLocale),
                                symbol: ProceduralSoundType.pinkNoise.sfSymbol,
                                url: AppConstants.deepLinkSoundURL(for: .pinkNoise)
                            )
                        }

                        quickTile(
                            title: L10n.tr("Sleep Timer", locale: activeLocale),
                            symbol: "timer",
                            url: AppConstants.deepLinkTimerURL
                        )

                        quickTile(
                            title: L10n.tr("Presets", locale: activeLocale),
                            symbol: "moon.stars.fill",
                            url: AppConstants.deepLinkPresetsURL
                        )
                    }
                }
            }
        }
    }

    private func quickTile(title: String, symbol: String, url: URL) -> some View {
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
                let liveRemaining: TimeInterval? = if snapshot.isPlaying, let endDate = snapshot.timerEndDate, endDate > entry.date {
                    endDate.timeIntervalSince(entry.date)
                } else {
                    snapshot.timerRemainingSeconds
                }
                if snapshot.isPlaying, let remaining = liveRemaining {
                    VStack(spacing: 0) {
                        Text("\(max(1, Int((remaining / 60.0).rounded())))")
                            .font(.callout.weight(.bold))
                            .fontDesign(.rounded)
                            .monospacedDigit()
                            .lineLimit(1)
                        Text(L10n.tr("min", locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .opacity(0.8)
                    }
                } else {
                    Image(systemName: snapshot.isPlaying ? "waveform" : "moon.stars.fill")
                        .font(.title3)
                }
            } else {
                Image(systemName: "moon.stars.fill")
                    .font(.title3)
            }
        }
        .widgetURL(snapshot.isPro ? AppConstants.deepLinkTimerURL : AppConstants.deepLinkPaywallURL)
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
                    Label(snapshot.activeMixTitle, systemImage: snapshot.isPlaying ? "waveform" : "moon.stars.fill")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)

                    if snapshot.isPlaying, let endDate = snapshot.timerEndDate, endDate > entry.date {
                        Text(endDate, style: .timer)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else if let remaining = snapshot.timerRemainingSeconds {
                        Text(formatMinutesOrClock(remaining))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else {
                        Text(L10n.tr("Tap to open mixer", locale: activeLocale))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .widgetURL(primaryDeepLink)
            }
        }
    }

    private func formatMinutesOrClock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
