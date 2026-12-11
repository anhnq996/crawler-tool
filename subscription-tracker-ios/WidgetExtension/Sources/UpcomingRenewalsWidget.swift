import SwiftUI
import UIKit
import WidgetKit

// MARK: - Timeline Provider

struct SubWardTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct SubWardTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> SubWardTimelineEntry {
        SubWardTimelineEntry(date: Date(), snapshot: .placeholderSample)
    }

    func getSnapshot(in context: Context, completion: @escaping (SubWardTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load()
        let snapshot = context.isPreview && loaded.upcomingItems.isEmpty ? .placeholderSample : loaded
        completion(SubWardTimelineEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SubWardTimelineEntry>) -> Void) {
        let snapshot = WidgetSnapshotStore.load()
        let now = Date()
        let entry = SubWardTimelineEntry(date: now, snapshot: snapshot)
        let nextRefresh = Calendar.current.date(byAdding: .hour, value: 1, to: now) ?? now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

// MARK: - Widget Definition

struct UpcomingRenewalsWidget: Widget {
    let kind: String = "SubWardUpcomingRenewalsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SubWardTimelineProvider()) { entry in
            UpcomingRenewalsWidgetEntryView(entry: entry)
        }
        .configurationDisplayName(L10n.tr("Upcoming Renewals"))
        .description(L10n.tr("Track your monthly recurring total and upcoming free-trial deadlines at a glance."))
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryRectangular,
            .accessoryCircular
        ])
    }
}

// MARK: - Entry View Router

struct UpcomingRenewalsWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SubWardTimelineEntry

    private var snapshot: WidgetSnapshot { entry.snapshot }
    private var activeLocale: Locale { L10n.activeLocale }

    private var defaultDeepLinkURL: URL {
        if !snapshot.isPro {
            return URL(string: "\(AppConstants.urlScheme)://paywall")!
        }
        if let first = snapshot.upcomingItems.first {
            return URL(string: "\(AppConstants.urlScheme)://item/\(first.id.uuidString)")!
        }
        return URL(string: "\(AppConstants.urlScheme)://add")!
    }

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
        .widgetURL(defaultDeepLinkURL)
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
                colors: [
                    WidgetPalette.bgElevated,
                    WidgetPalette.bgPrimary
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    // MARK: - System Small

    private var smallWidgetView: some View {
        Group {
            if !snapshot.isPro {
                lockedProSmallView
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 5) {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(WidgetPalette.brandPrimary)
                            .accessibilityHidden(true)
                        Text(L10n.tr("SubWard", locale: activeLocale))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WidgetPalette.textSecondary)
                        Spacer()
                        if snapshot.trialCount > 0 {
                            Text(L10n.tr("%lldT", locale: activeLocale, arguments: [Int64(snapshot.trialCount)]))
                                .font(.caption2.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(WidgetPalette.urgencyWarning)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(WidgetPalette.urgencyWarning.opacity(0.16)))
                        }
                    }

                    VStack(alignment: .leading, spacing: 1) {
                        Text(snapshot.monthlyTotalFormatted)
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(WidgetPalette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                        Text(L10n.tr("per month · %lld active", locale: activeLocale, arguments: [Int64(snapshot.activeCount)]))
                            .font(.caption2)
                            .foregroundStyle(WidgetPalette.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 2)

                    if let next = snapshot.upcomingItems.first {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 5) {
                                WidgetAvatar(hex: next.brandColorHex, symbol: next.iconSymbol, monogram: next.monogram, size: 20)
                                Text(next.name)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(WidgetPalette.textPrimary)
                                    .lineLimit(1)
                            }
                            HStack {
                                Text(next.amountFormatted)
                                    .font(.caption2.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(WidgetPalette.textSecondary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                WidgetCountdownBadge(item: next, referenceDate: entry.date, locale: activeLocale)
                            }
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(WidgetPalette.bgSubtle)
                        )
                    } else {
                        Text(L10n.tr("No upcoming bills", locale: activeLocale))
                            .font(.caption)
                            .foregroundStyle(WidgetPalette.textSecondary)
                    }
                }
            }
        }
    }

    // MARK: - System Medium

    private var mediumWidgetView: some View {
        Group {
            if !snapshot.isPro {
                lockedProMediumView
            } else {
                HStack(spacing: 14) {
                    // Left Summary Column
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 5) {
                            Image(systemName: "dot.radiowaves.left.and.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(WidgetPalette.brandPrimary)
                                .accessibilityHidden(true)
                            Text(L10n.tr("SubWard Radar", locale: activeLocale))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(WidgetPalette.textSecondary)
                        }

                        Spacer(minLength: 2)

                        Text(snapshot.monthlyTotalFormatted)
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(WidgetPalette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)

                        Text(L10n.tr("Monthly total", locale: activeLocale))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(WidgetPalette.textSecondary)

                        Spacer(minLength: 2)

                        HStack(spacing: 6) {
                            Text(L10n.tr("%lld active", locale: activeLocale, arguments: [Int64(snapshot.activeCount)]))
                                .font(.caption2.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(WidgetPalette.brandPrimary)
                            if snapshot.trialCount > 0 {
                                Text(L10n.tr("· %lld trials", locale: activeLocale, arguments: [Int64(snapshot.trialCount)]))
                                    .font(.caption2.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(WidgetPalette.urgencyWarning)
                            }
                        }
                    }
                    .frame(maxWidth: 125, alignment: .leading)

                    Divider()

                    // Right Upcoming 3 List
                    VStack(alignment: .leading, spacing: 7) {
                        if snapshot.upcomingItems.isEmpty {
                            Spacer()
                            Text(L10n.tr("All clear! Tap to add a subscription.", locale: activeLocale))
                                .font(.caption)
                                .foregroundStyle(WidgetPalette.textSecondary)
                            Spacer()
                        } else {
                            ForEach(snapshot.upcomingItems.prefix(3)) { item in
                                Link(destination: URL(string: "\(AppConstants.urlScheme)://item/\(item.id.uuidString)")!) {
                                    HStack(spacing: 8) {
                                        WidgetAvatar(hex: item.brandColorHex, symbol: item.iconSymbol, monogram: item.monogram, size: 26)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(item.name)
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(WidgetPalette.textPrimary)
                                                .lineLimit(1)
                                            Text(item.amountFormatted)
                                                .font(.caption2)
                                                .monospacedDigit()
                                                .foregroundStyle(WidgetPalette.textSecondary)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 4)
                                        WidgetCountdownBadge(item: item, referenceDate: entry.date, locale: activeLocale)
                                    }
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    // MARK: - Lock Screen Accessories

    private var accessoryRectangularView: some View {
        Group {
            if !snapshot.isPro {
                VStack(alignment: .leading, spacing: 2) {
                    Label(L10n.tr("SubWard Pro", locale: activeLocale), systemImage: "crown.fill")
                        .font(.caption.weight(.bold))
                    Text(L10n.tr("Tap to unlock live widgets", locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else if let next = snapshot.upcomingItems.first {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Image(systemName: next.isTrial ? "clock.badge.exclamationmark" : "calendar")
                            .font(.caption2)
                            .accessibilityHidden(true)
                        Text(next.name)
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                    }
                    HStack {
                        Text(next.amountFormatted)
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                        Spacer()
                        Text(countdownShortLabel(for: next))
                            .font(.caption2.weight(.bold))
                            .monospacedDigit()
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr("SubWard", locale: activeLocale))
                        .font(.caption.weight(.bold))
                    Text(L10n.tr("%@/mo", locale: activeLocale, arguments: [snapshot.monthlyTotalFormatted]))
                        .font(.caption2)
                        .monospacedDigit()
                }
            }
        }
    }

    private var accessoryCircularView: some View {
        Group {
            if !snapshot.isPro {
                ZStack {
                    AccessoryWidgetBackground()
                    Image(systemName: "crown.fill")
                        .font(.title3)
                        .accessibilityHidden(true)
                }
            } else if let next = snapshot.upcomingItems.first {
                let liveHours = liveHoursRemaining(for: next)
                let liveDays = max(0, liveDaysRemaining(for: next))
                let progress = max(0.08, min(1.0, 1.0 - (Double(liveDays) / 14.0)))
                Gauge(value: progress) {
                    Text(L10n.tr(next.isTrial ? "TRIAL" : "BILL", locale: activeLocale))
                        .font(.caption2.weight(.bold))
                        .minimumScaleFactor(0.75)
                } currentValueLabel: {
                    Text(
                        liveHours < 24
                            ? L10n.tr("%lldh", locale: activeLocale, arguments: [Int64(max(0, liveHours))])
                            : L10n.tr("%lldd", locale: activeLocale, arguments: [Int64(liveDays)])
                    )
                        .font(.system(.caption, design: .rounded).weight(.bold))
                        .monospacedDigit()
                }
                .gaugeStyle(.accessoryCircular)
            } else {
                ZStack {
                    AccessoryWidgetBackground()
                    Image(systemName: "checkmark")
                        .font(.headline)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    // MARK: - Tasteful Pro-Locked Previews

    private var lockedProSmallView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "crown.fill")
                    .foregroundStyle(WidgetPalette.proGold)
                    .accessibilityHidden(true)
                Spacer()
                Text(L10n.tr("PRO", locale: activeLocale))
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(WidgetPalette.proGold)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(WidgetPalette.proGold.opacity(0.18)))
            }

            Spacer()

            Text(L10n.tr("Live Renewal Radar", locale: activeLocale))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(WidgetPalette.textPrimary)
                .lineLimit(2)

            Text(L10n.tr("Tap to unlock Home & Lock Screen widgets", locale: activeLocale))
                .font(.caption2)
                .foregroundStyle(WidgetPalette.textSecondary)
                .lineLimit(2)
        }
    }

    private var lockedProMediumView: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(WidgetPalette.proGold.opacity(0.16))
                    .frame(width: 52, height: 52)
                Image(systemName: "crown.fill")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(WidgetPalette.proGold)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.tr("SubWard Pro Widgets", locale: activeLocale))
                    .font(.headline.weight(.bold))
                    .foregroundStyle(WidgetPalette.textPrimary)
                Text(L10n.tr("See your monthly spend and free-trial countdowns live on your Home & Lock Screen. Pay once, own forever.", locale: activeLocale))
                    .font(.caption)
                    .foregroundStyle(WidgetPalette.textSecondary)
                    .lineLimit(3)
            }
            Spacer(minLength: 0)
        }
    }

    private func liveHoursRemaining(for item: WidgetUpcomingItem) -> Int {
        Int(ceil(item.deadlineDate.timeIntervalSince(entry.date) / 3600.0))
    }

    private func liveDaysRemaining(for item: WidgetUpcomingItem) -> Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: entry.date)
        let end = cal.startOfDay(for: item.deadlineDate)
        return cal.dateComponents([.day], from: start, to: end).day ?? 0
    }

    private func countdownShortLabel(for item: WidgetUpcomingItem) -> String {
        let hours = liveHoursRemaining(for: item)
        let days = liveDaysRemaining(for: item)
        if hours <= 0 {
            return L10n.tr("Today", locale: activeLocale)
        } else if hours < 24 {
            return L10n.tr("%lldh", locale: activeLocale, arguments: [Int64(hours)])
        } else {
            return L10n.tr("%lldd", locale: activeLocale, arguments: [Int64(max(1, days))])
        }
    }
}

// MARK: - Widget Subcomponents & Self-Contained Palette

private struct WidgetAvatar: View {
    let hex: String
    let symbol: String
    let monogram: String
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: max(6, size * 0.28), style: .continuous)
                .fill(WidgetPalette.color(hex: hex))
            if !symbol.isEmpty, UIImage(systemName: symbol) != nil {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.45, weight: .semibold))
                    .foregroundStyle(.white)
            } else {
                Text(monogram.prefix(2).uppercased())
                    .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
    }
}

private struct WidgetCountdownBadge: View {
    let item: WidgetUpcomingItem
    let referenceDate: Date
    let locale: Locale

    private var liveHours: Int {
        Int(ceil(item.deadlineDate.timeIntervalSince(referenceDate) / 3600.0))
    }

    private var liveDays: Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: referenceDate)
        let end = cal.startOfDay(for: item.deadlineDate)
        return cal.dateComponents([.day], from: start, to: end).day ?? 0
    }

    private var tint: Color {
        if liveHours <= 24 {
            return WidgetPalette.urgencyCritical
        } else if liveDays <= 3 {
            return WidgetPalette.urgencyWarning
        } else if liveDays <= 7 {
            return WidgetPalette.urgencyUpcoming
        } else {
            return WidgetPalette.urgencySafe
        }
    }

    private var text: String {
        if liveHours <= 0 {
            return L10n.tr("Today", locale: locale)
        } else if liveHours < 24 {
            return L10n.tr("%lldh", locale: locale, arguments: [Int64(liveHours)])
        } else {
            return L10n.tr("%lldd", locale: locale, arguments: [Int64(max(1, liveDays))])
        }
    }

    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 2.5)
            .background(Capsule().fill(tint.opacity(0.15)))
    }
}

private enum WidgetPalette {
    static let bgPrimary = Color(UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return highContrast ? .black : UIColor(red: 0.043, green: 0.055, blue: 0.078, alpha: 1)
        }
        return highContrast ? .systemGroupedBackground : UIColor(red: 0.965, green: 0.973, blue: 0.984, alpha: 1)
    })
    static let bgElevated = Color(UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return highContrast ? UIColor(red: 0.098, green: 0.118, blue: 0.161, alpha: 1) : UIColor(red: 0.082, green: 0.098, blue: 0.133, alpha: 1)
        }
        return .white
    })
    static let bgSubtle = Color(UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return highContrast ? UIColor(red: 0.157, green: 0.188, blue: 0.251, alpha: 1) : UIColor(red: 0.118, green: 0.141, blue: 0.188, alpha: 1)
        }
        return highContrast ? UIColor(red: 0.875, green: 0.894, blue: 0.933, alpha: 1) : UIColor(red: 0.925, green: 0.937, blue: 0.961, alpha: 1)
    })
    static let textPrimary = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.973, green: 0.980, blue: 0.988, alpha: 1) : UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1)
    })
    static let textSecondary = Color(UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return highContrast ? UIColor(red: 0.796, green: 0.835, blue: 0.882, alpha: 1) : UIColor(red: 0.580, green: 0.639, blue: 0.722, alpha: 1)
        }
        return highContrast ? UIColor(red: 0.118, green: 0.161, blue: 0.231, alpha: 1) : UIColor(red: 0.278, green: 0.333, blue: 0.412, alpha: 1)
    })
    static let brandPrimary = Color(UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return highContrast ? UIColor(red: 0.529, green: 0.745, blue: 1.0, alpha: 1) : UIColor(red: 0.376, green: 0.647, blue: 0.980, alpha: 1)
        }
        return highContrast ? UIColor(red: 0.075, green: 0.220, blue: 0.706, alpha: 1) : UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1)
    })
    static let urgencyCritical = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.973, green: 0.443, blue: 0.443, alpha: 1) : UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1)
    })
    static let urgencyWarning = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.984, green: 0.749, blue: 0.141, alpha: 1) : UIColor(red: 0.851, green: 0.467, blue: 0.024, alpha: 1)
    })
    static let urgencyUpcoming = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.220, green: 0.741, blue: 0.973, alpha: 1) : UIColor(red: 0.008, green: 0.518, blue: 0.780, alpha: 1)
    })
    static let urgencySafe = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.204, green: 0.827, blue: 0.600, alpha: 1) : UIColor(red: 0.020, green: 0.588, blue: 0.412, alpha: 1)
    })
    static let proGold = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1) : UIColor(red: 0.706, green: 0.325, blue: 0.035, alpha: 1)
    })

    static func color(hex: String) -> Color {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }
}

private extension WidgetSnapshot {
    static var placeholderSample: WidgetSnapshot {
        WidgetSnapshot(
            updatedAt: Date(),
            isPro: true,
            baseCurrencyCode: "USD",
            monthlyTotalFormatted: "$48.97",
            yearlyTotalFormatted: "$587.64",
            activeCount: 4,
            trialCount: 1,
            upcomingItems: [
                WidgetUpcomingItem(
                    id: UUID(),
                    name: "ChatGPT Plus",
                    amountFormatted: "$20.00",
                    brandColorHex: "#10A37F",
                    iconSymbol: "sparkles",
                    monogram: "CG",
                    isTrial: true,
                    deadlineDate: Date().addingTimeInterval(18 * 3600),
                    daysRemaining: 0,
                    hoursRemaining: 18,
                    urgencyRaw: "critical"
                ),
                WidgetUpcomingItem(
                    id: UUID(),
                    name: "Netflix",
                    amountFormatted: "$15.49",
                    brandColorHex: "#E50914",
                    iconSymbol: "tv.fill",
                    monogram: "NF",
                    isTrial: false,
                    deadlineDate: Date().addingTimeInterval(3 * 86400),
                    daysRemaining: 3,
                    hoursRemaining: 72,
                    urgencyRaw: "warning"
                )
            ]
        )
    }
}
