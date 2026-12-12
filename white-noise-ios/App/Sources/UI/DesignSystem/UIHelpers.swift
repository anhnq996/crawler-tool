import SafariServices
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

@MainActor
public enum HDSyncService {
    private static var pendingSyncTask: Task<Void, Never>?

    public static func syncAll(
        engine: SleepAudioEngine,
        isPro: Bool,
        modelContext: ModelContext?
    ) {
        pendingSyncTask?.cancel()

        let mixDescriptor = FetchDescriptor<SavedSoundMix>(
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        let mixes = (try? modelContext?.fetch(mixDescriptor)) ?? []

        let sessionDescriptor = FetchDescriptor<SleepTimerSession>(
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        let sessions = (try? modelContext?.fetch(sessionDescriptor)) ?? []

        let weekCutoff = Date().addingTimeInterval(-7.0 * 86_400.0)
        let weekMinutes = sessions
            .filter { $0.startedAt >= weekCutoff }
            .reduce(0.0) { partial, session in
                partial + (session.actualDurationSeconds / 60.0)
            }

        let sortedPresets = mixes.sorted { lhs, rhs in
            if lhs.isFavorite != rhs.isFavorite {
                return lhs.isFavorite && !rhs.isFavorite
            }
            return lhs.createdAt > rhs.createdAt
        }
        let quickPresets = sortedPresets.prefix(3).map { $0.toWidgetSummary() }

        let activeLayerSummaries = engine.layers
            .filter { !$0.isMuted }
            .map { WidgetSoundLayerSummary(soundType: $0.soundType, volume: $0.volume) }

        let snapshot = WidgetSnapshot(
            isPlaying: engine.isPlaying,
            activeMixTitle: engine.activeMixTitle,
            activeLayers: activeLayerSummaries,
            timerRemainingSeconds: engine.timerRemainingSeconds,
            timerTotalSeconds: engine.timerTotalSeconds,
            timerEndDate: engine.timerEndDate,
            quickPresets: quickPresets,
            savedMixCount: mixes.count,
            totalSleepMinutesThisWeek: weekMinutes,
            isPro: isPro,
            updatedAt: Date()
        )

        pendingSyncTask = Task { @MainActor in
            guard !Task.isCancelled else { return }
            WidgetSnapshotStore.save(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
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
            if popover.sourceView == nil,
               let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let rootView = windowScene.windows.first(where: \.isKeyWindow)?.rootViewController?.view {
                popover.sourceView = rootView
                popover.sourceRect = CGRect(x: rootView.bounds.midX, y: rootView.bounds.midY, width: 0, height: 0)
            }
        }
        return controller
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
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

public enum SleepTimeFormatting {
    public static func countdownString(seconds: TimeInterval?) -> String {
        guard let seconds else {
            return "∞"
        }
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    public static func fadeDurationLabel(seconds: TimeInterval, locale: Locale) -> String {
        let rounded = max(0, Int(seconds.rounded()))
        if rounded == 0 {
            return L10n.tr("Instant", locale: locale)
        }
        return L10n.tr("%lld s", locale: locale, arguments: [Int64(rounded)])
    }
}

public struct PressScaleButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

public struct ProBadgePill: View {
    @Environment(\.locale) private var locale

    public init() {}

    public var body: some View {
        Text(L10n.tr("Pro", locale: locale))
            .font(AppTypography.badge)
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(ThemeColors.brandPrimary, in: Capsule())
    }
}

public struct LocalAudioPrivacySheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(L10n.tr("100% Offline Hybrid Audio", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("StillHum combines 12 real-time AVAudioSourceNode DSP generators with 38 bundled CC0/Public Domain field recordings stored directly inside the app. Zero audio tracks are streamed from the internet, and zero network checks are made for playback.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Zero Ads & Zero Trackers", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("StillHum contains zero advertising SDKs, zero analytics trackers, and zero pop-up ads that could wake you up at night.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("Local Data Control", locale: locale))
                        .font(AppTypography.sectionHeader)
                    Text(L10n.tr("Your custom mixes and sleep timer sessions live strictly in local SwiftData storage and can be exported or restored anytime as portable JSON.", locale: locale))
                        .font(AppTypography.body)
                        .foregroundStyle(ThemeColors.textSecondary)

                    Text(L10n.tr("In-App Purchases & RevenueCat", locale: locale))
                        .font(AppTypography.sectionHeader)
                        .padding(.top, 8)
                    Text(L10n.tr("To verify your StillHum Pro entitlement (Pay-Once Lifetime or Annual) and support Restore Purchases across your devices, StillHum uses Apple StoreKit and RevenueCat. RevenueCat processes anonymous App Store purchase receipts (Purchase History) solely for App Functionality. This data is not linked to your personal identity and is never used for advertising or cross-app tracking.", locale: locale))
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
