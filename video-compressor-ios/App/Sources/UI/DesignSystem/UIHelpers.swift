import SafariServices
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

public enum VCSyncService {
    @MainActor
    private static var pendingSyncTask: Task<Void, Never>?

    @MainActor
    public static func syncAll(
        preferences: AppPreferences,
        isPro: Bool,
        modelContext: ModelContext?
    ) {
        _ = preferences
        pendingSyncTask?.cancel()

        // Always fetch fresh job records from ModelContext so mutations never leak stale @Query snapshots.
        let descriptor = FetchDescriptor<CompressionJobRecord>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        let freshJobs = (try? modelContext?.fetch(descriptor)) ?? []

        let totalSourceBytes = freshJobs.reduce(Int64(0)) { $0 + $1.sourceBytes }
        let totalOutputBytes = freshJobs.reduce(Int64(0)) { $0 + $1.outputBytes }
        let totalSavedBytes = freshJobs.reduce(Int64(0)) { $0 + $1.savedBytes }
        let averageSavingsPercent = ByteFormatting.savingsPercentage(
            sourceBytes: totalSourceBytes,
            outputBytes: totalOutputBytes
        )

        let snapshot = WidgetSnapshot(
            totalJobsCount: freshJobs.count,
            totalSourceBytes: totalSourceBytes,
            totalOutputBytes: totalOutputBytes,
            totalSavedBytes: totalSavedBytes,
            averageSavingsPercent: averageSavingsPercent,
            lastJob: freshJobs.first?.toWidgetRecentJob(),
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
    public let onComplete: (() -> Void)?

    public init(items: [Any], onComplete: (() -> Void)? = nil) {
        self.items = items
        self.onComplete = onComplete
    }

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, _, _, _ in
            onComplete?()
        }
        return controller
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

public struct StatusPillBadge: View {
    public let text: String
    public let color: Color

    public init(text: String, color: Color) {
        self.text = text
        self.color = color
    }

    public var body: some View {
        Text(text)
            .font(AppTypography.badge)
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.14), in: Capsule())
    }
}
