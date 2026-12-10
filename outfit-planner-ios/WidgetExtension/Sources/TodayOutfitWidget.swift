import SwiftUI
import UIKit
import WidgetKit

// MARK: - Timeline Entry & Provider

struct TodayOutfitTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct TodayOutfitTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayOutfitTimelineEntry {
        TodayOutfitTimelineEntry(date: Date(), snapshot: .placeholder(locale: L10n.activeLocale))
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayOutfitTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load()
        let snapshot = (context.isPreview && loaded.totalItemsCount == 0 && loaded.todayOutfits.isEmpty)
            ? WidgetSnapshot.placeholder(locale: L10n.activeLocale)
            : loaded
        completion(TodayOutfitTimelineEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayOutfitTimelineEntry>) -> Void) {
        let now = Date()
        let snapshot = WidgetSnapshotStore.load()
        let entry = TodayOutfitTimelineEntry(date: now, snapshot: snapshot)

        // Refresh at the earlier of +2 hours or start of next calendar day so "Today's Outfit" never goes stale
        let cal = Calendar.current
        let nextDay = cal.startOfDay(for: cal.date(byAdding: .day, value: 1, to: now) ?? now.addingTimeInterval(86_400))
        let twoHours = now.addingTimeInterval(2 * 3600)
        let nextRefresh = min(nextDay, twoHours)

        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

// MARK: - Widget Definition

struct TodayOutfitWidget: Widget {
    let kind: String = "ClosetCraftTodayOutfitWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TodayOutfitTimelineProvider()) { entry in
            TodayOutfitWidgetEntryView(entry: entry)
        }
        .configurationDisplayName(L10n.tr("Today's Outfit"))
        .description(L10n.tr("Plan Outfits & Pack Smarter"))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Entry View (Small & Medium)

struct TodayOutfitWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayOutfitTimelineEntry

    private var activeLocale: Locale { L10n.activeLocale }
    private var snapshot: WidgetSnapshot { entry.snapshot }

    private var isSnapshotFromToday: Bool {
        Calendar.current.isDate(snapshot.updatedAt, inSameDayAs: entry.date)
    }

    private var activeTodayOutfits: [WidgetPlannedOutfit] {
        isSnapshotFromToday ? snapshot.todayOutfits : []
    }

    private var primaryOutfit: WidgetPlannedOutfit? {
        activeTodayOutfits.first
    }

    private var deepLinkURL: URL {
        AppConstants.deepLinkTodayURL
    }

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                mediumWidgetView
            default:
                smallWidgetView
            }
        }
        .widgetURL(deepLinkURL)
        .environment(\.locale, activeLocale)
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [WidgetPalette.bgElevated, WidgetPalette.bgPrimary],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    // MARK: - Small Widget

    private var smallWidgetView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: "tshirt.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(WidgetPalette.accentPrimary)
                Text(L10n.tr("Today's Look", locale: activeLocale))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(WidgetPalette.textSecondary)
                    .lineLimit(1)
                Spacer()
                if activeTodayOutfits.count > 1 {
                    Text("\(activeTodayOutfits.count)x")
                        .font(.caption2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(WidgetPalette.accentPrimary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(WidgetPalette.accentTint))
                }
            }

            if let outfit = primaryOutfit {
                Text(outfit.outfitName)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(WidgetPalette.textPrimary)
                    .lineLimit(2)

                Spacer(minLength: 2)

                HStack(spacing: 6) {
                    ForEach(outfit.garments.prefix(3)) { thumb in
                        WidgetGarmentThumbnail(thumb: thumb, size: 36)
                    }
                    Spacer(minLength: 0)
                }

                HStack(spacing: 4) {
                    Text(localizedTimeSlot(outfit.timeSlotRaw))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WidgetPalette.accentPrimary)
                    Spacer()
                    Text(L10n.tr("%lld items", locale: activeLocale, arguments: [Int64(outfit.itemCount)]))
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(WidgetPalette.textSecondary)
                }
            } else {
                Spacer(minLength: 2)

                if let suggested = snapshot.suggestedOutfitName, !suggested.isEmpty {
                    Text(suggested)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(WidgetPalette.textPrimary)
                        .lineLimit(2)
                } else {
                    Text(L10n.tr("No outfit planned yet", locale: activeLocale))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WidgetPalette.textPrimary)
                        .lineLimit(2)
                }

                Text(L10n.tr("Tap to plan today's look", locale: activeLocale))
                    .font(.caption2)
                    .foregroundStyle(WidgetPalette.accentPrimary)
                    .lineLimit(2)

                Spacer(minLength: 2)

                HStack(spacing: 6) {
                    Text(L10n.tr("%lld items", locale: activeLocale, arguments: [Int64(snapshot.totalItemsCount)]))
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(WidgetPalette.textSecondary)
                    if snapshot.laundryItemsCount > 0 {
                        Text("· \(snapshot.laundryItemsCount) \(L10n.tr("Laundry", locale: activeLocale))")
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(WidgetPalette.statusLaundry)
                            .lineLimit(1)
                    }
                }
            }
        }
    }

    // MARK: - Medium Widget

    private var mediumWidgetView: some View {
        HStack(spacing: 14) {
            // Left Editorial Summary Column
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "tshirt.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(WidgetPalette.accentPrimary)
                    Text(AppConstants.appDisplayName)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WidgetPalette.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                if let outfit = primaryOutfit {
                    Text(localizedTimeSlot(outfit.timeSlotRaw))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(WidgetPalette.accentPrimary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(WidgetPalette.accentTint))

                    Text(outfit.outfitName)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(WidgetPalette.textPrimary)
                        .lineLimit(2)
                } else {
                    Text(L10n.tr("Today's Outfit", locale: activeLocale))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(WidgetPalette.accentPrimary)

                    Text(snapshot.suggestedOutfitName ?? L10n.tr("No outfit planned yet", locale: activeLocale))
                        .font(.headline.weight(.bold))
                        .foregroundStyle(WidgetPalette.textPrimary)
                        .lineLimit(2)
                }

                Spacer(minLength: 2)

                HStack(spacing: 6) {
                    Text(L10n.tr("%lld items", locale: activeLocale, arguments: [Int64(snapshot.totalItemsCount)]))
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(WidgetPalette.textSecondary)

                    if snapshot.laundryItemsCount > 0 {
                        Text("· \(snapshot.laundryItemsCount) \(L10n.tr("Laundry", locale: activeLocale))")
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(WidgetPalette.statusLaundry)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: 138, alignment: .leading)

            Divider()

            // Right Garment Lookbook Strip
            VStack(alignment: .leading, spacing: 8) {
                if let outfit = primaryOutfit, !outfit.garments.isEmpty {
                    HStack {
                        Text(L10n.tr("Today's Look", locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(WidgetPalette.textSecondary)
                        Spacer()
                        if activeTodayOutfits.count > 1 {
                            Text("+\(activeTodayOutfits.count - 1)")
                                .font(.caption2.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(WidgetPalette.accentPrimary)
                        }
                    }

                    HStack(spacing: 8) {
                        ForEach(outfit.garments.prefix(3)) { thumb in
                            VStack(spacing: 4) {
                                WidgetGarmentThumbnail(thumb: thumb, size: 48)
                                Text(thumb.name)
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(WidgetPalette.textSecondary)
                                    .lineLimit(1)
                                    .frame(maxWidth: 54)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }

                    Spacer(minLength: 0)
                } else {
                    Spacer()
                    VStack(alignment: .leading, spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.title3)
                            .foregroundStyle(WidgetPalette.accentPrimary)
                        Text(L10n.tr("Tap to plan today's look", locale: activeLocale))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WidgetPalette.textPrimary)
                            .lineLimit(2)
                        Text(L10n.tr("Open ClosetCraft to pick or generate a fresh outfit in seconds.", locale: activeLocale))
                            .font(.caption2)
                            .foregroundStyle(WidgetPalette.textSecondary)
                            .lineLimit(2)
                    }
                    Spacer()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func localizedTimeSlot(_ raw: String) -> String {
        switch raw {
        case "morning": return L10n.tr("Morning", locale: activeLocale)
        case "day": return L10n.tr("Daytime", locale: activeLocale)
        case "evening": return L10n.tr("Evening", locale: activeLocale)
        case "workout": return L10n.tr("Workout", locale: activeLocale)
        case "special": return L10n.tr("Special Event", locale: activeLocale)
        default: return L10n.tr("Daytime", locale: activeLocale)
        }
    }
}

// MARK: - Widget Thumbnail & Self-Contained Warm Editorial Palette

private struct WidgetGarmentThumbnail: View {
    let thumb: WidgetGarmentThumb
    let size: CGFloat

    private var loadedImage: UIImage? {
        guard let filename = thumb.thumbnailFilename,
              let url = WidgetSnapshotStore.sharedImageURL(for: filename) else {
            return nil
        }
        return UIImage(contentsOfFile: url.path)
    }

    private var safeSymbolName: String {
        if !thumb.symbolName.isEmpty, UIImage(systemName: thumb.symbolName) != nil {
            return thumb.symbolName
        }
        return "tshirt.fill"
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: max(8, size * 0.24), style: .continuous)
                .fill(WidgetPalette.bgSubtle)

            if let image = loadedImage {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding(4)
                    .accessibilityLabel(thumb.name)
            } else {
                let swatch = WidgetPalette.color(hex: thumb.colorHex)
                RoundedRectangle(cornerRadius: max(6, size * 0.20), style: .continuous)
                    .fill(swatch)
                    .padding(4)
                Image(systemName: safeSymbolName)
                    .font((size >= 44 ? Font.title3 : Font.subheadline).weight(.semibold))
                    .foregroundStyle(
                        WidgetPalette.isLightHex(thumb.colorHex)
                            ? WidgetPalette.darkSwatchInk
                            : .white
                    )
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: max(8, size * 0.24), style: .continuous))
    }
}

private enum WidgetPalette {
    static let darkSwatchInk = Color(red: 0.169, green: 0.157, blue: 0.145)
    static let bgPrimary = Color(uiColor: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return highContrast ? UIColor.black : UIColor(red: 0.067, green: 0.063, blue: 0.059, alpha: 1)
        }
        return highContrast ? UIColor.systemBackground : UIColor(red: 0.980, green: 0.973, blue: 0.961, alpha: 1)
    })
    static let bgElevated = Color(uiColor: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return highContrast ? UIColor(red: 0.085, green: 0.078, blue: 0.071, alpha: 1) : UIColor(red: 0.110, green: 0.102, blue: 0.094, alpha: 1)
        }
        return .white
    })
    static let bgSubtle = Color(uiColor: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return highContrast ? UIColor(red: 0.192, green: 0.176, blue: 0.161, alpha: 1) : UIColor(red: 0.153, green: 0.141, blue: 0.129, alpha: 1)
        }
        return highContrast ? UIColor(red: 0.894, green: 0.867, blue: 0.835, alpha: 1) : UIColor(red: 0.945, green: 0.925, blue: 0.902, alpha: 1)
    })
    static let textPrimary = Color(uiColor: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return highContrast ? UIColor.white : UIColor(red: 0.969, green: 0.957, blue: 0.937, alpha: 1)
        }
        return highContrast ? UIColor.black : UIColor(red: 0.110, green: 0.098, blue: 0.090, alpha: 1)
    })
    static let textSecondary = Color(uiColor: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return highContrast ? UIColor(red: 0.850, green: 0.830, blue: 0.810, alpha: 1) : UIColor(red: 0.659, green: 0.635, blue: 0.620, alpha: 1)
        }
        return highContrast ? UIColor(red: 0.160, green: 0.145, blue: 0.135, alpha: 1) : UIColor(red: 0.341, green: 0.325, blue: 0.306, alpha: 1)
    })
    static let accentPrimary = Color(uiColor: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return highContrast ? UIColor(red: 0.945, green: 0.643, blue: 0.525, alpha: 1) : UIColor(red: 0.878, green: 0.569, blue: 0.447, alpha: 1)
        }
        return highContrast ? UIColor(red: 0.490, green: 0.220, blue: 0.125, alpha: 1) : UIColor(red: 0.604, green: 0.302, blue: 0.196, alpha: 1)
    })
    static let accentTint = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.290, green: 0.145, blue: 0.094, alpha: 0.55) : UIColor(red: 0.973, green: 0.922, blue: 0.902, alpha: 1) })
    static let statusLaundry = Color(uiColor: UIColor { traits in
        let highContrast = traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1)
        }
        return highContrast ? UIColor(red: 0.550, green: 0.240, blue: 0.020, alpha: 1) : UIColor(red: 0.706, green: 0.325, blue: 0.035, alpha: 1)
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

    static func isLightHex(_ hex: String) -> Bool {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        return (0.299 * r + 0.587 * g + 0.114 * b) > 0.72
    }
}
