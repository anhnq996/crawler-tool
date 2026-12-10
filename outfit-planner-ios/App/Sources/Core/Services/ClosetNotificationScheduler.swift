import Foundation
import UserNotifications

public protocol ClosetNotificationCenterClient {
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
    func authorizationStatus() async -> UNAuthorizationStatus
    func pendingNotificationRequests() async -> [UNNotificationRequest]
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
}

public final class SystemClosetNotificationCenterClient: ClosetNotificationCenterClient {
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

/// Schedules ClosetCraft's daily morning outfit planning reminder with `closetcraft://today` deep-linking
/// and live `L10n` localization.
public final class ClosetNotificationScheduler {
    public static let shared = ClosetNotificationScheduler()
    public static let morningReminderIdentifier = "closetcraft.reminder.morning"
    public static let testNotificationIdentifier = "closetcraft.reminder.test"

    private let client: ClosetNotificationCenterClient

    public init(client: ClosetNotificationCenterClient = SystemClosetNotificationCenterClient()) {
        self.client = client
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

    public func cancelMorningReminder() {
        client.removePendingNotificationRequests(withIdentifiers: [Self.morningReminderIdentifier])
    }

    public func cancelAllNotifications() async {
        let pending = await client.pendingNotificationRequests()
        let ids = pending
            .map(\.identifier)
            .filter { $0.hasPrefix("closetcraft.reminder.") }
        if !ids.isEmpty {
            client.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    @discardableResult
    public func scheduleMorningReminder(
        hour: Int,
        minute: Int,
        plannedOutfitName: String? = nil,
        locale: Locale = L10n.activeLocale
    ) async -> Bool {
        cancelMorningReminder()

        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional || status == .ephemeral else {
            return false
        }

        let clampedHour = max(0, min(23, hour))
        let clampedMinute = max(0, min(59, minute))

        var components = DateComponents()
        components.hour = clampedHour
        components.minute = clampedMinute

        let content = UNMutableNotificationContent()
        content.title = L10n.tr("Time to plan today's look", locale: locale)
        if let plannedOutfitName, !plannedOutfitName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            content.body = L10n.tr(
                "Today's planned outfit: %@. Tap to review or log your wear.",
                locale: locale,
                arguments: [plannedOutfitName]
            )
        } else {
            content.body = L10n.tr(
                "Open ClosetCraft to pick or generate a fresh outfit in seconds.",
                locale: locale
            )
        }
        content.sound = .default
        content.userInfo = [
            "deepLink": AppConstants.deepLinkTodayURL.absoluteString
        ]

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(
            identifier: Self.morningReminderIdentifier,
            content: content,
            trigger: trigger
        )

        do {
            try await client.add(request)
            return true
        } catch {
            return false
        }
    }

    @discardableResult
    public func sendTestNotification(locale: Locale = L10n.activeLocale) async -> Bool {
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional || status == .ephemeral else {
            return false
        }

        let content = UNMutableNotificationContent()
        content.title = L10n.tr("ClosetCraft Morning Reminder", locale: locale)
        content.body = L10n.tr("Your morning outfit alerts are ready. Tap to jump to Today's Plan.", locale: locale)
        content.sound = .default
        content.userInfo = [
            "deepLink": AppConstants.deepLinkTodayURL.absoluteString
        ]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 2, repeats: false)
        let request = UNNotificationRequest(
            identifier: Self.testNotificationIdentifier,
            content: content,
            trigger: trigger
        )

        do {
            try await client.add(request)
            return true
        } catch {
            return false
        }
    }
}
