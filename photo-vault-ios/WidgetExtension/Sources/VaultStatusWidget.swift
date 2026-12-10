import SwiftUI
import WidgetKit

public struct VaultStatusTimelineEntry: TimelineEntry {
    public let date: Date
    public let snapshot: WidgetSnapshot
}

public struct VaultStatusTimelineProvider: TimelineProvider {
    public func placeholder(in context: Context) -> VaultStatusTimelineEntry {
        VaultStatusTimelineEntry(date: Date(), snapshot: .placeholder())
    }

    public func getSnapshot(in context: Context, completion: @escaping (VaultStatusTimelineEntry) -> Void) {
        let loaded = WidgetSnapshotStore.load()
        let snapshot: WidgetSnapshot
        if context.isPreview && loaded == nil {
            snapshot = .placeholder()
        } else {
            snapshot = loaded ?? .placeholder()
        }
        completion(VaultStatusTimelineEntry(date: Date(), snapshot: snapshot))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<VaultStatusTimelineEntry>) -> Void) {
        let loaded = WidgetSnapshotStore.load() ?? .empty()
        let now = Date()
        let entry = VaultStatusTimelineEntry(date: now, snapshot: loaded)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

public struct VaultStatusWidget: Widget {
    public let kind = "com.helpfulbench.photovault.vault-status"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: VaultStatusTimelineProvider()) { entry in
            VaultStatusWidgetEntryView(entry: entry)
                .environment(\.locale, L10n.activeLocale)
        }
        .configurationDisplayName(L10n.tr("AegisVault Shield"))
        .description(L10n.tr("Discreetly view vault lock status and last encrypted backup check without exposing private media."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

private struct VaultStatusWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: VaultStatusTimelineEntry

    private var activeLocale: Locale {
        L10n.activeLocale
    }

    private var snapshot: WidgetSnapshot {
        entry.snapshot
    }

    private var lockStatusTitle: String {
        if !snapshot.isPinConfigured {
            return L10n.tr("PIN Not Set", locale: activeLocale)
        }
        return snapshot.isVaultLocked
            ? L10n.tr("Vault Locked", locale: activeLocale)
            : L10n.tr("Vault Active", locale: activeLocale)
    }

    private var lockSymbol: String {
        if !snapshot.isPinConfigured {
            return "exclamationmark.shield.fill"
        }
        return snapshot.isVaultLocked ? "lock.shield.fill" : "checkmark.shield.fill"
    }

    private var lockTint: Color {
        if !snapshot.isPinConfigured {
            return Color(red: 0.961, green: 0.620, blue: 0.043)
        }
        return snapshot.isVaultLocked
            ? Color(red: 0.063, green: 0.725, blue: 0.506)
            : Color(red: 0.055, green: 0.647, blue: 0.914)
    }

    private var backupStatusText: String {
        if let days = snapshot.backupDaysAgo {
            if days == 0 {
                return L10n.tr("Backup Checked: Today", locale: activeLocale)
            }
            return L10n.tr("Backup Checked: %lldd ago", locale: activeLocale, arguments: [days])
        }
        return L10n.tr("Backup Check: Pending", locale: activeLocale)
    }

    private var primaryDeepLink: URL {
        snapshot.isPro ? AppConstants.deepLinkVaultURL : AppConstants.deepLinkPaywallURL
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
                        Color(red: 0.039, green: 0.055, blue: 0.078),
                        Color(red: 0.071, green: 0.102, blue: 0.149)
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
                        Image(systemName: "lock.shield.fill")
                            .font(.headline)
                            .foregroundStyle(Color(red: 0.055, green: 0.647, blue: 0.914))
                        Spacer()
                        Text(L10n.tr("Pro", locale: activeLocale))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color(red: 0.008, green: 0.518, blue: 0.780), in: Capsule())
                    }
                    Spacer(minLength: 0)
                    Text(AppConstants.appName)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                    Text(L10n.tr("Unlock Discreet Widgets", locale: activeLocale))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(2)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: lockSymbol)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(lockTint)
                        Spacer()
                        Text("AES-256")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.65))
                    }

                    Spacer(minLength: 0)

                    Text(lockStatusTitle)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text(backupStatusText)
                        .font(.caption2)
                        .foregroundStyle(
                            snapshot.needsBackupReminder
                                ? Color(red: 0.961, green: 0.620, blue: 0.043)
                                : Color.white.opacity(0.75)
                        )
                        .lineLimit(2)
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
                        Label(AppConstants.appName, systemImage: "lock.shield.fill")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(.white)
                        Text(L10n.tr("Check vault lock status and .aegisvault backup reminders discreetly with AegisVault Pro.", locale: activeLocale))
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
                        .background(Color(red: 0.008, green: 0.518, blue: 0.780), in: Capsule())
                }
                .widgetURL(AppConstants.deepLinkPaywallURL)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: lockSymbol)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(lockTint)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(AppConstants.appName) · \(lockStatusTitle)")
                                .font(.system(.headline, design: .rounded).weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)

                            Text(backupStatusText)
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.74))
                                .lineLimit(1)
                        }
                        Spacer()
                    }

                    HStack(spacing: 8) {
                        quickLinkTile(
                            title: L10n.tr("Open Vault", locale: activeLocale),
                            symbol: "lock.open.fill",
                            url: AppConstants.deepLinkVaultURL
                        )
                        quickLinkTile(
                            title: L10n.tr("Security", locale: activeLocale),
                            symbol: "checkmark.shield.fill",
                            url: AppConstants.deepLinkSecurityURL
                        )
                        quickLinkTile(
                            title: L10n.tr("Backup", locale: activeLocale),
                            symbol: "externaldrive.badge.checkmark",
                            url: AppConstants.deepLinkBackupURL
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
            Image(systemName: snapshot.isPro ? lockSymbol : "lock.shield.fill")
                .font(.title3)
        }
        .widgetURL(primaryDeepLink)
    }

    private var accessoryRectangularView: some View {
        Group {
            if !snapshot.isPro {
                VStack(alignment: .leading, spacing: 2) {
                    Label(AppConstants.appName, systemImage: "lock.shield")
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
                    Label(lockStatusTitle, systemImage: lockSymbol)
                        .font(.caption.weight(.bold))
                        .lineLimit(1)

                    Text(backupStatusText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .widgetURL(AppConstants.deepLinkVaultURL)
            }
        }
    }
}
