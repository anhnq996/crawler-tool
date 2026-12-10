import SafariServices
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

@MainActor
public enum DMSyncService {
    private static var pendingSyncTask: Task<Void, Never>?

    public static func syncAll(
        preferences: AppPreferences,
        isPro: Bool,
        modelContext: ModelContext?
    ) {
        pendingSyncTask?.cancel()

        // Always fetch fresh sessions from ModelContext so mutations never leak stale @Query snapshots.
        let descriptor = FetchDescriptor<NoiseSession>(
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        let freshSessions = (try? modelContext?.fetch(descriptor)) ?? []
        let latestSession = freshSessions.first?.toWidgetSummary()

        let calendar = Calendar.current
        let todayDosePercent = freshSessions
            .filter { calendar.isDateInToday($0.startedAt) }
            .reduce(0.0) { partial, session in
                partial + session.dosePercent(for: preferences.dosimeterStandard)
            }

        let engine = AudioMeterEngine.shared
        let hasLiveReading = engine.isRunning && engine.minDB > 0
        let lastMeasuredDB: Double? = hasLiveReading ? engine.currentDB : latestSession?.laeqDB
        let currentZone: NoiseExposureZone = hasLiveReading
            ? engine.currentZone
            : (latestSession?.exposureZone ?? .quiet)

        let snapshot = WidgetSnapshot(
            latestSession: latestSession,
            lastMeasuredDB: lastMeasuredDB,
            currentZone: currentZone,
            activeWeighting: preferences.preferredWeighting,
            savedSessionsCount: freshSessions.count,
            dailyDosePercent: todayDosePercent,
            isPro: isPro,
            updatedAt: Date()
        )

        pendingSyncTask = Task {
            guard !Task.isCancelled else { return }
            WidgetSnapshotStore.save(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}

public struct ShareableFileItem: Identifiable {
    public let id = UUID()
    public let url: URL

    public init(url: URL) {
        self.url = url
    }
}

public struct SafariView: UIViewControllerRepresentable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public static func safeWebURL(_ candidate: URL?) -> URL {
        guard let candidate,
              let scheme = candidate.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = candidate.host,
              !host.isEmpty else {
            return AppConstants.privacyPolicyURL
        }
        return candidate
    }

    public func makeUIViewController(context: Context) -> SFSafariViewController {
        let validURL = Self.safeWebURL(url)
        let controller = SFSafariViewController(url: validURL)
        controller.dismissButtonStyle = .done
        return controller
    }

    public func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

public struct ShareSheet: UIViewControllerRepresentable {
    public let items: [Any]

    public init(items: [Any]) {
        self.items = items
    }

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = controller.popoverPresentationController {
            popover.permittedArrowDirections = []
        }
        return controller
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

public struct NoiseZoneBadge: View {
    @Environment(\.locale) private var locale
    public let zone: NoiseExposureZone
    public var compact: Bool = false

    public init(zone: NoiseExposureZone, compact: Bool = false) {
        self.zone = zone
        self.compact = compact
    }

    public var body: some View {
        let color = ThemeColors.color(for: zone)
        HStack(spacing: 5) {
            Image(systemName: zone.sfSymbol)
                .font(compact ? .caption2.weight(.bold) : .caption.weight(.bold))
            Text(zone.localizedTitle(locale: locale))
                .font(compact ? AppTypography.badge : AppTypography.captionBold)
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, compact ? 8 : 10)
        .padding(.vertical, compact ? 4 : 5)
        .background(color.opacity(0.15), in: Capsule())
    }
}

public struct LocalPrivacySheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("Zero-Server On-Device Processing", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("DecibelLab computes decibels, A/C/Z weighting, FFT octave bands, and NIOSH/OSHA dose 100% locally on your iPhone. Audio buffers exist only briefly in memory and are never written to audio files or uploaded.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Why Microphone Access Is Requested", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("iOS requires explicit microphone permission to sample live ambient sound pressure levels via AVAudioEngine. You can also run Demo Audio Signal anytime without granting microphone access.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Zero Ads & Calibration Disclaimer", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("DecibelLab contains zero advertising SDKs and zero analytics trackers. iPhone microphone measurements are indicative estimates only — not a certified Type 1 or Type 2 sound level meter, an official NIOSH/OSHA occupational safety compliance instrument, or a medical hearing device.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)
                }
                .padding(20)
            }
            .navigationTitle(L10n.tr("Privacy Policy", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Done", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
    }
}

public enum AcousticTimeFormatting {
    public static func timerString(seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    public static func allowableDurationLabel(seconds: TimeInterval, locale: Locale) -> String {
        guard seconds.isFinite else { return L10n.tr("Unlimited", locale: locale) }
        if seconds >= 24.0 * 3600.0 {
            return L10n.tr("24h+", locale: locale)
        }
        if seconds >= 3600.0 {
            let hours = seconds / 3600.0
            return String(format: "%.1fh", hours)
        }
        if seconds >= 60.0 {
            let mins = Int((seconds / 60.0).rounded())
            return L10n.tr("%lld min", locale: locale, arguments: [mins])
        }
        let secs = max(1, Int(seconds.rounded()))
        return L10n.tr("%lld sec", locale: locale, arguments: [secs])
    }
}
