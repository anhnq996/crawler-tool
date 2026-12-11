import SwiftData
import XCTest
@testable import WhiteNoise

final class SoundBackupServiceTests: XCTestCase {
    func testCSVFormulaInjectionEscapingAndHeaders() {
        let session = SleepTimerSession(
            mixTitle: "=CMD|'/C calc'!A0",
            category: .sleep,
            layerCount: 2,
            layerSummary: "+Pink Noise + Rain",
            startedAt: Date(timeIntervalSince1970: 1_796_900_000),
            endedAt: Date(timeIntervalSince1970: 1_796_902_700),
            plannedDurationSeconds: 2_700,
            actualDurationSeconds: 2_700,
            fadeOutSeconds: 15,
            completedNaturally: true,
            notes: "  @FormulaNote"
        )
        session.notes = "  @FormulaNote"

        let csv = SoundBackupService.makeSleepLogCSVString(sessions: [session], locale: Locale(identifier: "en_US"))
        XCTAssertTrue(csv.hasPrefix("ID,Started At,Ended At,Mix Title,Category,Layers,Layer Summary"))
        XCTAssertTrue(csv.contains("'=CMD"))
        XCTAssertTrue(csv.contains("'+Pink Noise"))
        XCTAssertTrue(csv.contains("'  @FormulaNote"))
    }

    @MainActor
    func testJSONBackupRoundTripDeduplicationAcrossIsolatedContainers() throws {
        let schema = Schema([SavedSoundMix.self, SleepTimerSession.self])
        let config1 = ModelConfiguration("hushdrift-backup-1-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container1 = try ModelContainer(for: schema, configurations: [config1])
        let context1 = container1.mainContext

        let layers = [
            SoundLayerConfig(soundType: .greenNoise, volume: 0.72, lowGainDB: 1.5, midGainDB: 2.5, highGainDB: -4.0),
            SoundLayerConfig(soundType: .rain, volume: 0.48, lowGainDB: 0.0, midGainDB: -1.0, highGainDB: -3.0)
        ]
        let mix = SavedSoundMix(
            title: "Tinnitus Night Garden",
            subtitle: "Gentle green & rain notch",
            category: .tinnitus,
            masterVolume: 0.68,
            defaultTimerMinutes: 90,
            fadeOutSeconds: 20,
            layers: layers,
            isBuiltInPreset: false,
            isFavorite: true,
            isProOnly: true
        )
        context1.insert(mix)

        let session = SleepTimerSession(
            mixID: mix.id,
            mixTitle: mix.title,
            category: .tinnitus,
            layerCount: 2,
            layerSummary: "Green Noise + Steady Rain",
            startedAt: Date(timeIntervalSince1970: 1_796_900_000),
            endedAt: Date(timeIntervalSince1970: 1_796_905_400),
            plannedDurationSeconds: 5_400,
            actualDurationSeconds: 5_400,
            fadeOutSeconds: 20,
            completedNaturally: true
        )
        context1.insert(session)
        try context1.save()

        let jsonData = try SoundBackupService.makeJSONData(mixes: [mix], sleepSessions: [session])
        let decoded = try SoundBackupService.decodeJSONBackup(jsonData)
        XCTAssertEqual(decoded.mixes.count, 1)
        XCTAssertEqual(decoded.sleepSessions.count, 1)
        XCTAssertEqual(decoded.mixes.first?.layers.count, 2)
        XCTAssertEqual(decoded.mixes.first?.layers.first?.midGainDB, 2.5)

        // Restore into same context skips existing UUIDs
        let sameResult = SoundBackupService.restore(decoded, into: context1)
        XCTAssertEqual(sameResult.mixesInserted, 0)
        XCTAssertEqual(sameResult.sessionsInserted, 0)

        // Restore into a second distinct in-memory container inserts cleanly
        let config2 = ModelConfiguration("hushdrift-backup-2-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container2 = try ModelContainer(for: schema, configurations: [config2])
        let freshResult = SoundBackupService.restore(decoded, into: container2.mainContext)
        XCTAssertEqual(freshResult.mixesInserted, 1)
        XCTAssertEqual(freshResult.sessionsInserted, 1)
    }

    func testInvalidJSONBackupThrowsFormatError() {
        let badData = Data("{\"unexpected\": 123}".utf8)
        XCTAssertThrowsError(try SoundBackupService.decodeJSONBackup(badData)) { error in
            XCTAssertTrue(error is SoundBackupError)
        }
    }
}
