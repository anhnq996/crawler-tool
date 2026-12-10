import SwiftUI
import WidgetKit

public struct ShiftSummaryTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetSnapshot
}

public struct ShiftSummaryTimelineProvider: TimelineProvider {
    public func placeholder(in context: Context) -> ShiftSummaryTimelineEntry {
        ShiftSummaryTimelineEntry(
            date: Date(),
            snapshot: .placeholder(locale: L10n.activeLocale)
        )
    }

    public func getSnapshot(in context: Context, completion: @escaping (ShiftSummaryTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load()
        let snapshot: WidgetSnapshot
        if context.isPreview && loaded == nil {
            snapshot = .placeholder(locale: L10n.activeLocale)
        } else {
            snapshot = loaded ?? .placeholder(locale: L10n.activeLocale)
        }
        completion(ShiftSummaryTimelineEntry(date: Date(), snapshot: snapshot))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<ShiftSummaryTimelineEntry>) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .empty(locale: L10n.activeLocale)
        let now = Date()
        let entry = ShiftSummaryTimelineEntry(date: now, snapshot: loaded)
        let refreshMinutes = loaded.activeShift != nil ? 10 : 30
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: refreshMinutes, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

public struct ShiftSummaryWidget: Widget {
    public let kind = "com.helpfulbench.workhours.shift-summary"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ShiftSummaryTimelineProvider()) { entry in
            ShiftSummaryWidgetEntryView(entry: entry)
                .environment(\.locale, L10n.activeLocale)
        }
        .configurationDisplayName(L10n.tr("ShiftLedger Summary"))
        .description(L10n.tr("Track your live shift timer, worked hours, and current pay period earnings right from your Home or Lock Screen."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct ShiftSummaryWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ShiftSummaryTimelineEntry

    private var activeLocale: Locale {
        L10n.activeLocale
    }

    private var snapshot: WidgetSnapshot {
        entry.snapshot
    }

    private var primaryDeepLink: URL {
        guard snapshot.isPro else { return AppConstants.deepLinkPaywallURL }
        if snapshot.activeShift != nil {
            return AppConstants.deepLinkClockURL
        }
        return AppConstants.deepLinkPayrollURL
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
                        Color(red: 0.043, green: 0.067, blue: 0.094),
                        Color(red: 0.043, green: 0.310, blue: 0.290)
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
                        Image(systemName: "clock.badge.checkmark.fill")
                            .font(.headline)
                            .foregroundStyle(Color(red: 0.176, green: 0.831, blue: 0.749))
                        Spacer()
                        Text(L10n.tr("Pro", locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color(red: 0.059, green: 0.463, blue: 0.431), in: Capsule())
                    }
                    Spacer(minLength: 0)
                    Text(AppConstants.appName)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                    Text(L10n.tr("Unlock Shift & Pay Widgets", locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.76))
                        .lineLimit(2)
                }
            } else if let active = snapshot.activeShift {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Circle()
                            .fill(active.isOnBreak ? Color.orange : Color.green)
                            .frame(width: 8, height: 8)
                        Text(active.isOnBreak ? L10n.tr("On Break", locale: activeLocale) : L10n.tr("Clocked In", locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(active.isOnBreak ? Color.orange : Color(red: 0.176, green: 0.831, blue: 0.749))
                        Spacer()
                    }
                    Spacer(minLength: 0)
                    if active.isOnBreak && !active.activeBreakIsPaid {
                        Text(PayrollFormatting.durationHM(seconds: active.workedSeconds(at: entry.date)))
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                    } else {
                        Text(active.effectiveTimerAnchorDate, style: .timer)
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                    }
                    Text(active.jobTitle)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)
                    Text(PayrollFormatting.currency(snapshot.periodGrossPay, currencyCode: snapshot.currencyCode, locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "banknote.fill")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color(red: 0.176, green: 0.831, blue: 0.749))
                        Spacer()
                        Text(PayrollFormatting.decimalHours(snapshot.periodWorkedHours, locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    Spacer(minLength: 0)
                    Text(PayrollFormatting.currency(snapshot.periodGrossPay, currencyCode: snapshot.currencyCode, locale: activeLocale))
                        .font(.system(.title2, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Text(snapshot.activeJobName ?? AppConstants.appName)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)
                    Text(snapshot.periodLabel)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.7))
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
                        Label(AppConstants.appName, systemImage: "clock.badge.checkmark.fill")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                        Text(L10n.tr("Unlock live shift timers, pay-period totals, and 1-tap Clock & Timesheet shortcuts with ShiftLedger Pro.", locale: activeLocale))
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
                        .background(Color(red: 0.059, green: 0.463, blue: 0.431), in: Capsule())
                }
                .widgetURL(AppConstants.deepLinkPaywallURL)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: snapshot.activeShift != nil ? "clock.fill" : "banknote.fill")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color(red: 0.176, green: 0.831, blue: 0.749))

                        VStack(alignment: .leading, spacing: 2) {
                            if let active = snapshot.activeShift {
                                HStack(spacing: 6) {
                                    Text(active.jobTitle)
                                        .font(.system(.headline, design: .rounded).weight(.bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text("·")
                                        .foregroundStyle(.white.opacity(0.6))
                                    if active.isOnBreak {
                                        Text(L10n.tr("On Break", locale: activeLocale))
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.orange)
                                    } else {
                                        Text(active.effectiveTimerAnchorDate, style: .timer)
                                            .font(.caption.weight(.bold))
                                            .monospacedDigit()
                                            .foregroundStyle(Color(red: 0.176, green: 0.831, blue: 0.749))
                                    }
                                }
                            } else {
                                Text("\(PayrollFormatting.currency(snapshot.periodGrossPay, currencyCode: snapshot.currencyCode, locale: activeLocale)) · \(PayrollFormatting.decimalHours(snapshot.periodWorkedHours, locale: activeLocale))")
                                    .font(.system(.headline, design: .rounded).weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                            }
                            Text(
                                L10n.tr(
                                    "Period OT: %.1fh · %lld shifts",
                                    locale: activeLocale,
                                    arguments: [snapshot.periodOvertimeHours, snapshot.shiftsCountInPeriod]
                                )
                            )
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(1)
                        }
                        Spacer()
                    }

                    HStack(spacing: 8) {
                        quickLinkTile(
                            title: L10n.tr("Time Clock", locale: activeLocale),
                            symbol: "clock.badge.checkmark",
                            url: AppConstants.deepLinkClockURL
                        )
                        quickLinkTile(
                            title: L10n.tr("Timesheets", locale: activeLocale),
                            symbol: "list.bullet.rectangle.portrait",
                            url: AppConstants.deepLinkTimesheetsURL
                        )
                        quickLinkTile(
                            title: L10n.tr("Payroll", locale: activeLocale),
                            symbol: "banknote",
                            url: AppConstants.deepLinkPayrollURL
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
                    Text(String(format: "%.1f", locale: activeLocale, snapshot.periodWorkedHours))
                        .font(.system(.callout, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(L10n.tr("HRS", locale: activeLocale))
                        .font(.caption2.weight(.bold))
                        .minimumScaleFactor(0.7)
                        .opacity(0.8)
                }
            } else {
                Image(systemName: "clock.badge.checkmark.fill")
                    .font(.title3)
            }
        }
        .widgetURL(snapshot.isPro ? AppConstants.deepLinkClockURL : AppConstants.deepLinkPaywallURL)
    }

    private var accessoryRectangularView: some View {
        Group {
            if !snapshot.isPro {
                VStack(alignment: .leading, spacing: 2) {
                    Label(AppConstants.appName, systemImage: "clock.badge.checkmark")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                    Text(L10n.tr("Unlock Pro Widgets", locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .widgetURL(AppConstants.deepLinkPaywallURL)
            } else if let active = snapshot.activeShift {
                VStack(alignment: .leading, spacing: 2) {
                    Label(active.jobTitle, systemImage: "play.circle.fill")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                    if active.isOnBreak {
                        Text(L10n.tr("On Break", locale: activeLocale))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(active.effectiveTimerAnchorDate, style: .timer)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .widgetURL(AppConstants.deepLinkClockURL)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Label(snapshot.activeJobName ?? AppConstants.appName, systemImage: "banknote")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                    Text("\(PayrollFormatting.decimalHours(snapshot.periodWorkedHours, locale: activeLocale)) · \(PayrollFormatting.currency(snapshot.periodGrossPay, currencyCode: snapshot.currencyCode, locale: activeLocale))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .widgetURL(AppConstants.deepLinkPayrollURL)
            }
        }
    }
}
