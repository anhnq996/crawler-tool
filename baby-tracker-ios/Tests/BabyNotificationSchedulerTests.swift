import UserNotifications
import XCTest
@testable import BabyTracker

private final class MockCNNotificationCenterClient: CNNotificationCenterClient {
    var authorized = true
    var addedRequests: [UNNotificationRequest] = []
    var removedIDs: [String] = []

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        authorized
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        authorized ? .authorized : .denied
    }

    func pendingNotificationRequests() async -> [UNNotificationRequest] {
        addedRequests
    }

    func add(_ request: UNNotificationRequest) async throws {
        addedRequests.append(request)
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        removedIDs.append(contentsOf: identifiers)
        addedRequests.removeAll { identifiers.contains($0.identifier) }
    }
}

final class BabyNotificationSchedulerTests: XCTestCase {
    func testSchedulesFeedAndNapRemindersOnlyForProAndCancelsCleanly() async throws {
        let mock = MockCNNotificationCenterClient()
        let scheduler = BabyNotificationScheduler(client: mock)
        let babyID = UUID()
        let now = Date(timeIntervalSince1970: 1_796_900_000)

        let freeInput = BabyReminderScheduleInput(
            babyID: babyID,
            babyName: "Maya",
            isPro: false,
            feedReminderEnabled: true,
            feedIntervalHours: 3.0,
            lastFeedAt: now.addingTimeInterval(-3600),
            napReminderEnabled: true,
            napLeadMinutes: 15,
            lastSleepEndedAt: now.addingTimeInterval(-1800),
            isCurrentlySleeping: false,
            wakeWindowMaxMinutes: 120
        )
        let freeCount = await scheduler.reschedule(input: freeInput, now: now, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(freeCount, 0)
        XCTAssertTrue(mock.addedRequests.isEmpty)

        let proInput = BabyReminderScheduleInput(
            babyID: babyID,
            babyName: "Maya",
            isPro: true,
            feedReminderEnabled: true,
            feedIntervalHours: 3.0,
            lastFeedAt: now.addingTimeInterval(-3600),
            napReminderEnabled: true,
            napLeadMinutes: 15,
            lastSleepEndedAt: now.addingTimeInterval(-1800),
            isCurrentlySleeping: false,
            wakeWindowMaxMinutes: 120
        )
        let proCount = await scheduler.reschedule(input: proInput, now: now, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(proCount, 2)
        XCTAssertEqual(mock.addedRequests.count, 2)

        let identifiers = Set(mock.addedRequests.map(\.identifier))
        XCTAssertTrue(identifiers.contains("\(BabyNotificationScheduler.feedIdentifierPrefix)\(babyID.uuidString)"))
        XCTAssertTrue(identifiers.contains("\(BabyNotificationScheduler.napIdentifierPrefix)\(babyID.uuidString)"))

        // When baby is currently sleeping, nap reminder is not scheduled
        let sleepingInput = BabyReminderScheduleInput(
            babyID: babyID,
            babyName: "Maya",
            isPro: true,
            feedReminderEnabled: true,
            feedIntervalHours: 3.0,
            lastFeedAt: now.addingTimeInterval(-3600),
            napReminderEnabled: true,
            napLeadMinutes: 15,
            lastSleepEndedAt: now.addingTimeInterval(-1800),
            isCurrentlySleeping: true,
            wakeWindowMaxMinutes: 120
        )
        let sleepingCount = await scheduler.reschedule(input: sleepingInput, now: now, locale: Locale(identifier: "en_US"))
        XCTAssertEqual(sleepingCount, 1)
    }
}
