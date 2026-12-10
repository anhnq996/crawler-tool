import SwiftData
import XCTest
@testable import Teleprompter

final class ScriptBackupServiceTests: XCTestCase {
    @MainActor
    func testJSONBackupRoundTripAndUUIDDeduplicationAcrossIsolatedStores() throws {
        let schema = Schema([TeleprompterScript.self, RecordingTake.self])
        let config1 = ModelConfiguration(
            "teleprompter-backup-1-\(UUID().uuidString)",
            schema: schema,
            isStoredInMemoryOnly: true
        )
        let container1 = try ModelContainer(for: schema, configurations: [config1])
        let context1 = container1.mainContext

        let script = TeleprompterScript(
            title: "Creator Studio Intro",
            bodyText: "Welcome back everyone. Keep your eyes near the lens.",
            category: .youtubeVideo,
            targetWPM: 142.0,
            fontSize: 40.0,
            mirrorHorizontal: true,
            voiceScrollPreferred: true,
            isPinned: true
        )
        context1.insert(script)
        try context1.save()

        let jsonData = try ScriptBackupService.makeJSONData(scripts: [script])
        let decoded = try ScriptBackupService.decodeJSONBackup(jsonData)
        XCTAssertEqual(decoded.scripts.count, 1)
        XCTAssertEqual(decoded.scripts.first?.id, script.id)
        XCTAssertEqual(decoded.scripts.first?.targetWPM, 142.0)
        XCTAssertEqual(decoded.scripts.first?.mirrorHorizontal, true)

        // Restoring into the same store must deduplicate existing UUIDs
        let sameRestore = ScriptBackupService.restore(decoded, into: context1)
        XCTAssertEqual(sameRestore.scriptsInserted, 0)
        XCTAssertEqual(sameRestore.scriptsSkipped, 1)

        // Restoring into a distinct second in-memory store inserts cleanly
        let config2 = ModelConfiguration(
            "teleprompter-backup-2-\(UUID().uuidString)",
            schema: schema,
            isStoredInMemoryOnly: true
        )
        let container2 = try ModelContainer(for: schema, configurations: [config2])
        let freshRestore = ScriptBackupService.restore(decoded, into: container2.mainContext)
        XCTAssertEqual(freshRestore.scriptsInserted, 1)
        XCTAssertEqual(freshRestore.scriptsSkipped, 0)
    }

    func testDecodeClampsOutOfRangeValuesAndRejectsMalformedJSON() throws {
        let dto = TeleprompterScriptBackupDTO(
            id: UUID(),
            title: "   ",
            bodyText: "Valid body words",
            categoryRaw: "invalid_category",
            targetWPM: 999.0,
            fontSize: 5.0,
            textOpacity: 0.1,
            backgroundOpacity: 1.0,
            horizontalMargin: 200.0,
            mirrorHorizontal: true,
            countdownSeconds: 99
        )
        let archive = CueLensBackupArchive(scripts: [dto])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(archive)

        let decoded = try ScriptBackupService.decodeJSONBackup(data)
        let clean = try XCTUnwrap(decoded.scripts.first)
        XCTAssertEqual(clean.targetWPM, AppConstants.maxWPM)
        XCTAssertEqual(clean.fontSize, AppConstants.minFontSize)
        XCTAssertEqual(clean.textOpacity, AppConstants.minTextOpacity)
        XCTAssertEqual(clean.backgroundOpacity, AppConstants.maxBackgroundOpacity)
        XCTAssertEqual(clean.horizontalMargin, AppConstants.maxHorizontalMargin)
        XCTAssertEqual(clean.countdownSeconds, CountdownDurationOption.three.rawValue)

        let malformed = Data("{\"not_valid\": 123}".utf8)
        XCTAssertThrowsError(try ScriptBackupService.decodeJSONBackup(malformed)) { error in
            XCTAssertEqual(error as? ScriptBackupError, .invalidBackupFormat)
        }
    }

    @MainActor
    func testFreeTierScriptLimitAndProUnlock() {
        let suiteName = "teleprompter-store-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)
        defer { UserDefaults.standard.removePersistentDomain(forName: suiteName) }

        let store = CLStoreManager(defaults: defaults)
        store.applyUITestProOverride(false)
        XCTAssertTrue(store.canCreateScript(currentNonDemoCount: 4))
        XCTAssertFalse(store.canCreateScript(currentNonDemoCount: 5))
        XCTAssertFalse(store.canUseVoiceSync())
        XCTAssertFalse(store.canRecord4K())

        store.applyUITestProOverride(true)
        XCTAssertTrue(store.canCreateScript(currentNonDemoCount: 100))
        XCTAssertTrue(store.canUseVoiceSync())
        XCTAssertTrue(store.canRecord4K())
    }
}
