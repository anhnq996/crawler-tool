import Foundation
import UserNotifications

public protocol CNNotificationCenterClient {
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
    func authorizationStatus() async -> UNAuthorizationStatus
    func pendingNotificationRequests() async -> [UNNotificationRequest]
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
}

public final class SystemCNNotificationCenterClient: CNNotificationCenterClient {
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

public struct BabyReminderScheduleInput: Hashable, Sendable {
    public let babyID: UUID
    public let babyName: String
    public let isPro: Bool
    public let feedReminderEnabled: Bool
    public let feedIntervalHours: Double
    public let lastFeedAt: Date?
    public let napReminderEnabled: Bool
    public let napLeadMinutes: Int
    public let lastSleepEndedAt: Date?
    public let isCurrentlySleeping: Bool
    public let wakeWindowMaxMinutes: Int

    public init(
        babyID: UUID,
        babyName: String,
        isPro: Bool,
        feedReminderEnabled: Bool,
        feedIntervalHours: Double,
        lastFeedAt: Date?,
        napReminderEnabled: Bool,
        napLeadMinutes: Int,
        lastSleepEndedAt: Date?,
        isCurrentlySleeping: Bool,
        wakeWindowMaxMinutes: Int
    ) {
        self.babyID = babyID
        self.babyName = babyName
        self.isPro = isPro
        self.feedReminderEnabled = feedReminderEnabled
        self.feedIntervalHours = feedIntervalHours
        self.lastFeedAt = lastFeedAt
        self.napReminderEnabled = napReminderEnabled
        self.napLeadMinutes = napLeadMinutes
        self.lastSleepEndedAt = lastSleepEndedAt
        self.isCurrentlySleeping = isCurrentlySleeping
        self.wakeWindowMaxMinutes = wakeWindowMaxMinutes
    }
}

public final class BabyNotificationScheduler {
    public static let shared = BabyNotificationScheduler()
    public static let identifierPrefix = "cribnote.reminder."
    public static let feedIdentifierPrefix = "cribnote.reminder.feed."
    public static let napIdentifierPrefix = "cribnote.reminder.nap."
    public static let testIdentifierPrefix = "cribnote.reminder.test."

    private let client: CNNotificationCenterClient

    public init(client: CNNotificationCenterClient = SystemCNNotificationCenterClient()) {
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

    public func cancelAllReminders() async {
        let pending = await client.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(Self.identifierPrefix) }
        if !ids.isEmpty {
            client.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    private func cancelScheduledBabyReminders() async {
        let pending = await client.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter {
            $0.hasPrefix(Self.identifierPrefix) && !$0.hasPrefix(Self.testIdentifierPrefix)
        }
        if !ids.isEmpty {
            client.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    @discardableResult
    public func reschedule(
        input: BabyReminderScheduleInput,
        now: Date = Date(),
        locale: Locale = L10n.activeLocale
    ) async -> Int {
        await cancelScheduledBabyReminders()

        guard input.isPro else { return 0 }

        var scheduledCount = 0

        if input.feedReminderEnabled, let lastFeedAt = input.lastFeedAt {
            let clampedHours = min(AppConstants.maxFeedReminderHours, max(AppConstants.minFeedReminderHours, input.feedIntervalHours))
            let targetDate = lastFeedAt.addingTimeInterval(clampedHours * 3600.0)
            let delay = targetDate.timeIntervalSince(now)
            if delay >= 30 {
                let content = UNMutableNotificationContent()
                content.title = L10n.tr("Feeding Reminder · %@", locale: locale, arguments: [input.babyName])
                content.body = L10n.tr("It has been %.1f hours since %@'s last logged feed. Tap to start Left/Right nursing or log a bottle.", locale: locale, arguments: [clampedHours, input.babyName])
                content.sound = .default
                content.userInfo = [
                    "deepLink": AppConstants.deepLinkDashboardURL.absoluteString,
                    "reminderType": "feed",
                    "babyID": input.babyID.uuidString
                ]

                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "\(Self.feedIdentifierPrefix)\(input.babyID.uuidString)",
                    content: content,
                    trigger: trigger
                )
                if (try? await client.add(request)) != nil {
                    scheduledCount += 1
                }
            }
        }

        if input.napReminderEnabled, !input.isCurrentlySleeping, let lastSleepEnd = input.lastSleepEndedAt {
            let leadMins = min(AppConstants.maxNapLeadMinutes, max(AppConstants.minNapLeadMinutes, input.napLeadMinutes))
            let targetOffsetMinutes = max(15, input.wakeWindowMaxMinutes - leadMins)
            let targetDate = lastSleepEnd.addingTimeInterval(Double(targetOffsetMinutes) * 60.0)
            let delay = targetDate.timeIntervalSince(now)
            if delay >= 30 {
                let content = UNMutableNotificationContent()
                content.title = L10n.tr("Nap Window Approaching · %@", locale: locale, arguments: [input.babyName])
                content.body = L10n.tr("%@ is approaching the end of a %lld-minute wake window. Start wind-down before overtiredness sets in.", locale: locale, arguments: [input.babyName, input.wakeWindowMaxMinutes])
                content.sound = .default
                content.userInfo = [
                    "deepLink": AppConstants.deepLinkDashboardURL.absoluteString,
                    "reminderType": "nap",
                    "babyID": input.babyID.uuidString
                ]

                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "\(Self.napIdentifierPrefix)\(input.babyID.uuidString)",
                    content: content,
                    trigger: trigger
                )
                if (try? await client.add(request)) != nil {
                    scheduledCount += 1
                }
            }
        }

        return scheduledCount
    }

    public func scheduleTestNotification(babyName: String, locale: Locale = L10n.activeLocale) async throws {
        let content = UNMutableNotificationContent()
        content.title = L10n.tr("CribNote Reminder Ready", locale: locale)
        content.body = L10n.tr("Feed and wake-window alerts are active on this device for %@.", locale: locale, arguments: [babyName])
        content.sound = .default
        content.userInfo = [
            "deepLink": AppConstants.deepLinkDashboardURL.absoluteString,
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
