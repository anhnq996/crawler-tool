import SafariServices
import SwiftUI
import UIKit
import WidgetKit

@MainActor
public enum VaultSyncService {
    private static var pendingSyncTask: Task<Void, Never>?

    /// Syncs ONLY non-sensitive lock and backup check status to WidgetKit.
    /// NEVER writes thumbnails, private item counts, album names, or decoy status.
    public static func syncWidgetStatus(
        preferences: AppPreferences,
        authService: VaultAuthService,
        isPro: Bool
    ) {
        pendingSyncTask?.cancel()

        let snapshot = WidgetSnapshot(
            isPro: isPro,
            isVaultLocked: !authService.isUnlocked,
            isPinConfigured: authService.isPinConfigured,
            privacyCurtainEnabled: preferences.privacyCurtainEnabled,
            lastBackupDate: preferences.lastBackupDate,
            updatedAt: Date()
        )

        pendingSyncTask = Task { @MainActor in
            guard !Task.isCancelled else { return }
            WidgetSnapshotStore.save(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}

/// Completely opaque Privacy Curtain that covers the entire screen (including presented sheets)
/// on `scenePhase != .active` so iOS App Switcher never captures a blurred or visible vault snapshot.
public struct PrivacyCurtainView: View {
    @Environment(\.locale) private var locale

    public init() {}

    public var body: some View {
        ZStack {
            ThemeColors.curtainSurface
                .ignoresSafeArea()

            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(ThemeColors.brandPrimary.opacity(0.18))
                        .frame(width: 96, height: 96)
                    Image(systemName: "lock.shield.fill")
                        .font(.largeTitle.weight(.semibold))
                        .imageScale(.large)
                        .foregroundStyle(ThemeColors.brandAccent)
                        .accessibilityHidden(true)
                }

                Text(AppConstants.appName)
                    .font(AppTypography.screenTitle)
                    .foregroundStyle(.white)

                Text(L10n.tr("Vault Shielded", locale: locale))
                    .font(AppTypography.caption)
                    .foregroundStyle(Color.white.opacity(0.72))
            }
        }
    }
}

@MainActor
public final class PrivacyCurtainWindowController {
    public static let shared = PrivacyCurtainWindowController()

    private var curtainWindow: UIWindow?

    private init() {}

    public func setVisible(_ visible: Bool, locale: Locale) {
        if visible {
            show(locale: locale)
        } else {
            hide()
        }
    }

    public func show(locale: Locale) {
        if let existing = curtainWindow {
            existing.isHidden = false
            return
        }

        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let targetScene = scenes.first(where: { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive })
            ?? scenes.first
        guard let windowScene = targetScene else { return }

        let window = UIWindow(windowScene: windowScene)
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.alert.rawValue + 10)
        window.backgroundColor = ThemeColors.curtainUIColor
        let host = UIHostingController(
            rootView: PrivacyCurtainView()
                .environment(\.locale, locale)
        )
        host.view.backgroundColor = ThemeColors.curtainUIColor
        window.rootViewController = host
        window.isHidden = false
        curtainWindow = window
    }

    public func hide() {
        guard let curtainWindow else { return }
        curtainWindow.isHidden = true
        curtainWindow.rootViewController = nil
        self.curtainWindow = nil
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

public enum VaultFormatting {
    public static func formattedByteCount(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(0, bytes))
    }

    public static func formattedDuration(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
