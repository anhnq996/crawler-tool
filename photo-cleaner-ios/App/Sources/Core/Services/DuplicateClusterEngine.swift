import Foundation

public struct ClusterResult: Equatable, Sendable {
    public let exactClusters: [PhotoCluster]
    public let similarClusters: [PhotoCluster]

    public init(exactClusters: [PhotoCluster], similarClusters: [PhotoCluster]) {
        self.exactClusters = exactClusters
        self.similarClusters = similarClusters
    }
}

private struct DisjointSet {
    private var parent: [Int]
    private var rank: [Int]

    init(count: Int) {
        self.parent = Array(0..<count)
        self.rank = Array(repeating: 0, count: count)
    }

    mutating func find(_ x: Int) -> Int {
        var node = x
        while parent[node] != node {
            parent[node] = parent[parent[node]]
            node = parent[node]
        }
        return node
    }

    mutating func union(_ a: Int, _ b: Int) {
        let rootA = find(a)
        let rootB = find(b)
        guard rootA != rootB else { return }
        if rank[rootA] < rank[rootB] {
            parent[rootA] = rootB
        } else if rank[rootA] > rank[rootB] {
            parent[rootB] = rootA
        } else {
            parent[rootB] = rootA
            rank[rootA] += 1
        }
    }
}

public enum DuplicateClusterEngine {
    /// Clusters non-video assets into disjoint **Exact Duplicate** and **Similar Burst** clusters
    /// using Union-Find + multi-index dHash bucketing so large libraries remain responsive.
    public static func cluster(
        items: [PhotoAssetItem],
        preset: SensitivityPreset = .balanced,
        featurePrintDistance: ((String, String) -> Float?)? = nil
    ) -> ClusterResult {
        let candidates = items
            .filter { !$0.isVideo }
            .sorted {
                if $0.creationDate != $1.creationDate {
                    return $0.creationDate < $1.creationDate
                }
                return $0.id < $1.id
            }

        guard candidates.count >= 2 else {
            return ClusterResult(exactClusters: [], similarClusters: [])
        }

        // Pass 1: Exact Duplicates (Pigeonhole Principle across 4x16-bit bands for Hamming <= 3)
        var exactUnion = DisjointSet(count: candidates.count)
        var bandBuckets: [[UInt16: [Int]]] = Array(repeating: [:], count: 4)

        for index in candidates.indices {
            let hash = candidates[index].dHash
            for band in 0..<4 {
                let chunk = UInt16((hash >> (band * 16)) & 0xFFFF)
                bandBuckets[band][chunk, default: []].append(index)
            }
        }

        for index in candidates.indices {
            let item = candidates[index]
            var checked = Set<Int>()
            for band in 0..<4 {
                let chunk = UInt16((item.dHash >> (band * 16)) & 0xFFFF)
                guard let bucket = bandBuckets[band][chunk] else { continue }
                for neighborIndex in bucket where neighborIndex > index {
                    guard checked.insert(neighborIndex).inserted else { continue }
                    let neighbor = candidates[neighborIndex]
                    guard aspectRatioCompatible(item, neighbor) else { continue }
                    if PerceptualHashService.hammingDistance(item.dHash, neighbor.dHash) <= preset.exactHammingThreshold {
                        exactUnion.union(index, neighborIndex)
                    }
                }
            }
        }

        var exactGroups: [Int: [Int]] = [:]
        for index in candidates.indices {
            exactGroups[exactUnion.find(index), default: []].append(index)
        }

        var exactClusters: [PhotoCluster] = []
        var exactMemberIndices = Set<Int>()

        for group in exactGroups.values where group.count >= 2 {
            for idx in group {
                exactMemberIndices.insert(idx)
            }
            let groupItems = group.map { candidates[$0].withCategory(.exactDuplicates) }
            let ordered = sortClusterItems(groupItems)
            let bestID = bestShotID(in: ordered)
            exactClusters.append(
                PhotoCluster(
                    id: "exact-\(bestID ?? ordered[0].id)",
                    category: .exactDuplicates,
                    items: ordered,
                    bestShotID: bestID
                )
            )
        }

        exactClusters.sort { $0.reclaimableBytesIfKeepBest > $1.reclaimableBytesIfKeepBest }

        // Pass 2: Similar Bursts on remaining assets not already grouped as exact duplicates
        let remaining = candidates.enumerated()
            .filter { !exactMemberIndices.contains($0.offset) }
            .map(\.element)

        guard remaining.count >= 2 else {
            return ClusterResult(exactClusters: exactClusters, similarClusters: [])
        }

        var similarUnion = DisjointSet(count: remaining.count)
        let threshold = preset.similarHammingThreshold

        if remaining.count <= 1200 {
            for i in 0..<(remaining.count - 1) {
                let lhs = remaining[i]
                for j in (i + 1)..<remaining.count {
                    let rhs = remaining[j]
                    if matchesSimilar(
                        lhs: lhs,
                        rhs: rhs,
                        threshold: threshold,
                        preset: preset,
                        featurePrintDistance: featurePrintDistance
                    ) {
                        similarUnion.union(i, j)
                    }
                }
            }
        } else {
            // Bounded candidate lookup: 8x8-bit hash buckets + chronological burst window (±30 neighbors)
            var byteBuckets: [[UInt8: [Int]]] = Array(repeating: [:], count: 8)
            for idx in remaining.indices {
                let hash = remaining[idx].dHash
                for bytePos in 0..<8 {
                    let key = UInt8((hash >> (bytePos * 8)) & 0xFF)
                    byteBuckets[bytePos][key, default: []].append(idx)
                }
            }

            for i in remaining.indices {
                let lhs = remaining[i]
                var visited = Set<Int>()

                let upperWindow = min(remaining.count - 1, i + 30)
                if i + 1 <= upperWindow {
                    for j in (i + 1)...upperWindow where visited.insert(j).inserted {
                        if matchesSimilar(
                            lhs: lhs,
                            rhs: remaining[j],
                            threshold: threshold,
                            preset: preset,
                            featurePrintDistance: featurePrintDistance
                        ) {
                            similarUnion.union(i, j)
                        }
                    }
                }

                for bytePos in 0..<8 {
                    let key = UInt8((lhs.dHash >> (bytePos * 8)) & 0xFF)
                    guard let bucket = byteBuckets[bytePos][key] else { continue }
                    for j in bucket where j > i {
                        guard visited.insert(j).inserted else { continue }
                        if matchesSimilar(
                            lhs: lhs,
                            rhs: remaining[j],
                            threshold: threshold,
                            preset: preset,
                            featurePrintDistance: featurePrintDistance
                        ) {
                            similarUnion.union(i, j)
                        }
                    }
                }
            }
        }

        var similarGroups: [Int: [PhotoAssetItem]] = [:]
        for idx in remaining.indices {
            similarGroups[similarUnion.find(idx), default: []].append(remaining[idx].withCategory(.similarBursts))
        }

        var similarClusters: [PhotoCluster] = []
        for group in similarGroups.values where group.count >= 2 {
            let ordered = sortClusterItems(group)
            let bestID = bestShotID(in: ordered)
            similarClusters.append(
                PhotoCluster(
                    id: "similar-\(bestID ?? ordered[0].id)",
                    category: .similarBursts,
                    items: ordered,
                    bestShotID: bestID
                )
            )
        }

        similarClusters.sort { $0.reclaimableBytesIfKeepBest > $1.reclaimableBytesIfKeepBest }
        return ClusterResult(exactClusters: exactClusters, similarClusters: similarClusters)
    }

    /// Deterministic Best-Shot ranking: `isFavorite` > `sharpnessScore` > `pixelCount` > `fileSizeBytes` > `creationDate` > `id`.
    public static func bestShotID(in items: [PhotoAssetItem]) -> String? {
        items.min(by: isPreferredBestShot)?.id
    }

    public static func isPreferredBestShot(_ lhs: PhotoAssetItem, _ rhs: PhotoAssetItem) -> Bool {
        if lhs.isFavorite != rhs.isFavorite {
            return lhs.isFavorite && !rhs.isFavorite
        }
        if abs(lhs.sharpnessScore - rhs.sharpnessScore) > 0.001 {
            return lhs.sharpnessScore > rhs.sharpnessScore
        }
        if lhs.pixelCount != rhs.pixelCount {
            return lhs.pixelCount > rhs.pixelCount
        }
        if lhs.fileSizeBytes != rhs.fileSizeBytes {
            return lhs.fileSizeBytes > rhs.fileSizeBytes
        }
        if lhs.creationDate != rhs.creationDate {
            return lhs.creationDate < rhs.creationDate
        }
        return lhs.id < rhs.id
    }

    /// Stages every non-best photo in the cluster while optionally shielding favorited shots.
    public static func keepBestStageRestIDs(
        in cluster: PhotoCluster,
        protectFavorites: Bool = true
    ) -> Set<String> {
        let bestID = cluster.bestShotID ?? bestShotID(in: cluster.items)
        var staged = Set<String>()
        for item in cluster.items {
            if item.id == bestID { continue }
            if protectFavorites && item.isFavorite { continue }
            staged.insert(item.id)
        }
        return staged
    }

    /// Stages every version in the cluster (explicitly requested by users who want to delete an entire set).
    public static func stageAllIDs(in cluster: PhotoCluster) -> Set<String> {
        Set(cluster.items.map(\.id))
    }

    private static func sortClusterItems(_ items: [PhotoAssetItem]) -> [PhotoAssetItem] {
        items.sorted(by: isPreferredBestShot)
    }

    private static func matchesSimilar(
        lhs: PhotoAssetItem,
        rhs: PhotoAssetItem,
        threshold: Int,
        preset: SensitivityPreset,
        featurePrintDistance: ((String, String) -> Float?)?
    ) -> Bool {
        guard aspectRatioCompatible(lhs, rhs, tolerance: 0.25) else { return false }
        let dist = PerceptualHashService.hammingDistance(lhs.dHash, rhs.dHash)
        guard dist <= threshold else { return false }

        if let featurePrintDistance,
           let neuralDistance = featurePrintDistance(lhs.id, rhs.id) {
            return neuralDistance <= preset.featurePrintDistanceThreshold
        }
        return true
    }

    private static func aspectRatioCompatible(
        _ lhs: PhotoAssetItem,
        _ rhs: PhotoAssetItem,
        tolerance: Double = 0.08
    ) -> Bool {
        guard lhs.pixelWidth > 0, lhs.pixelHeight > 0,
              rhs.pixelWidth > 0, rhs.pixelHeight > 0 else {
            return true
        }
        let ratioA = Double(lhs.pixelWidth) / Double(lhs.pixelHeight)
        let ratioB = Double(rhs.pixelWidth) / Double(rhs.pixelHeight)
        return abs(ratioA - ratioB) <= tolerance * max(ratioA, ratioB)
    }
}
