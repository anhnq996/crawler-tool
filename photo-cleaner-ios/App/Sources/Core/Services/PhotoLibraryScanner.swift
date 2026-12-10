import Foundation
import Observation
import Photos
import SwiftData
import UIKit

public enum PhotosPermissionState: Equatable, Sendable {
    case notDetermined
    case authorized
    case limited
    case denied
    case restricted

    public var isReadable: Bool {
        self == .authorized || self == .limited
    }

    init(status: PHAuthorizationStatus) {
        switch status {
        case .notDetermined: self = .notDetermined
        case .authorized: self = .authorized
        case .limited: self = .limited
        case .denied: self = .denied
        case .restricted: self = .restricted
        @unknown default: self = .denied
        }
    }
}

public enum ScanPhase: Equatable, Sendable {
    case idle
    case loadingAssets
    case analyzingPhotos
    case clustering
    case completed
    case cancelled
    case permissionDenied
}

public struct SwipeActionRecord: Equatable, Sendable {
    public let assetID: String
    public let wasStaged: Bool
}

public struct CleaningExecutionSummary: Equatable, Sendable {
    public let deletedCount: Int
    public let reclaimedBytes: Int64
    public let isDemo: Bool
}

@MainActor
@Observable
public final class PhotoLibraryScanner {
    public static let shared = PhotoLibraryScanner()

    public var permissionState: PhotosPermissionState
    public var isScanning: Bool = false
    public var isDemoMode: Bool = false
    public var phase: ScanPhase = .idle
    public var progress: Double = 0
    public var scannedCount: Int = 0
    public var totalCount: Int = 0

    public var allAssets: [PhotoAssetItem] = []
    public var exactClusters: [PhotoCluster] = []
    public var similarClusters: [PhotoCluster] = []
    public var blurryPhotos: [PhotoAssetItem] = []
    public var screenshots: [PhotoAssetItem] = []
    public var largeVideos: [PhotoAssetItem] = []

    public var stagedAssetIDs: Set<String> = []
    public var keptSwipeIDs: Set<String> = []
    public var swipeUndoStack: [SwipeActionRecord] = []

    public var storageBreakdown: StorageBreakdown = .empty
    public var lastScanDate: Date? = nil
    public var lastErrorMessage: String? = nil

    private var scanTask: Task<Void, Never>?
    private var activeScanToken = UUID()
    private let thumbnailCache = NSCache<NSString, UIImage>()

    public init() {
        self.permissionState = PhotosPermissionState(
            status: PHPhotoLibrary.authorizationStatus(for: .readWrite)
        )
        self.storageBreakdown = DeviceStorageService.buildBreakdown(
            volume: DeviceStorageService.readVolumeStorage(),
            allScannedItems: [],
            exactClusters: [],
            similarClusters: [],
            blurryItems: [],
            screenshotItems: [],
            largeVideoItems: []
        )
        self.thumbnailCache.countLimit = 140
        self.thumbnailCache.totalCostLimit = 24 * 1024 * 1024
    }

    public func refreshPermissionStatus() {
        permissionState = PhotosPermissionState(
            status: PHPhotoLibrary.authorizationStatus(for: .readWrite)
        )
    }

    public func requestPhotosPermission() async -> PhotosPermissionState {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        let mapped = PhotosPermissionState(status: status)
        permissionState = mapped
        return mapped
    }

    // MARK: - Derived Review Bin & Category Metrics

    public var stagedItems: [PhotoAssetItem] {
        guard !stagedAssetIDs.isEmpty else { return [] }
        return allAssets.filter { stagedAssetIDs.contains($0.id) }
    }

    public var stagedCount: Int {
        stagedAssetIDs.count
    }

    public var stagedBytes: Int64 {
        allAssets
            .filter { stagedAssetIDs.contains($0.id) }
            .reduce(0) { $0 + max(0, $1.fileSizeBytes) }
    }

    public func count(for category: CleanerCategory) -> Int {
        switch category {
        case .exactDuplicates:
            return exactClusters.reduce(0) { $0 + max(0, $1.items.count - 1) }
        case .similarBursts:
            return similarClusters.reduce(0) { $0 + max(0, $1.items.count - 1) }
        case .blurryPhotos:
            return blurryPhotos.count
        case .screenshots:
            return screenshots.count
        case .largeVideos:
            return largeVideos.count
        }
    }

    public func reclaimableBytes(for category: CleanerCategory) -> Int64 {
        switch category {
        case .exactDuplicates:
            return storageBreakdown.reclaimableDuplicateBytes
        case .similarBursts:
            return storageBreakdown.reclaimableSimilarBytes
        case .blurryPhotos:
            return storageBreakdown.reclaimableBlurryBytes
        case .screenshots:
            return storageBreakdown.reclaimableScreenshotBytes
        case .largeVideos:
            return storageBreakdown.reclaimableVideoBytes
        }
    }

    // MARK: - Safe Review Bin Actions (Staging & Rescue Always Free)

    public func isStaged(_ assetID: String) -> Bool {
        stagedAssetIDs.contains(assetID)
    }

    public func toggleStage(assetID: String) {
        if stagedAssetIDs.contains(assetID) {
            stagedAssetIDs.remove(assetID)
        } else {
            stagedAssetIDs.insert(assetID)
            keptSwipeIDs.remove(assetID)
        }
    }

    public func stage(assetIDs: Set<String>) {
        stagedAssetIDs.formUnion(assetIDs)
        keptSwipeIDs.subtract(assetIDs)
    }

    public func rescue(assetID: String) {
        stagedAssetIDs.remove(assetID)
    }

    public func rescueAll() {
        stagedAssetIDs.removeAll()
    }

    public func recordSwipeDecision(assetID: String, stageForDeletion: Bool) {
        if stageForDeletion {
            stagedAssetIDs.insert(assetID)
            keptSwipeIDs.remove(assetID)
        } else {
            stagedAssetIDs.remove(assetID)
            keptSwipeIDs.insert(assetID)
        }
        swipeUndoStack.append(SwipeActionRecord(assetID: assetID, wasStaged: stageForDeletion))
    }

    @discardableResult
    public func undoLastSwipe() -> SwipeActionRecord? {
        guard let last = swipeUndoStack.popLast() else { return nil }
        if last.wasStaged {
            stagedAssetIDs.remove(last.assetID)
        } else {
            keptSwipeIDs.remove(last.assetID)
        }
        return last
    }

    public func resetSwipeDeckDecisions() {
        keptSwipeIDs.removeAll()
        swipeUndoStack.removeAll()
    }

    public func stageKeepBest(cluster: PhotoCluster, protectFavorites: Bool) {
        let toStage = DuplicateClusterEngine.keepBestStageRestIDs(
            in: cluster,
            protectFavorites: protectFavorites
        )
        // Ensure Best Shot is unstaged when user taps "Keep Best"
        if let best = cluster.bestShotID {
            stagedAssetIDs.remove(best)
        }
        stage(assetIDs: toStage)
    }

    public func stageAll(cluster: PhotoCluster) {
        stage(assetIDs: DuplicateClusterEngine.stageAllIDs(in: cluster))
    }

    public func autoMarkAllClusters(category: CleanerCategory, protectFavorites: Bool) -> Int {
        let targetClusters = category == .exactDuplicates ? exactClusters : similarClusters
        var newlyStaged = 0
        for cluster in targetClusters {
            let ids = DuplicateClusterEngine.keepBestStageRestIDs(
                in: cluster,
                protectFavorites: protectFavorites
            )
            for id in ids where !stagedAssetIDs.contains(id) {
                newlyStaged += 1
            }
            if let best = cluster.bestShotID {
                stagedAssetIDs.remove(best)
            }
            stage(assetIDs: ids)
        }
        return newlyStaged
    }

    // MARK: - Chunked Memory-Bounded Scanning

    public func cancelScan() {
        activeScanToken = UUID()
        scanTask?.cancel()
        scanTask = nil
        if isScanning {
            isScanning = false
            phase = .cancelled
        }
    }

    public func exitDemoMode(
        storeManager: CleanerStoreManager,
        modelContext: ModelContext?
    ) {
        activeScanToken = UUID()
        scanTask?.cancel()
        scanTask = nil
        thumbnailCache.removeAllObjects()
        isScanning = false
        isDemoMode = false
        progress = 0
        scannedCount = 0
        totalCount = 0
        allAssets = []
        exactClusters = []
        similarClusters = []
        blurryPhotos = []
        screenshots = []
        largeVideos = []
        stagedAssetIDs = []
        keptSwipeIDs = []
        swipeUndoStack = []
        lastScanDate = nil
        lastErrorMessage = nil

        refreshPermissionStatus()
        phase = permissionState.isReadable ? .idle : .permissionDenied

        storageBreakdown = DeviceStorageService.buildBreakdown(
            volume: DeviceStorageService.readVolumeStorage(),
            allScannedItems: [],
            exactClusters: [],
            similarClusters: [],
            blurryItems: [],
            screenshotItems: [],
            largeVideoItems: []
        )

        WidgetSyncService.syncAll(
            scanner: self,
            storeManager: storeManager,
            modelContext: modelContext
        )
    }

    public func startScan(
        preferences: AppPreferences,
        storeManager: CleanerStoreManager,
        modelContext: ModelContext?,
        forceDemo: Bool = false
    ) {
        scanTask?.cancel()
        lastErrorMessage = nil

        let shouldUseDemo = forceDemo || preferences.useDemoLibrary
        if !shouldUseDemo {
            refreshPermissionStatus()
            if !permissionState.isReadable {
                activeScanToken = UUID()
                isScanning = false
                phase = .permissionDenied
                return
            }
        }

        let scanToken = UUID()
        activeScanToken = scanToken
        thumbnailCache.removeAllObjects()

        let preset = preferences.sensitivityPreset
        isScanning = true
        isDemoMode = shouldUseDemo
        phase = .loadingAssets
        progress = 0
        scannedCount = 0
        totalCount = 0

        scanTask = Task { [weak self] in
            guard let self else { return }
            let startedAt = Date()

            if shouldUseDemo {
                await self.runDemoScan(
                    scanToken: scanToken,
                    preset: preset,
                    startedAt: startedAt,
                    storeManager: storeManager,
                    modelContext: modelContext
                )
            } else {
                await self.runRealPhotosScan(
                    scanToken: scanToken,
                    preset: preset,
                    startedAt: startedAt,
                    storeManager: storeManager,
                    modelContext: modelContext
                )
            }
        }
    }

    private func runDemoScan(
        scanToken: UUID,
        preset: SensitivityPreset,
        startedAt: Date,
        storeManager: CleanerStoreManager,
        modelContext: ModelContext?
    ) async {
        let items = DemoPhotoLibraryProvider.shared.loadDemoAssets(preset: preset)
        guard !Task.isCancelled, activeScanToken == scanToken else { return }
        totalCount = items.count
        phase = .analyzingPhotos

        let steps = max(1, min(items.count, 5))
        for step in 1...steps {
            if Task.isCancelled || activeScanToken != scanToken {
                return
            }
            try? await Task.sleep(for: .milliseconds(75))
            guard !Task.isCancelled, activeScanToken == scanToken else { return }
            scannedCount = Int((Double(step) / Double(steps)) * Double(items.count))
            progress = Double(step) / Double(steps) * 0.85
        }

        await finalizeScanResults(
            scanToken: scanToken,
            items: items,
            preset: preset,
            startedAt: startedAt,
            isDemo: true,
            storeManager: storeManager,
            modelContext: modelContext
        )
    }

    private func runRealPhotosScan(
        scanToken: UUID,
        preset: SensitivityPreset,
        startedAt: Date,
        storeManager: CleanerStoreManager,
        modelContext: ModelContext?
    ) async {
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let fetchResult = PHAsset.fetchAssets(fetchOptions)

        guard !Task.isCancelled, activeScanToken == scanToken else { return }

        let total = fetchResult.count
        totalCount = total
        if total == 0 {
            await finalizeScanResults(
                scanToken: scanToken,
                items: [],
                preset: preset,
                startedAt: startedAt,
                isDemo: false,
                storeManager: storeManager,
                modelContext: modelContext
            )
            return
        }

        phase = .analyzingPhotos
        var localIdentifiers: [String] = []
        localIdentifiers.reserveCapacity(total)
        fetchResult.enumerateObjects { asset, _, _ in
            localIdentifiers.append(asset.localIdentifier)
        }

        var collectedItems: [PhotoAssetItem] = []
        collectedItems.reserveCapacity(total)
        let batchSize = AppConstants.scanBatchSize

        for start in stride(from: 0, to: localIdentifiers.count, by: batchSize) {
            if Task.isCancelled || activeScanToken != scanToken {
                return
            }

            let end = min(localIdentifiers.count, start + batchSize)
            let batchIDs = Array(localIdentifiers[start..<end])

            let batchItems = await Task.detached(priority: .userInitiated) {
                Self.processPhotoBatch(identifiers: batchIDs, preset: preset)
            }.value

            guard !Task.isCancelled, activeScanToken == scanToken else { return }
            collectedItems.append(contentsOf: batchItems)
            scannedCount = end
            progress = Double(end) / Double(total) * 0.88
        }

        await finalizeScanResults(
            scanToken: scanToken,
            items: collectedItems,
            preset: preset,
            startedAt: startedAt,
            isDemo: false,
            storeManager: storeManager,
            modelContext: modelContext
        )
    }

    private nonisolated static func processPhotoBatch(
        identifiers: [String],
        preset: SensitivityPreset
    ) -> [PhotoAssetItem] {
        var results: [PhotoAssetItem] = []
        results.reserveCapacity(identifiers.count)

        let fetch = PHAsset.fetchAssets(withLocalIdentifiers: identifiers, options: nil)
        let manager = PHImageManager.default()
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = true
        requestOptions.deliveryMode = .fastFormat
        requestOptions.resizeMode = .fast
        requestOptions.isNetworkAccessAllowed = false

        let targetSize = CGSize(
            width: CGFloat(AppConstants.thumbnailTargetDimension),
            height: CGFloat(AppConstants.thumbnailTargetDimension)
        )

        fetch.enumerateObjects { asset, _, _ in
            autoreleasepool {
                let isVideo = asset.mediaType == .video
                let isScreenshot = asset.mediaSubtypes.contains(.photoScreenshot)
                let fileSize = estimateByteSize(for: asset)

                var dHash: UInt64 = 0
                var sharpnessScore = 75.0
                var blurVariance = 240.0

                if !isVideo {
                    manager.requestImage(
                        for: asset,
                        targetSize: targetSize,
                        contentMode: .aspectFill,
                        options: requestOptions
                    ) { image, _ in
                        guard let cgImage = image?.cgImage else { return }
                        dHash = PerceptualHashService.computeDHash(cgImage: cgImage)
                        let metrics = BlurDetectorService.analyze(cgImage: cgImage, preset: preset)
                        sharpnessScore = metrics.sharpnessScore
                        blurVariance = metrics.laplacianVariance
                    }
                }

                let resources = PHAssetResource.assetResources(for: asset)
                let filename = resources.first?.originalFilename ?? (isVideo ? "Video.MOV" : "Photo.HEIC")

                let primaryCategory: CleanerCategory
                if isVideo {
                    primaryCategory = .largeVideos
                } else if isScreenshot {
                    primaryCategory = .screenshots
                } else if BlurDetectorService.isBlurry(variance: blurVariance, preset: preset) {
                    primaryCategory = .blurryPhotos
                } else {
                    primaryCategory = .similarBursts
                }

                results.append(
                    PhotoAssetItem(
                        id: asset.localIdentifier,
                        title: filename,
                        creationDate: asset.creationDate ?? Date(),
                        pixelWidth: asset.pixelWidth,
                        pixelHeight: asset.pixelHeight,
                        fileSizeBytes: fileSize,
                        dHash: dHash,
                        sharpnessScore: sharpnessScore,
                        blurVariance: blurVariance,
                        isFavorite: asset.isFavorite,
                        isScreenshot: isScreenshot,
                        isVideo: isVideo,
                        durationSeconds: asset.duration,
                        isDemo: false,
                        demoStyle: nil,
                        demoSeedColorHex: nil,
                        primaryCategory: primaryCategory
                    )
                )
            }
        }

        return results
    }

    private nonisolated static func estimateByteSize(for asset: PHAsset) -> Int64 {
        let resources = PHAssetResource.assetResources(for: asset)
        var total: Int64 = 0
        for resource in resources {
            if let size = (resource.value(forKey: "fileSize") as? NSNumber)?.int64Value, size > 0 {
                total += size
            }
        }
        if total > 0 {
            return total
        }
        if asset.mediaType == .video {
            return max(1_500_000, Int64(asset.duration * 2_400_000))
        }
        let pixels = max(100_000, asset.pixelWidth * asset.pixelHeight)
        return Int64(pixels) / 4
    }

    private func finalizeScanResults(
        scanToken: UUID,
        items: [PhotoAssetItem],
        preset: SensitivityPreset,
        startedAt: Date,
        isDemo: Bool,
        storeManager: CleanerStoreManager,
        modelContext: ModelContext?
    ) async {
        guard !Task.isCancelled, activeScanToken == scanToken else { return }
        phase = .clustering
        progress = 0.94

        let clusterResult = await Task.detached(priority: .userInitiated) {
            DuplicateClusterEngine.cluster(items: items, preset: preset)
        }.value

        guard !Task.isCancelled, activeScanToken == scanToken else {
            return
        }

        let validIDs = Set(items.map(\.id))
        stagedAssetIDs = stagedAssetIDs.intersection(validIDs)
        keptSwipeIDs = keptSwipeIDs.intersection(validIDs)

        allAssets = items
        exactClusters = clusterResult.exactClusters
        similarClusters = clusterResult.similarClusters

        blurryPhotos = items
            .filter { !$0.isVideo && !$0.isScreenshot && BlurDetectorService.isBlurry(variance: $0.blurVariance, preset: preset) }
            .map { $0.withCategory(.blurryPhotos) }
            .sorted { $0.sharpnessScore < $1.sharpnessScore }

        screenshots = items
            .filter { !$0.isVideo && $0.isScreenshot }
            .map { $0.withCategory(.screenshots) }
            .sorted { $0.creationDate > $1.creationDate }

        largeVideos = items
            .filter { $0.isVideo && $0.fileSizeBytes >= AppConstants.largeVideoMinimumBytes }
            .map { $0.withCategory(.largeVideos) }
            .sorted { $0.fileSizeBytes > $1.fileSizeBytes }

        storageBreakdown = DeviceStorageService.buildBreakdown(
            volume: DeviceStorageService.readVolumeStorage(),
            allScannedItems: items,
            exactClusters: exactClusters,
            similarClusters: similarClusters,
            blurryItems: blurryPhotos,
            screenshotItems: screenshots,
            largeVideoItems: largeVideos
        )

        let finishedAt = Date()
        lastScanDate = finishedAt
        progress = 1.0
        phase = .completed
        isScanning = false

        if let modelContext {
            let session = ScanSessionRecord(
                scannedAt: finishedAt,
                totalAssetsScanned: items.count,
                duplicateCount: count(for: .exactDuplicates),
                similarCount: count(for: .similarBursts),
                blurryCount: blurryPhotos.count,
                screenshotCount: screenshots.count,
                largeVideoCount: largeVideos.count,
                reclaimableBytes: storageBreakdown.totalReclaimableBytes,
                scanDurationSeconds: max(0.1, finishedAt.timeIntervalSince(startedAt)),
                isDemo: isDemo
            )
            modelContext.insert(session)
            try? modelContext.save()
        }

        WidgetSyncService.syncAll(
            scanner: self,
            storeManager: storeManager,
            modelContext: modelContext
        )
    }

    // MARK: - Two-Step Confirmed Deletion

    public func commitStagedDeletions(
        maxItems: Int? = nil,
        modelContext: ModelContext,
        storeManager: CleanerStoreManager,
        preferences: AppPreferences
    ) async throws -> CleaningExecutionSummary {
        let stagedOrdered = stagedItems
        let targetItems: [PhotoAssetItem]
        if let maxItems {
            targetItems = Array(stagedOrdered.prefix(max(0, maxItems)))
        } else {
            targetItems = stagedOrdered
        }

        guard !targetItems.isEmpty else {
            return CleaningExecutionSummary(deletedCount: 0, reclaimedBytes: 0, isDemo: isDemoMode)
        }

        let targetIDs = targetItems.map(\.id)
        let demoIDs = targetItems.filter(\.isDemo).map(\.id)
        let realIDs = targetItems.filter { !$0.isDemo }.map(\.id)

        if !realIDs.isEmpty {
            try await PHPhotoLibrary.shared().performChanges {
                let assets = PHAsset.fetchAssets(withLocalIdentifiers: realIDs, options: nil)
                if assets.count > 0 {
                    PHAssetChangeRequest.deleteAssets(assets)
                }
            }
        }

        if !demoIDs.isEmpty {
            DemoPhotoLibraryProvider.shared.markDeleted(ids: demoIDs)
        }

        let deletedIDSet = Set(targetIDs)
        let reclaimedTotal = targetItems.reduce(0) { $0 + max(0, $1.fileSizeBytes) }

        // Group cleaning history entries cleanly by category
        var countsByCategory: [CleanerCategory: (count: Int, bytes: Int64)] = [:]
        for item in targetItems {
            let current = countsByCategory[item.primaryCategory] ?? (0, 0)
            countsByCategory[item.primaryCategory] = (current.count + 1, current.bytes + max(0, item.fileSizeBytes))
        }

        for (category, metrics) in countsByCategory {
            let entry = CleaningHistoryEntry(
                cleanedAt: Date(),
                category: category,
                itemsDeleted: metrics.count,
                bytesReclaimed: metrics.bytes,
                isDemo: !demoIDs.isEmpty && realIDs.isEmpty,
                notes: isDemoMode ? L10n.tr("Demo Library cleanup") : L10n.tr("Moved to Photos Recently Deleted")
            )
            modelContext.insert(entry)
        }
        try? modelContext.save()

        storeManager.recordConfirmedDeletions(count: targetItems.count)

        // Prune deleted items cleanly from in-memory scan results
        stagedAssetIDs.subtract(deletedIDSet)
        keptSwipeIDs.subtract(deletedIDSet)
        swipeUndoStack.removeAll { deletedIDSet.contains($0.assetID) }
        allAssets.removeAll { deletedIDSet.contains($0.id) }

        let preset = preferences.sensitivityPreset
        let remainingItems = allAssets
        let refreshedClusters = await Task.detached(priority: .userInitiated) {
            DuplicateClusterEngine.cluster(items: remainingItems, preset: preset)
        }.value
        exactClusters = refreshedClusters.exactClusters
        similarClusters = refreshedClusters.similarClusters
        blurryPhotos.removeAll { deletedIDSet.contains($0.id) }
        screenshots.removeAll { deletedIDSet.contains($0.id) }
        largeVideos.removeAll { deletedIDSet.contains($0.id) }

        storageBreakdown = DeviceStorageService.buildBreakdown(
            volume: DeviceStorageService.readVolumeStorage(),
            allScannedItems: allAssets,
            exactClusters: exactClusters,
            similarClusters: similarClusters,
            blurryItems: blurryPhotos,
            screenshotItems: screenshots,
            largeVideoItems: largeVideos
        )

        WidgetSyncService.syncAll(
            scanner: self,
            storeManager: storeManager,
            modelContext: modelContext
        )

        return CleaningExecutionSummary(
            deletedCount: targetItems.count,
            reclaimedBytes: reclaimedTotal,
            isDemo: !demoIDs.isEmpty && realIDs.isEmpty
        )
    }

    public func updateAssetAfterCompression(
        assetID: String,
        newFileSizeBytes: Int64,
        preferences: AppPreferences,
        storeManager: CleanerStoreManager,
        modelContext: ModelContext?
    ) {
        if let idx = allAssets.firstIndex(where: { $0.id == assetID }) {
            let old = allAssets[idx]
            let updated = PhotoAssetItem(
                id: old.id,
                title: old.title,
                creationDate: old.creationDate,
                pixelWidth: old.pixelWidth,
                pixelHeight: old.pixelHeight,
                fileSizeBytes: newFileSizeBytes,
                dHash: old.dHash,
                sharpnessScore: old.sharpnessScore,
                blurVariance: old.blurVariance,
                isFavorite: old.isFavorite,
                isScreenshot: old.isScreenshot,
                isVideo: old.isVideo,
                durationSeconds: old.durationSeconds,
                isDemo: old.isDemo,
                demoStyle: old.demoStyle,
                demoSeedColorHex: old.demoSeedColorHex,
                primaryCategory: old.primaryCategory
            )
            allAssets[idx] = updated
        }

        largeVideos = allAssets
            .filter { $0.isVideo && $0.fileSizeBytes >= AppConstants.largeVideoMinimumBytes }
            .map { $0.withCategory(.largeVideos) }
            .sorted { $0.fileSizeBytes > $1.fileSizeBytes }

        storageBreakdown = DeviceStorageService.buildBreakdown(
            volume: DeviceStorageService.readVolumeStorage(),
            allScannedItems: allAssets,
            exactClusters: exactClusters,
            similarClusters: similarClusters,
            blurryItems: blurryPhotos,
            screenshotItems: screenshots,
            largeVideoItems: largeVideos
        )

        WidgetSyncService.syncAll(
            scanner: self,
            storeManager: storeManager,
            modelContext: modelContext
        )
    }

    // MARK: - Memory-Bounded Thumbnail & Full Preview Loading

    public func requestThumbnail(for item: PhotoAssetItem, targetSize: CGSize) async -> UIImage? {
        let cacheKey = "\(item.id)-\(Int(targetSize.width))x\(Int(targetSize.height))" as NSString
        if let cached = thumbnailCache.object(forKey: cacheKey) {
            return cached
        }

        if item.isDemo {
            let demoImage = DemoPhotoLibraryProvider.shared.thumbnail(for: item, size: targetSize)
            thumbnailCache.setObject(demoImage, forKey: cacheKey, cost: Self.estimatedImageCost(demoImage))
            return demoImage
        }

        let loaded = await fetchPHImage(
            localIdentifier: item.id,
            targetSize: targetSize,
            contentMode: .aspectFill
        )
        if let loaded {
            thumbnailCache.setObject(loaded, forKey: cacheKey, cost: Self.estimatedImageCost(loaded))
        }
        return loaded
    }

    private static func estimatedImageCost(_ image: UIImage) -> Int {
        if let cgImage = image.cgImage {
            return max(1, cgImage.bytesPerRow * cgImage.height)
        }
        let width = max(1, Int(image.size.width * image.scale))
        let height = max(1, Int(image.size.height * image.scale))
        return width * height * 4
    }

    public func requestFullImage(for item: PhotoAssetItem) async -> UIImage? {
        if item.isDemo {
            return DemoPhotoLibraryProvider.shared.thumbnail(
                for: item,
                size: CGSize(width: 720, height: 720)
            )
        }
        return await fetchPHImage(
            localIdentifier: item.id,
            targetSize: CGSize(width: 1200, height: 1200),
            contentMode: .aspectFit
        )
    }

    private func fetchPHImage(
        localIdentifier: String,
        targetSize: CGSize,
        contentMode: PHImageContentMode
    ) async -> UIImage? {
        let fetch = PHAsset.fetchAssets(withLocalIdentifiers: [localIdentifier], options: nil)
        guard let asset = fetch.firstObject else { return nil }

        let options = PHImageRequestOptions()
        options.isSynchronous = false
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = false

        final class RequestHolder: @unchecked Sendable {
            let lock = NSLock()
            var requestID: PHImageRequestID = PHInvalidImageRequestID
            var isFinished = false
        }

        let holder = RequestHolder()

        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let lock = NSLock()
                var didResume = false

                let requestID = PHImageManager.default().requestImage(
                    for: asset,
                    targetSize: targetSize,
                    contentMode: contentMode,
                    options: options
                ) { image, _ in
                    holder.lock.lock()
                    holder.isFinished = true
                    holder.lock.unlock()

                    lock.lock()
                    defer { lock.unlock() }
                    guard !didResume else { return }
                    didResume = true
                    continuation.resume(returning: image)
                }

                holder.lock.lock()
                holder.requestID = requestID
                let shouldCancelImmediately = Task.isCancelled && !holder.isFinished && requestID != PHInvalidImageRequestID
                holder.lock.unlock()

                if shouldCancelImmediately {
                    PHImageManager.default().cancelImageRequest(requestID)
                }
            }
        } onCancel: {
            holder.lock.lock()
            let idToCancel = holder.requestID
            let finished = holder.isFinished
            holder.lock.unlock()
            if !finished && idToCancel != PHInvalidImageRequestID {
                PHImageManager.default().cancelImageRequest(idToCancel)
            }
        }
    }
}
