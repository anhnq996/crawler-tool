import SafariServices
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

public enum WidgetSyncService {
    private static var pendingSyncTask: Task<Void, Never>?

    @MainActor
    public static func syncAll(
        scanner: PhotoLibraryScanner,
        storeManager: CleanerStoreManager,
        modelContext: ModelContext?
    ) {
        pendingSyncTask?.cancel()

        // Always fetch fresh history entries from ModelContext so mutations never leak stale @Query arrays.
        let descriptor = FetchDescriptor<CleaningHistoryEntry>()
        let freshEntries = (try? modelContext?.fetch(descriptor)) ?? []
        let lifetimeReclaimed = freshEntries.reduce(Int64(0)) { $0 + max(0, $1.bytesReclaimed) }

        let breakdown = scanner.storageBreakdown
        let summary = WidgetStorageSummary(
            totalDeviceBytes: breakdown.totalDeviceBytes,
            usedDeviceBytes: breakdown.usedDeviceBytes,
            reclaimableBytes: breakdown.totalReclaimableBytes,
            stagedCount: scanner.stagedCount,
            stagedBytes: scanner.stagedBytes,
            lifetimeReclaimedBytes: lifetimeReclaimed,
            duplicateCount: scanner.count(for: .exactDuplicates),
            similarCount: scanner.count(for: .similarBursts),
            blurryCount: scanner.count(for: .blurryPhotos),
            screenshotCount: scanner.count(for: .screenshots),
            largeVideoCount: scanner.count(for: .largeVideos),
            remainingFreeToday: storeManager.remainingFreeDeletionsToday,
            isPro: storeManager.isPro,
            isDemo: scanner.isDemoMode,
            lastScanDate: scanner.lastScanDate,
            updatedAt: Date()
        )

        WidgetSnapshotStore.save(summary)
        pendingSyncTask = Task {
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
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

public struct AssetThumbnailView: View {
    @Environment(PhotoLibraryScanner.self) private var scanner

    public let item: PhotoAssetItem
    public let targetSize: CGSize
    public let contentMode: ContentMode
    public let fullResolution: Bool

    @State private var image: UIImage? = nil

    public init(
        item: PhotoAssetItem,
        targetSize: CGSize = CGSize(width: 240, height: 240),
        contentMode: ContentMode = .fill,
        fullResolution: Bool = false
    ) {
        self.item = item
        self.targetSize = targetSize
        self.contentMode = contentMode
        self.fullResolution = fullResolution
    }

    public var body: some View {
        ZStack {
            ThemeColors.subtleSurface

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .accessibilityLabel(item.title)
            } else {
                Image(systemName: item.isVideo ? "video.fill" : "photo")
                    .font(.title3)
                    .foregroundStyle(ThemeColors.textSecondary.opacity(0.6))
                    .accessibilityHidden(true)
            }
        }
        .task(id: "\(item.id)-\(fullResolution)") {
            image = nil
            if fullResolution {
                image = await scanner.requestFullImage(for: item)
            } else {
                image = await scanner.requestThumbnail(for: item, targetSize: targetSize)
            }
        }
    }
}
