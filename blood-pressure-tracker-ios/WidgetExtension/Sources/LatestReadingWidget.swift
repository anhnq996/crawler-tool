import SwiftUI
import UIKit
import WidgetKit

// MARK: - Timeline Entry & Provider

struct PulseLogTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct PulseLogTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> PulseLogTimelineEntry {
        PulseLogTimelineEntry(
            date: Date(),
            snapshot: .placeholder(locale: L10n.activeLocale)
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (PulseLogTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load()
        let snapshot = (context.isPreview && loaded.latestReading == nil)
            ? .placeholder(locale: L10n.activeLocale)
            : loaded
        completion(PulseLogTimelineEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PulseLogTimelineEntry>) -> Void) {
        let snapshot = WidgetSnapshotStore.load()
        let now = Date()
        let entry = PulseLogTimelineEntry(date: now, snapshot: snapshot)
        let nextRefresh = Calendar.current.date(byAdding: .hour, value: 1, to: now)
            ?? now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

// MARK: - Widget Definition

struct LatestReadingWidget: Widget {
    let kind: String = "PulseLogLatestReadingWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PulseLogTimelineProvider()) { entry in
            LatestReadingWidgetEntryView(entry: entry)
        }
        .configurationDisplayName(L10n.tr("Latest BP", locale: L10n.activeLocale))
        .description(L10n.tr("Track your latest blood pressure reading and 7-day average at a glance.", locale: L10n.activeLocale))
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryRectangular,
            .accessoryCircular
        ])
    }
}

// MARK: - Entry View Router

struct LatestReadingWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PulseLogTimelineEntry

    private var snapshot: WidgetSnapshot { entry.snapshot }
    private var activeLocale: Locale { L10n.activeLocale }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallWidgetView
            case .systemMedium:
                mediumWidgetView
            case .accessoryRectangular:
                accessoryRectangularView
            case .accessoryCircular:
                accessoryCircularView
            default:
                smallWidgetView
            }
        }
        .widgetURL(AppConstants.deepLinkLogURL)
        .environment(\.locale, activeLocale)
        .containerBackground(for: .widget) {
            widgetBackground
        }
    }

    @ViewBuilder
    private var widgetBackground: some View {
        switch family {
        case .accessoryRectangular, .accessoryCircular:
            Color.clear
        default:
            LinearGradient(
                colors: [WidgetPalette.bgElevated, WidgetPalette.bgPrimary],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    // MARK: - System Small

    private var smallWidgetView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: "heart.text.square.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(WidgetPalette.brandPrimary)
                Text(snapshot.profileName.isEmpty ? AppConstants.appDisplayName : snapshot.profileName)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(WidgetPalette.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 2)
            }

            if let latest = snapshot.latestReading {
                Spacer(minLength: 2)

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(latest.formattedReading)
                        .font(.system(.title, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(WidgetPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Text(L10n.tr("mmHg", locale: activeLocale))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WidgetPalette.textSecondary)
                }

                WidgetCategoryPill(category: latest.category, locale: activeLocale)

                Spacer(minLength: 2)

                HStack(spacing: 6) {
                    if let pulse = latest.pulse {
                        HStack(spacing: 2) {
                            Image(systemName: "heart.fill")
                                .font(.caption2)
                                .foregroundStyle(WidgetPalette.pulseRose)
                            Text("\(pulse)")
                                .font(.caption2.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(WidgetPalette.textSecondary)
                        }
                    }

                    Spacer(minLength: 2)

                    if let avg7 = snapshot.sevenDayAverageText {
                        Text("\(L10n.tr("7d avg", locale: activeLocale)) \(avg7)")
                            .font(.caption2.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(WidgetPalette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    } else {
                        Text(BPFormatting.formatRelativeDate(latest.measuredAt, relativeTo: entry.date, locale: activeLocale))
                            .font(.caption2)
                            .foregroundStyle(WidgetPalette.textSecondary)
                            .lineLimit(1)
                    }
                }
            } else {
                Spacer()
                Text(L10n.tr("No Readings Yet", locale: activeLocale))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WidgetPalette.textPrimary)
                    .lineLimit(2)
                Text(L10n.tr("Tap to log", locale: activeLocale))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(WidgetPalette.brandPrimary)
                Spacer()
            }
        }
    }

    // MARK: - System Medium

    private var mediumWidgetView: some View {
        HStack(spacing: 14) {
            // Left: Latest Reading Hero
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "heart.text.square.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(WidgetPalette.brandPrimary)
                    Text(AppConstants.appDisplayName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WidgetPalette.textSecondary)
                    Text("· \(snapshot.profileName)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WidgetPalette.textSecondary)
                        .lineLimit(1)
                }

                if let latest = snapshot.latestReading {
                    Spacer(minLength: 2)

                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(latest.formattedReading)
                            .font(.system(.title, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(WidgetPalette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                        Text(L10n.tr("mmHg", locale: activeLocale))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(WidgetPalette.textSecondary)
                    }

                    WidgetCategoryPill(category: latest.category, locale: activeLocale)

                    Spacer(minLength: 2)

                    HStack(spacing: 8) {
                        if let pulse = latest.pulse {
                            HStack(spacing: 3) {
                                Image(systemName: "heart.fill")
                                    .font(.caption2)
                                    .foregroundStyle(WidgetPalette.pulseRose)
                                Text(BPFormatting.formatPulse(pulse, locale: activeLocale))
                                    .font(.caption2.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(WidgetPalette.textSecondary)
                            }
                        }

                        Text(BPFormatting.formatRelativeDate(latest.measuredAt, relativeTo: entry.date, locale: activeLocale))
                            .font(.caption2)
                            .foregroundStyle(WidgetPalette.textSecondary)
                            .lineLimit(1)
                    }
                } else {
                    Spacer()
                    Text(L10n.tr("No Readings Yet", locale: activeLocale))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(WidgetPalette.textPrimary)
                    Text(L10n.tr("Tap to log", locale: activeLocale))
                        .font(.caption)
                        .foregroundStyle(WidgetPalette.brandPrimary)
                    Spacer()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Divider()

            // Right: 7-Day Average + Quick Log Action
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("7d avg", locale: activeLocale))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WidgetPalette.textSecondary)

                    if let avgText = snapshot.sevenDayAverageText {
                        Text(avgText)
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(WidgetPalette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        if let cat = snapshot.sevenDayCategory {
                            Text(L10n.tr(cat.localizedShortTitleKey, locale: activeLocale))
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(WidgetPalette.foreground(for: cat))
                                .lineLimit(1)
                        }
                    } else {
                        Text("—")
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .foregroundStyle(WidgetPalette.textSecondary)
                    }
                }

                Spacer(minLength: 2)

                Link(destination: AppConstants.deepLinkLogURL) {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle.fill")
                            .font(.caption2.weight(.bold))
                        Text(L10n.tr("Quick Log", locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(WidgetPalette.brandPrimary)
                    )
                }
            }
            .frame(width: 112, alignment: .leading)
        }
    }

    // MARK: - Lock Screen Accessories

    private var accessoryRectangularView: some View {
        Group {
            if let latest = snapshot.latestReading {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Image(systemName: latest.category.sfSymbol)
                            .font(.caption2)
                        Text(L10n.tr(latest.category.localizedShortTitleKey, locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .lineLimit(1)
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(latest.formattedReading)
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .monospacedDigit()
                        if let pulse = latest.pulse {
                            Text("· \(pulse)")
                                .font(.caption2.weight(.semibold))
                                .monospacedDigit()
                        }
                    }

                    Text(BPFormatting.formatRelativeDate(latest.measuredAt, relativeTo: entry.date, locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Label(AppConstants.appDisplayName, systemImage: "heart.text.square.fill")
                        .font(.caption.weight(.bold))
                    Text(L10n.tr("Tap to log", locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var accessoryCircularView: some View {
        ZStack {
            AccessoryWidgetBackground()
            if let latest = snapshot.latestReading {
                VStack(spacing: 0) {
                    Text("\(latest.systolic)")
                        .font(.system(.callout, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Rectangle()
                        .frame(width: 24, height: 1)
                        .opacity(0.45)
                    Text("\(latest.diastolic)")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            } else {
                Image(systemName: "heart.text.square.fill")
                    .font(.title3)
            }
        }
    }
}

// MARK: - Self-Contained Widget Subcomponents & Palette

private struct WidgetCategoryPill: View {
    let category: BPCategory
    let locale: Locale

    var body: some View {
        HStack(spacing: 4) {
            if UIImage(systemName: category.sfSymbol) != nil {
                Image(systemName: category.sfSymbol)
                    .font(.caption2.weight(.bold))
            }
            Text(L10n.tr(category.localizedShortTitleKey, locale: locale))
                .font(.caption2.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(WidgetPalette.foreground(for: category))
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            Capsule(style: .continuous)
                .fill(WidgetPalette.foreground(for: category).opacity(0.16))
        )
    }
}

private enum WidgetPalette {
    private static func dynamicColor(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let isHighContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
            let base = isDark ? dark : light
            guard isHighContrast else { return base }
            var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            if base.getHue(&h, saturation: &s, brightness: &b, alpha: &a) {
                let adjustedBrightness = isDark ? min(1.0, b * 1.12) : max(0.0, b * 0.85)
                return UIColor(hue: h, saturation: min(1.0, s * 1.08), brightness: adjustedBrightness, alpha: max(a, isDark ? 0.92 : a))
            }
            return base
        })
    }

    static let bgPrimary = dynamicColor(
        light: UIColor(red: 0.961, green: 0.969, blue: 0.980, alpha: 1),
        dark: UIColor(red: 0.043, green: 0.059, blue: 0.090, alpha: 1)
    )
    static let bgElevated = dynamicColor(
        light: .white,
        dark: UIColor(red: 0.082, green: 0.106, blue: 0.149, alpha: 1)
    )
    static let textPrimary = dynamicColor(
        light: UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1),
        dark: UIColor(red: 0.973, green: 0.980, blue: 0.988, alpha: 1)
    )
    static let textSecondary = dynamicColor(
        light: UIColor(red: 0.278, green: 0.333, blue: 0.412, alpha: 1),
        dark: UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 1)
    )
    static let brandPrimary = dynamicColor(
        light: UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1),
        dark: UIColor(red: 0.376, green: 0.647, blue: 0.980, alpha: 1)
    )
    static let pulseRose = dynamicColor(
        light: UIColor(red: 0.745, green: 0.071, blue: 0.235, alpha: 1),
        dark: UIColor(red: 0.984, green: 0.443, blue: 0.522, alpha: 1)
    )

    static func foreground(for category: BPCategory) -> Color {
        switch category {
        case .normal:
            return dynamicColor(
                light: UIColor(red: 0.082, green: 0.502, blue: 0.239, alpha: 1),
                dark: UIColor(red: 0.290, green: 0.871, blue: 0.502, alpha: 1)
            )
        case .elevated:
            return dynamicColor(
                light: UIColor(red: 0.631, green: 0.384, blue: 0.027, alpha: 1),
                dark: UIColor(red: 0.980, green: 0.800, blue: 0.082, alpha: 1)
            )
        case .stage1:
            return dynamicColor(
                light: UIColor(red: 0.761, green: 0.255, blue: 0.047, alpha: 1),
                dark: UIColor(red: 0.984, green: 0.573, blue: 0.235, alpha: 1)
            )
        case .stage2:
            return dynamicColor(
                light: UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1),
                dark: UIColor(red: 0.973, green: 0.443, blue: 0.443, alpha: 1)
            )
        case .crisis:
            return dynamicColor(
                light: UIColor(red: 0.600, green: 0.106, blue: 0.106, alpha: 1),
                dark: UIColor(red: 0.937, green: 0.267, blue: 0.267, alpha: 1)
            )
        }
    }
}
