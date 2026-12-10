import UserNotifications
import XCTest
@testable import SubscriptionTracker

final class MockNotificationCenterClient: NotificationCenterClient {
    var authorized = true
    var status: UNAuthorizationStatus = .authorized
    var addedRequests: [UNNotificationRequest] = []
    var removedIdentifiers: [String] = []

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        authorized
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        status
    }

    func pendingNotificationRequests() async -> [UNNotificationRequest] {
        addedRequests
    }

    func add(_ request: UNNotificationRequest) async throws {
        addedRequests.append(request)
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        removedIdentifiers.append(contentsOf: identifiers)
        addedRequests.removeAll { identifiers.contains($0.identifier) }
    }
}

final class NotificationSchedulerTests: XCTestCase {
    func testDeadlineAwareTrialRemindersAndFreeVsProLimits() async {
        let mock = MockNotificationCenterClient()
        let scheduler = NotificationScheduler(client: mock)
        let now = Date(timeIntervalSince1970: 1_796_800_000)

        let trial = SubscriptionItem(
            name: "Perplexity Pro",
            amount: Decimal(20),
            status: .trial,
            billingPlatform: .appleAppStore,
            nextRenewalDate: now.addingTimeInterval(6 * 86_400),
            trialEndDate: now.addingTimeInterval(6 * 86_400),
            reminderOffsetsMinutes: [4320, 1440, 120]
        )

        let activeSub = SubscriptionItem(
            name: "Netflix",
            amount: Decimal(string: "15.49")!,
            status: .active,
            billingPlatform: .directWeb,
            nextRenewalDate: now.addingTimeInterval(10 * 86_400),
            reminderOffsetsMinutes: [10080, 4320, 1440]
        )

        let canceledSub = SubscriptionItem(
            name: "Audible",
            amount: Decimal(15),
            status: .canceled,
            nextRenewalDate: now.addingTimeInterval(5 * 86_400)
        )

        // Free mode: Trial gets all 3 reminders (3d/24h/2h), Active gets 1 reminder, Canceled gets 0
        let freeCount = await scheduler.rescheduleAll(
            for: [trial, activeSub, canceledSub],
            deliveryHour: 9,
            deliveryMinute: 0,
            isPro: false,
            referenceDate: now
        )
        XCTAssertEqual(freeCount, 4)
        XCTAssertEqual(mock.addedRequests.count, 4)

        // Pro mode: Trial gets 3 reminders, Active gets all 3 reminders -> 6 total
        let proCount = await scheduler.rescheduleAll(
            for: [trial, activeSub, canceledSub],
            deliveryHour: 9,
            deliveryMinute: 0,
            isPro: true,
            referenceDate: now
        )
        XCTAssertEqual(proCount, 6)
        XCTAssertEqual(mock.addedRequests.count, 6)
    }

    func testRollingSixtyNotificationCapWithKeepAliveSlot() async {
        let mock = MockNotificationCenterClient()
        let scheduler = NotificationScheduler(client: mock)
        let now = Date(timeIntervalSince1970: 1_796_800_000)

        var items: [SubscriptionItem] = []
        for idx in 1...30 {
            let item = SubscriptionItem(
                name: "Service \(idx)",
                amount: Decimal(10),
                status: .active,
                nextRenewalDate: now.addingTimeInterval(TimeInterval((idx + 5) * 86_400)),
                reminderOffsetsMinutes: [4320, 1440, 120]
            )
            items.append(item)
        }

        // 30 items * 3 reminders = 90 candidates -> capped at 59 + 1 keep-alive = 60
        let count = await scheduler.rescheduleAll(
            for: items,
            deliveryHour: 9,
            deliveryMinute: 0,
            isPro: true,
            referenceDate: now
        )

        XCTAssertEqual(count, NotificationScheduler.maxScheduledNotifications)
        XCTAssertEqual(mock.addedRequests.count, 60)
        XCTAssertTrue(mock.addedRequests.contains { $0.identifier == NotificationScheduler.keepAliveIdentifier })
    }

    func testMorningOfDeadlineZeroMinuteOffsetIsScheduled() async {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let mock = MockNotificationCenterClient()
        let scheduler = NotificationScheduler(client: mock, calendar: calendar)

        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 8, minute: 0))!
        let deadline = calendar.date(from: DateComponents(year: 2026, month: 12, day: 12, hour: 18, minute: 0))!

        let item = SubscriptionItem(
            name: "Spotify",
            amount: Decimal(string: "11.99")!,
            status: .active,
            billingPlatform: .directWeb,
            nextRenewalDate: deadline,
            reminderOffsetsMinutes: [0]
        )

        let count = await scheduler.rescheduleAll(
            for: [item],
            deliveryHour: 9,
            deliveryMinute: 0,
            isPro: false,
            referenceDate: now
        )

        XCTAssertEqual(count, 1)
        XCTAssertEqual(mock.addedRequests.count, 1)
        XCTAssertTrue(mock.addedRequests[0].identifier.hasSuffix(".0"))
        if let trigger = mock.addedRequests[0].trigger as? UNCalendarNotificationTrigger {
            XCTAssertEqual(trigger.dateComponents.day, 12)
            XCTAssertEqual(trigger.dateComponents.hour, 9)
            XCTAssertEqual(trigger.dateComponents.minute, 0)
        } else {
            XCTFail("Expected UNCalendarNotificationTrigger")
        }
    }
}
