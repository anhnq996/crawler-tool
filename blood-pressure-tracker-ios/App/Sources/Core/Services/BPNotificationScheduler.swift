import Foundation
import UserNotifications

public protocol BPNotificationCenterClient {
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
    func authorizationStatus() async -> UNAuthorizationStatus
    func pendingNotificationRequests() async -> [UNNotificationRequest]
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
}

public final class SystemBPNotificationCenterClient: BPNotificationCenterClient {
    private let center: UNUserNotificationCenter

    public init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    public func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        try await center.requestAuthorization(options: options)
    }

    public func authorizationStatus() async -> UNAuthorizationStatus {
        let settings = await center.notificationSettings()
        return settings.authorizationStatus
    }

    public func pendingNotificationRequests() async -> [UNNotificationRequest] {
        await center.pendingNotificationRequests()
    }

    public func add(_ request: UNNotificationRequest) async throws {
        try await center.add(request)
    }

    public func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }
}

public struct BPReminderSchedule: Hashable, Sendable {
    public var morningEnabled: Bool
    public var morningHour: Int
    public var morningMinute: Int
    public var eveningEnabled: Bool
    public var eveningHour: Int
    public var eveningMinute: Int
    public var medicationEnabled: Bool
    public var medicationHour: Int
    public var medicationMinute: Int
    public var medicationLabel: String

    public init(
        morningEnabled: Bool = false,
        morningHour: Int = 8,
        morningMinute: Int = 0,
        eveningEnabled: Bool = false,
        eveningHour: Int = 20,
        eveningMinute: Int = 0,
        medicationEnabled: Bool = false,
        medicationHour: Int = 8,
        medicationMinute: Int = 30,
        medicationLabel: String = ""
    ) {
        self.morningEnabled = morningEnabled
        self.morningHour = max(0, min(23, morningHour))
        self.morningMinute = max(0, min(59, morningMinute))
        self.eveningEnabled = eveningEnabled
        self.eveningHour = max(0, min(23, eveningHour))
        self.eveningMinute = max(0, min(59, eveningMinute))
        self.medicationEnabled = medicationEnabled
        self.medicationHour = max(0, min(23, medicationHour))
        self.medicationMinute = max(0, min(59, medicationMinute))
        self.medicationLabel = medicationLabel.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public final class BPNotificationScheduler {
    public static let shared = BPNotificationScheduler()
    public static let identifierPrefix = "pulselog.reminder."
    public static let testIdentifierPrefix = "pulselog.reminder.test."
    public static let morningIdentifier = "pulselog.reminder.morning"
    public static let eveningIdentifier = "pulselog.reminder.evening"
    public static let medicationIdentifier = "pulselog.reminder.medication"

    private let client: BPNotificationCenterClient
    private let calendar: Calendar

    public init(
        client: BPNotificationCenterClient = SystemBPNotificationCenterClient(),
        calendar: Calendar = .current
    ) {
        self.client = client
        self.calendar = calendar
    }

    public func requestAuthorization() async -> Bool {
        do {
            return try await client.requestAuthorization(options: [.alert, .badge, .sound])
        } catch {
            return false
        }
    }

    public func authorizationStatus() async -> UNAuthorizationStatus {
        await client.authorizationStatus()
    }

    public func cancelAllReminders() async {
        let pending = await client.pendingNotificationRequests()
        let ids = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.identifierPrefix) }
        if !ids.isEmpty {
            client.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    private func cancelScheduledRepeatingReminders() async {
        let pending = await client.pendingNotificationRequests()
        let ids = pending
            .map(\.identifier)
            .filter {
                $0.hasPrefix(Self.identifierPrefix) && !$0.hasPrefix(Self.testIdentifierPrefix)
            }
        if !ids.isEmpty {
            client.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    @discardableResult
    public func reschedule(
        schedule: BPReminderSchedule,
        locale: Locale = L10n.activeLocale
    ) async -> Int {
        await cancelScheduledRepeatingReminders()

        var scheduledCount = 0

        if schedule.morningEnabled {
            let content = UNMutableNotificationContent()
            content.title = L10n.tr("Morning Blood Pressure Check", locale: locale)
            content.body = L10n.tr("Sit quietly for 5 minutes and log your morning reading in PulseLog.", locale: locale)
            content.sound = .default
            content.userInfo = [
                "deepLink": AppConstants.deepLinkLogURL.absoluteString,
                "reminderType": "morning"
            ]

            var dateComponents = DateComponents()
            dateComponents.calendar = calendar
            dateComponents.hour = max(0, min(23, schedule.morningHour))
            dateComponents.minute = max(0, min(59, schedule.morningMinute))

            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
            let request = UNNotificationRequest(
                identifier: Self.morningIdentifier,
                content: content,
                trigger: trigger
            )

            if (try? await client.add(request)) != nil {
                scheduledCount += 1
            }
        }

        if schedule.eveningEnabled {
            let content = UNMutableNotificationContent()
            content.title = L10n.tr("Evening Blood Pressure Check", locale: locale)
            content.body = L10n.tr("Time for your evening reading to keep your morning vs. evening trend accurate.", locale: locale)
            content.sound = .default
            content.userInfo = [
                "deepLink": AppConstants.deepLinkLogURL.absoluteString,
                "reminderType": "evening"
            ]

            var dateComponents = DateComponents()
            dateComponents.calendar = calendar
            dateComponents.hour = max(0, min(23, schedule.eveningHour))
            dateComponents.minute = max(0, min(59, schedule.eveningMinute))

            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
            let request = UNNotificationRequest(
                identifier: Self.eveningIdentifier,
                content: content,
                trigger: trigger
            )

            if (try? await client.add(request)) != nil {
                scheduledCount += 1
            }
        }

        if schedule.medicationEnabled {
            let content = UNMutableNotificationContent()
            content.title = L10n.tr("Medication Reminder", locale: locale)
            let trimmedMed = schedule.medicationLabel.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmedMed.isEmpty {
                content.body = L10n.tr("Remember to take your blood pressure medication and log a note in PulseLog.", locale: locale)
            } else {
                content.body = L10n.tr("Time for %@. Tap to log your reading or medication note.", locale: locale, arguments: [trimmedMed])
            }
            content.sound = .default
            content.userInfo = [
                "deepLink": AppConstants.deepLinkLogURL.absoluteString,
                "reminderType": "medication"
            ]

            var dateComponents = DateComponents()
            dateComponents.calendar = calendar
            dateComponents.hour = max(0, min(23, schedule.medicationHour))
            dateComponents.minute = max(0, min(59, schedule.medicationMinute))

            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
            let request = UNNotificationRequest(
                identifier: Self.medicationIdentifier,
                content: content,
                trigger: trigger
            )

            if (try? await client.add(request)) != nil {
                scheduledCount += 1
            }
        }

        return scheduledCount
    }

    public func scheduleTestNotification(locale: Locale = L10n.activeLocale) async throws {
        let content = UNMutableNotificationContent()
        content.title = L10n.tr("PulseLog Reminder Test", locale: locale)
        content.body = L10n.tr("Your blood pressure and medication reminders are ready on this device.", locale: locale)
        content.sound = .default
        content.userInfo = [
            "deepLink": AppConstants.deepLinkLogURL.absoluteString,
            "reminderType": "test"
        ]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        let request = UNNotificationRequest(
            identifier: "\(Self.testIdentifierPrefix)\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        try await client.add(request)
    }
}
