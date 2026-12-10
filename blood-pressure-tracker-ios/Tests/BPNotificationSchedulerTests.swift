import UserNotifications
import XCTest
@testable import BloodPressureTracker

final class MockBPNotificationCenterClient: BPNotificationCenterClient {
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

final class BPNotificationSchedulerTests: XCTestCase {
    func testMorningEveningAndMedicationRemindersWithDeepLink() async {
        let mock = MockBPNotificationCenterClient()
        let scheduler = BPNotificationScheduler(client: mock)

        let schedule = BPReminderSchedule(
            morningEnabled: true,
            morningHour: 8,
            morningMinute: 15,
            eveningEnabled: true,
            eveningHour: 20,
            eveningMinute: 30,
            medicationEnabled: true,
            medicationHour: 9,
            medicationMinute: 0,
            medicationLabel: "Lisinopril 10mg"
        )

        let count = await scheduler.reschedule(schedule: schedule, locale: Locale(identifier: "en"))
        XCTAssertEqual(count, 3)
        XCTAssertEqual(mock.addedRequests.count, 3)

        let morning = mock.addedRequests.first { $0.identifier == BPNotificationScheduler.morningIdentifier }
        XCTAssertNotNil(morning)
        XCTAssertEqual(morning?.content.userInfo["deepLink"] as? String, "pulselog://log")
        if let trigger = morning?.trigger as? UNCalendarNotificationTrigger {
            XCTAssertTrue(trigger.repeats)
            XCTAssertEqual(trigger.dateComponents.hour, 8)
            XCTAssertEqual(trigger.dateComponents.minute, 15)
        } else {
            XCTFail("Expected repeating UNCalendarNotificationTrigger for morning reminder")
        }

        let evening = mock.addedRequests.first { $0.identifier == BPNotificationScheduler.eveningIdentifier }
        XCTAssertNotNil(evening)
        if let trigger = evening?.trigger as? UNCalendarNotificationTrigger {
            XCTAssertTrue(trigger.repeats)
            XCTAssertEqual(trigger.dateComponents.hour, 20)
            XCTAssertEqual(trigger.dateComponents.minute, 30)
        } else {
            XCTFail("Expected repeating UNCalendarNotificationTrigger for evening reminder")
        }

        let medication = mock.addedRequests.first { $0.identifier == BPNotificationScheduler.medicationIdentifier }
        XCTAssertNotNil(medication)
        XCTAssertTrue(medication?.content.body.contains("Lisinopril 10mg") == true)
        XCTAssertEqual(medication?.content.userInfo["deepLink"] as? String, "pulselog://log")
    }

    func testDisablingRemindersClearsPreviousPendingRequests() async {
        let mock = MockBPNotificationCenterClient()
        let scheduler = BPNotificationScheduler(client: mock)

        let initial = BPReminderSchedule(morningEnabled: true, eveningEnabled: true, medicationEnabled: false)
        let firstCount = await scheduler.reschedule(schedule: initial, locale: Locale(identifier: "en"))
        XCTAssertEqual(firstCount, 2)

        let cleared = BPReminderSchedule(morningEnabled: false, eveningEnabled: false, medicationEnabled: false)
        let secondCount = await scheduler.reschedule(schedule: cleared, locale: Locale(identifier: "en"))
        XCTAssertEqual(secondCount, 0)
        XCTAssertTrue(mock.addedRequests.isEmpty)
        XCTAssertTrue(mock.removedIdentifiers.contains(BPNotificationScheduler.morningIdentifier))
        XCTAssertTrue(mock.removedIdentifiers.contains(BPNotificationScheduler.eveningIdentifier))
    }

    func testScheduleTestNotificationContainsDeepLink() async throws {
        let mock = MockBPNotificationCenterClient()
        let scheduler = BPNotificationScheduler(client: mock)

        try await scheduler.scheduleTestNotification(locale: Locale(identifier: "en"))
        XCTAssertEqual(mock.addedRequests.count, 1)
        let request = try XCTUnwrap(mock.addedRequests.first)
        XCTAssertTrue(request.identifier.hasPrefix(BPNotificationScheduler.testIdentifierPrefix))
        XCTAssertEqual(request.content.userInfo["deepLink"] as? String, "pulselog://log")

        // Rescheduling repeating reminders must not cancel a pending 3-second test notification
        let schedule = BPReminderSchedule(morningEnabled: true, eveningEnabled: false, medicationEnabled: false)
        let count = await scheduler.reschedule(schedule: schedule, locale: Locale(identifier: "en"))
        XCTAssertEqual(count, 1)
        XCTAssertTrue(mock.addedRequests.contains { $0.identifier == request.identifier })
        XCTAssertTrue(mock.addedRequests.contains { $0.identifier == BPNotificationScheduler.morningIdentifier })
    }
}
