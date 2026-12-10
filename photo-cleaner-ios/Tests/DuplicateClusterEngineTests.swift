import XCTest
@testable import PhotoCleaner

final class DuplicateClusterEngineTests: XCTestCase {
    private func makePhoto(
        id: String,
        dHash: UInt64,
        sharpness: Double = 80,
        width: Int = 4032,
        height: Int = 3024,
        bytes: Int64 = 4_000_000,
        isFavorite: Bool = false,
        isVideo: Bool = false
    ) -> PhotoAssetItem {
        PhotoAssetItem(
            id: id,
            title: "\(id).HEIC",
            creationDate: Date(timeIntervalSince1970: 1_700_000_000),
            pixelWidth: width,
            pixelHeight: height,
            fileSizeBytes: bytes,
            dHash: dHash,
            sharpnessScore: sharpness,
            blurVariance: 300,
            isFavorite: isFavorite,
            isScreenshot: false,
            isVideo: isVideo
        )
    }

    func testExactAndSimilarClusteringSeparatesCleanly() {
        let exactA = makePhoto(id: "exact-a", dHash: 0x0F0F_0F0F_0F0F_0F0F, sharpness: 82, bytes: 4_500_000)
        let exactB = makePhoto(id: "exact-b", dHash: 0x0F0F_0F0F_0F0F_0F0E, sharpness: 75, bytes: 3_500_000)

        let simA = makePhoto(id: "sim-a", dHash: 0xAAAA_AAAA_AAAA_AAAA, sharpness: 88, isFavorite: true)
        let simB = makePhoto(id: "sim-b", dHash: 0xAAAA_AAAA_AAAA_AAAF, sharpness: 92, bytes: 5_000_000)
        let unique = makePhoto(id: "unique", dHash: 0x1111_2222_3333_4444)
        let video = makePhoto(id: "vid", dHash: 0x0F0F_0F0F_0F0F_0F0F, isVideo: true)

        let result = DuplicateClusterEngine.cluster(
            items: [exactA, exactB, simA, simB, unique, video],
            preset: .balanced
        )

        XCTAssertEqual(result.exactClusters.count, 1)
        XCTAssertEqual(result.exactClusters.first?.bestShotID, "exact-a")
        XCTAssertEqual(result.similarClusters.count, 1)
        // simA wins Best Shot because isFavorite outranks sharpness & fileSize
        XCTAssertEqual(result.similarClusters.first?.bestShotID, "sim-a")
    }

    func testBestShotTieBreakingAndStageAll() {
        let lowRes = makePhoto(id: "p1", dHash: 0x1234, sharpness: 80, width: 1000, height: 1000, bytes: 2_000_000)
        let highResSmall = makePhoto(id: "p2", dHash: 0x1234, sharpness: 80, width: 4000, height: 3000, bytes: 3_000_000)
        let highResLarge = makePhoto(id: "p3", dHash: 0x1234, sharpness: 80, width: 4000, height: 3000, bytes: 4_500_000)

        let cluster = PhotoCluster(
            id: "c1",
            category: .exactDuplicates,
            items: [lowRes, highResSmall, highResLarge],
            bestShotID: DuplicateClusterEngine.bestShotID(in: [lowRes, highResSmall, highResLarge])
        )

        XCTAssertEqual(cluster.bestShotID, "p3")

        let keepBestRest = DuplicateClusterEngine.keepBestStageRestIDs(in: cluster, protectFavorites: true)
        XCTAssertEqual(keepBestRest, Set(["p1", "p2"]))

        let stageAll = DuplicateClusterEngine.stageAllIDs(in: cluster)
        XCTAssertEqual(stageAll, Set(["p1", "p2", "p3"]))
    }
}
