import SafariServices
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

public enum TVSyncService {
    private static var pendingSyncTask: Task<Void, Never>?

    @MainActor
    public static func syncAll(
        preferences: AppPreferences,
        isPro: Bool,
        modelContext: ModelContext?
    ) {
        pendingSyncTask?.cancel()

        // Always fetch fresh devices from ModelContext so mutations never leak stale @Query snapshots.
        let descriptor = FetchDescriptor<TVDevice>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]
        )
        let freshDevices = (try? modelContext?.fetch(descriptor)) ?? []

        let activeDevice: TVDevice?
        if let activeID = preferences.activeDeviceID,
           let matched = freshDevices.first(where: { $0.id == activeID }) {
            activeDevice = matched
        } else if let fav = freshDevices.first(where: \.isFavorite) {
            activeDevice = fav
        } else {
            activeDevice = freshDevices.first
        }

        let snapshot = WidgetSnapshot(
            activeDevice: activeDevice?.toWidgetSummary(),
            savedDeviceCount: freshDevices.count,
            isPro: isPro,
            updatedAt: Date()
        )

        pendingSyncTask = Task {
            WidgetSnapshotStore.save(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        }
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
