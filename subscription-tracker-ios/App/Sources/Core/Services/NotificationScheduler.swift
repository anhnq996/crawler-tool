import Foundation
import UserNotifications

public protocol NotificationCenterClient {
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
    func authorizationStatus() async -> UNAuthorizationStatus
    func pendingNotificationRequests() async -> [UNNotificationRequest]
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
}

public final class SystemNotificationCenterClient: NotificationCenterClient {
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

public final class NotificationScheduler {
    public static let shared = NotificationScheduler()
    public static let maxScheduledNotifications = 60
    public static let maxRegularSlotsWhenKeepAliveNeeded = 59
    public static let identifierPrefix = "kanso.reminder."
    public static let keepAliveIdentifier = "kanso.reminder.keepalive"

    private let client: NotificationCenterClient
    private let calendar: Calendar

    public init(
        client: NotificationCenterClient = SystemNotificationCenterClient(),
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

    public func cancelAllNotifications() async {
        let pending = await client.pendingNotificationRequests()
        let ids = pending
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.identifierPrefix) }
        if !ids.isEmpty {
            client.removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    @discardableResult
    public func rescheduleAll(
        for items: [SubscriptionItem],
        deliveryHour: Int,
        deliveryMinute: Int,
        isPro: Bool,
        referenceDate: Date = .now
    ) async -> Int {
        await cancelAllNotifications()

        struct Candidate {
            let identifier: String
            let itemID: UUID
            let isTrial: Bool
            let isUrgentTrial: Bool
            let fireDate: Date
            let title: String
            let body: String
        }

        let clampedHour = max(0, min(23, deliveryHour))
        let clampedMinute = max(0, min(59, deliveryMinute))
        var candidates: [Candidate] = []

        for item in items {
            guard item.status == .trial || item.status == .active else { continue }
            let deadline = item.cancelDeadlineDate
            guard deadline > referenceDate else { continue }

            let sortedOffsets = Array(Set(item.reminderOffsetsMinutes.filter { $0 >= 0 })).sorted()
            let activeOffsets: [Int]
            if item.status == .trial {
                activeOffsets = sortedOffsets.isEmpty ? [120, 1440, 4320] : Array(sortedOffsets.prefix(5))
            } else {
                let fallback = sortedOffsets.isEmpty ? [1440] : sortedOffsets
                activeOffsets = isPro ? Array(fallback.prefix(5)) : Array(fallback.prefix(1))
            }

            let formattedAmount = CurrencyFormatting.format(
                item.amount,
                currencyCode: item.currencyCode,
                locale: L10n.activeLocale
            )
            let isUrgentTrial = item.status == .trial && deadline.timeIntervalSince(referenceDate) <= 72 * 3600

            for offsetMinutes in activeOffsets {
                guard let fireDate = computeFireDate(
                    deadline: deadline,
                    offsetMinutes: offsetMinutes,
                    deliveryHour: clampedHour,
                    deliveryMinute: clampedMinute,
                    referenceDate: referenceDate
                ) else {
                    continue
                }

                let (title, body) = buildNotificationCopy(
                    item: item,
                    offsetMinutes: offsetMinutes,
                    formattedAmount: formattedAmount
                )

                candidates.append(
                    Candidate(
                        identifier: "\(Self.identifierPrefix)\(item.id.uuidString).\(offsetMinutes)",
                        itemID: item.id,
                        isTrial: item.status == .trial,
                        isUrgentTrial: isUrgentTrial,
                        fireDate: fireDate,
                        title: title,
                        body: body
                    )
                )
            }
        }

        candidates.sort { lhs, rhs in
            if lhs.isUrgentTrial != rhs.isUrgentTrial {
                return lhs.isUrgentTrial
            }
            if lhs.fireDate != rhs.fireDate {
                return lhs.fireDate < rhs.fireDate
            }
            if lhs.isTrial != rhs.isTrial {
                return lhs.isTrial
            }
            return lhs.identifier < rhs.identifier
        }

        let needsKeepAlive = candidates.count > Self.maxRegularSlotsWhenKeepAliveNeeded
        let selectedCandidates = needsKeepAlive
            ? Array(candidates.prefix(Self.maxRegularSlotsWhenKeepAliveNeeded))
            : candidates

        var scheduledCount = 0

        for candidate in selectedCandidates {
            let content = UNMutableNotificationContent()
            content.title = candidate.title
            content.body = candidate.body
            content.sound = .default
            content.userInfo = [
                "itemID": candidate.itemID.uuidString,
                "deepLink": AppConstants.deepLinkURL(forItemID: candidate.itemID).absoluteString
            ]

            let triggerDate = calendar.dateComponents(
                [.year, .month, .day, .hour, .minute, .second],
                from: candidate.fireDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: triggerDate, repeats: false)
            let request = UNNotificationRequest(
                identifier: candidate.identifier,
                content: content,
                trigger: trigger
            )

            do {
                try await client.add(request)
                scheduledCount += 1
            } catch {
                continue
            }
        }

        if needsKeepAlive, let lastScheduled = selectedCandidates.last {
            let keepAliveDate = max(
                referenceDate.addingTimeInterval(3600),
                lastScheduled.fireDate.addingTimeInterval(3600)
            )
            let content = UNMutableNotificationContent()
            content.title = L10n.tr("Keep your reminders active")
            content.body = L10n.tr("Open Kanso to schedule your upcoming subscription and free trial alerts.")
            content.sound = .default

            let triggerDate = calendar.dateComponents(
                [.year, .month, .day, .hour, .minute, .second],
                from: keepAliveDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: triggerDate, repeats: false)
            let request = UNNotificationRequest(
                identifier: Self.keepAliveIdentifier,
                content: content,
                trigger: trigger
            )
            do {
                try await client.add(request)
                scheduledCount += 1
            } catch {
                // Non-fatal
            }
        }

        return scheduledCount
    }

    public func scheduleTestNotification() async throws {
        let content = UNMutableNotificationContent()
        content.title = L10n.tr("Kanso Reminder Test")
        content.body = L10n.tr("Your free trial and renewal alerts are working cleanly on this device.")
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)
        let request = UNNotificationRequest(
            identifier: "\(Self.identifierPrefix)test.\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        try await client.add(request)
    }

    private func computeFireDate(
        deadline: Date,
        offsetMinutes: Int,
        deliveryHour: Int,
        deliveryMinute: Int,
        referenceDate: Date
    ) -> Date? {
        if offsetMinutes == 0 {
            if let preferred = calendar.date(
                bySettingHour: deliveryHour,
                minute: deliveryMinute,
                second: 0,
                of: deadline
            ), preferred > referenceDate, preferred < deadline {
                return preferred
            }
            return nil
        }

        let exactOffsetDate = deadline.addingTimeInterval(-TimeInterval(offsetMinutes) * 60.0)

        if offsetMinutes < 1440 {
            return exactOffsetDate > referenceDate ? exactOffsetDate : nil
        }

        let offsetDays = offsetMinutes / 1440
        if let targetDay = calendar.date(byAdding: .day, value: -offsetDays, to: deadline),
           let preferred = calendar.date(
               bySettingHour: deliveryHour,
               minute: deliveryMinute,
               second: 0,
               of: targetDay
           ),
           preferred > referenceDate,
           preferred < deadline {
            return preferred
        }

        return exactOffsetDate > referenceDate ? exactOffsetDate : nil
    }

    private func buildNotificationCopy(
        item: SubscriptionItem,
        offsetMinutes: Int,
        formattedAmount: String
    ) -> (title: String, body: String) {
        if item.status == .trial {
            if offsetMinutes == 0 {
                let title = L10n.tr("Free trial deadline today: %@", item.name)
                let body = item.billingPlatform.requires24HourEarlyCancel
                    ? L10n.tr("Cancel now to avoid a %@ charge (App Store & Google Play require 24h notice).", formattedAmount)
                    : L10n.tr("Cancel before the deadline to avoid a %@ charge.", formattedAmount)
                return (title, body)
            } else if offsetMinutes <= 180 {
                let hours = max(1, offsetMinutes / 60)
                let title = L10n.tr("Free trial deadline in %lldh: %@", hours, item.name)
                let body = item.billingPlatform.requires24HourEarlyCancel
                    ? L10n.tr("Cancel now to avoid a %@ charge (App Store & Google Play require 24h notice).", formattedAmount)
                    : L10n.tr("Cancel before the deadline to avoid a %@ charge.", formattedAmount)
                return (title, body)
            } else if offsetMinutes <= 1440 {
                let title = L10n.tr("Trial deadline tomorrow: %@", item.name)
                let body = L10n.tr("Review or cancel before it converts to %@.", formattedAmount)
                return (title, body)
            } else {
                let days = max(2, offsetMinutes / 1440)
                let title = L10n.tr("Trial deadline in %lld days: %@", days, item.name)
                let body = L10n.tr("Would renew at %@. Tap to open the cancel guide.", formattedAmount)
                return (title, body)
            }
        } else {
            if offsetMinutes == 0 {
                let title = L10n.tr("Renews today: %@", item.name)
                let body = L10n.tr("Upcoming charge of %@.", formattedAmount)
                return (title, body)
            } else if offsetMinutes <= 1440 {
                let title = L10n.tr("Renews tomorrow: %@", item.name)
                let body = L10n.tr("Upcoming charge of %@.", formattedAmount)
                return (title, body)
            } else {
                let days = max(2, offsetMinutes / 1440)
                let title = L10n.tr("Renews in %lld days: %@", days, item.name)
                let body = L10n.tr("Upcoming charge of %@.", formattedAmount)
                return (title, body)
            }
        }
    }
}
