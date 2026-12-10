import XCTest
@testable import BabyTracker

@MainActor
final class BabyTimerEngineTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.helpfulbench.babytracker.tests.timer.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testNursingLeftRightSwitchingNeverGetsStuckOnRightBreast() {
        let babyID = UUID()
        let t0 = Date(timeIntervalSince1970: 1_796_900_000)
        let engine = BabyTimerEngine(defaults: defaults)

        // Start on Right breast for 120 seconds
        engine.startOrToggleNursing(side: .right, babyID: babyID, at: t0)
        XCTAssertTrue(engine.isNursingActive(for: babyID))
        XCTAssertEqual(engine.nursing.activeSide, .right)

        // Switch cleanly to Left breast at t0 + 120s (never stuck on Right!)
        let t1 = t0.addingTimeInterval(120)
        engine.startOrToggleNursing(side: .left, babyID: babyID, at: t1)
        XCTAssertEqual(engine.nursing.activeSide, .left)
        XCTAssertFalse(engine.nursing.isPaused)
        XCTAssertEqual(engine.rightSeconds(for: babyID, at: t1), 120, accuracy: 0.1)

        // Pause Left at t1 + 90s, then switch back to Right and resume
        let t2 = t1.addingTimeInterval(90)
        engine.startOrToggleNursing(side: .left, babyID: babyID, at: t2)
        XCTAssertTrue(engine.nursing.isPaused)
        XCTAssertEqual(engine.leftSeconds(for: babyID, at: t2), 90, accuracy: 0.1)

        // Resume on Right for 30 more seconds, then finish
        let t3 = t2.addingTimeInterval(30)
        engine.switchNursingSide(to: .right, babyID: babyID, at: t3)
        let t4 = t3.addingTimeInterval(30)
        let payload = engine.finishNursing(for: babyID, at: t4)

        XCTAssertNotNil(payload)
        XCTAssertEqual(payload?.leftSeconds, 90)
        XCTAssertEqual(payload?.rightSeconds, 150)
        XCTAssertEqual(payload?.lastSide, .right)
        XCTAssertFalse(engine.isNursingActive(for: babyID))
        // Next recommended side flips cleanly to Left, and manual override works anytime
        XCTAssertEqual(engine.recommendedNextSide(for: babyID), .left)
        engine.toggleRecommendedNextSide(for: babyID)
        XCTAssertEqual(engine.recommendedNextSide(for: babyID), .right)
        engine.setRecommendedNextSide(.left, for: babyID)
        XCTAssertEqual(engine.recommendedNextSide(for: babyID), .left)
    }

    func testNursingAndSleepTimersPersistAcrossEngineReinstantiation() {
        let babyID = UUID()
        let start = Date(timeIntervalSince1970: 1_796_900_000)

        do {
            let engine1 = BabyTimerEngine(defaults: defaults)
            engine1.startOrToggleNursing(side: .left, babyID: babyID, at: start)
            engine1.startSleep(type: .nap, babyID: babyID, at: start)
            engine1.setSleepType(.night, for: babyID)
        }

        // Simulate app relaunch with fresh BabyTimerEngine instance reading same UserDefaults suite
        let engine2 = BabyTimerEngine(defaults: defaults)
        let later = start.addingTimeInterval(300)
        XCTAssertTrue(engine2.isNursingActive(for: babyID))
        XCTAssertEqual(engine2.nursing.activeSide, .left)
        XCTAssertEqual(engine2.leftSeconds(for: babyID, at: later), 300, accuracy: 0.1)

        XCTAssertTrue(engine2.isSleepActive(for: babyID))
        XCTAssertEqual(engine2.sleep.sleepType, .night)
        XCTAssertEqual(engine2.sleepSeconds(for: babyID, at: later), 300, accuracy: 0.1)

        let sleepPayload = engine2.finishSleep(for: babyID, at: later)
        XCTAssertEqual(sleepPayload?.durationSeconds, 300)
        XCTAssertEqual(sleepPayload?.sleepType, .night)
        XCTAssertFalse(engine2.isSleepActive(for: babyID))
    }

    func testNursingAndSleepPauseResumeAndDiscard() {
        let babyID = UUID()
        let t0 = Date(timeIntervalSince1970: 1_796_920_000)
        let engine = BabyTimerEngine(defaults: defaults)

        // Nursing: 60s left, pause 180s (should not count), resume for 45s left
        engine.startOrToggleNursing(side: .left, babyID: babyID, at: t0)
        engine.pauseNursing(for: babyID, at: t0.addingTimeInterval(60))
        XCTAssertTrue(engine.nursing.isPaused)
        XCTAssertEqual(engine.leftSeconds(for: babyID, at: t0.addingTimeInterval(240)), 60, accuracy: 0.1)

        engine.resumeNursing(for: babyID, at: t0.addingTimeInterval(240))
        XCTAssertFalse(engine.nursing.isPaused)
        let payload = engine.finishNursing(for: babyID, at: t0.addingTimeInterval(285))
        XCTAssertEqual(payload?.leftSeconds, 105)
        XCTAssertEqual(payload?.rightSeconds, 0)
        XCTAssertEqual(payload?.lastSide, .left)

        // Discard nursing clears active state
        engine.startOrToggleNursing(side: .right, babyID: babyID, at: t0)
        XCTAssertTrue(engine.isNursingActive(for: babyID))
        engine.discardNursing(for: babyID)
        XCTAssertFalse(engine.isNursingActive(for: babyID))

        // Sleep: 120s nap, pause 300s (should not count), resume 60s -> 180s effective
        engine.startSleep(type: .nap, babyID: babyID, at: t0)
        engine.toggleSleepPause(for: babyID, at: t0.addingTimeInterval(120))
        XCTAssertTrue(engine.sleep.isPaused)
        XCTAssertEqual(engine.sleepSeconds(for: babyID, at: t0.addingTimeInterval(420)), 120, accuracy: 0.1)

        engine.toggleSleepPause(for: babyID, at: t0.addingTimeInterval(420))
        let sleepPayload = engine.finishSleep(for: babyID, at: t0.addingTimeInterval(480))
        XCTAssertEqual(sleepPayload?.durationSeconds, 180)
        XCTAssertEqual(sleepPayload?.sleepType, .nap)

        // Discard sleep clears active state
        engine.startSleep(type: .night, babyID: babyID, at: t0)
        XCTAssertTrue(engine.isSleepActive(for: babyID))
        engine.discardSleep(for: babyID)
        XCTAssertFalse(engine.isSleepActive(for: babyID))
    }
}
