import SafariServices
import SwiftData
import SwiftUI
import WidgetKit

// MARK: - In-App Safari Sheet

struct SafariView: UIViewControllerRepresentable {
    let url: URL

    static func sanitizedWebURL(from rawString: String) -> URL? {
        let trimmed = rawString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let candidate: String
        if trimmed.contains("://") {
            candidate = trimmed
        } else if trimmed.contains(".") && !trimmed.contains(" ") {
            candidate = "https://\(trimmed)"
        } else {
            return nil
        }

        guard let parsed = URL(string: candidate),
              let scheme = parsed.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = parsed.host, !host.isEmpty else {
            return nil
        }
        return parsed
    }

    private var safeURL: URL {
        if let scheme = url.scheme?.lowercased(),
           (scheme == "http" || scheme == "https"),
           let host = url.host, !host.isEmpty {
            return url
        }
        return AppConstants.privacyPolicyURL
    }

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let config = SFSafariViewController.Configuration()
        config.entersReaderIfAvailable = false
        let vc = SFSafariViewController(url: safeURL, configuration: config)
        vc.preferredControlTintColor = UIColor(hex: "#1D4ED8")
        return vc
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

// MARK: - FX Rate Snapshot Date Formatting

enum FXDateFormatting {
    private static let isoParser: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.calendar = Calendar(identifier: .gregorian)
        df.dateFormat = "yyyy-MM-dd"
        return df
    }()

    static func formattedRatesAsOfDate(locale: Locale) -> String {
        guard let date = isoParser.date(from: CurrencyConverter.ratesAsOfDateString) else {
            return CurrencyConverter.ratesAsOfDateString
        }
        return date.formatted(.dateTime.month(.abbreviated).year().locale(locale))
    }
}

// MARK: - Sync Coordinator (SwiftData -> WidgetSnapshot + Notifications)

@MainActor
enum SubWardSyncService {
    private static var pendingRescheduleTask: Task<Void, Never>?

    static func syncAll(
        items: [SubscriptionItem],
        preferences: AppPreferences,
        isPro: Bool,
        modelContext: ModelContext? = nil
    ) {
        let now = Date()
        let activeItemsSnapshot: [SubscriptionItem]
        if let modelContext {
            let descriptor = FetchDescriptor<SubscriptionItem>(
                sortBy: [SortDescriptor(\.nextRenewalDate)]
            )
            activeItemsSnapshot = (try? modelContext.fetch(descriptor)) ?? items
        } else {
            activeItemsSnapshot = items
        }

        var didMutate = false
        for item in activeItemsSnapshot {
            if item.advanceOrConvertIfNeeded(referenceDate: now) {
                didMutate = true
            }
        }
        if didMutate {
            try? modelContext?.save()
        }

        // Build WidgetSnapshot
        let activeAndTrials = activeItemsSnapshot.filter { $0.status == .active || $0.status == .trial }
        let activeOnly = activeItemsSnapshot.filter { $0.status == .active }
        let trialsOnly = activeItemsSnapshot.filter { $0.status == .trial }

        let converter = CurrencyConverter.shared
        let baseCurrency = preferences.baseCurrencyCode
        let overrides = preferences.manualFXOverrides

        let monthlyTotal = activeOnly.reduce(Decimal(0)) { partial, item in
            partial + converter.convert(item.monthlyNormalizedAmount, from: item.currencyCode, to: baseCurrency, overrides: overrides)
        }
        let yearlyTotal = activeOnly.reduce(Decimal(0)) { partial, item in
            partial + converter.convert(item.yearlyNormalizedAmount, from: item.currencyCode, to: baseCurrency, overrides: overrides)
        }

        let sortedUpcoming = activeAndTrials
            .sorted { $0.cancelDeadlineDate < $1.cancelDeadlineDate }
            .prefix(5)
            .map { item in
                WidgetUpcomingItem(
                    id: item.id,
                    name: item.name,
                    amountFormatted: CurrencyFormatting.format(
                        item.amount,
                        currencyCode: item.currencyCode,
                        locale: preferences.effectiveLocale
                    ),
                    brandColorHex: item.brandColorHex,
                    iconSymbol: item.iconSymbol,
                    monogram: item.monogram,
                    isTrial: item.status == .trial,
                    deadlineDate: item.cancelDeadlineDate,
                    daysRemaining: item.daysUntilDeadline(relativeTo: now),
                    hoursRemaining: item.hoursUntilDeadline(relativeTo: now),
                    urgencyRaw: item.urgencyLevel(relativeTo: now).rawValue
                )
            }

        let snapshot = WidgetSnapshot(
            updatedAt: now,
            isPro: isPro,
            baseCurrencyCode: baseCurrency,
            monthlyTotalFormatted: CurrencyFormatting.format(
                monthlyTotal,
                currencyCode: baseCurrency,
                locale: preferences.effectiveLocale
            ),
            yearlyTotalFormatted: CurrencyFormatting.format(
                yearlyTotal,
                currencyCode: baseCurrency,
                locale: preferences.effectiveLocale
            ),
            activeCount: activeOnly.count,
            trialCount: trialsOnly.count,
            upcomingItems: Array(sortedUpcoming)
        )

        WidgetSnapshotStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()

        let scheduler = NotificationScheduler()
        let hour = preferences.reminderHour
        let minute = preferences.reminderMinute
        pendingRescheduleTask?.cancel()
        pendingRescheduleTask = Task {
            guard !Task.isCancelled else { return }
            _ = await scheduler.rescheduleAll(
                for: activeItemsSnapshot,
                deliveryHour: hour,
                deliveryMinute: minute,
                isPro: isPro,
                referenceDate: now
            )
        }
    }
}

// MARK: - Localized UI Display Helpers

extension BillingPlatform {
    var displayName: String {
        localizedTitle
    }
}

extension SubscriptionStatus {
    var displayName: String {
        localizedTitle
    }
}

extension BillingCycle {
    var localizedDisplayName: String {
        localizedTitle
    }
}

extension ServiceCategory {
    var localizedDisplayName: String {
        localizedTitle
    }

    var accentColor: Color {
        Color(hex: accentHex)
    }
}

enum ReminderOffsetOption: Int, CaseIterable, Identifiable {
    case sevenDays = 10080
    case threeDays = 4320
    case oneDay = 1440
    case twoHours = 120
    case morningOf = 0

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .sevenDays: return L10n.tr("7 days before")
        case .threeDays: return L10n.tr("3 days before")
        case .oneDay: return L10n.tr("24 hours before")
        case .twoHours: return L10n.tr("2 hours before")
        case .morningOf: return L10n.tr("Morning of deadline")
        }
    }
}

// MARK: - App Navigation Route State

@MainActor
@Observable
final class AppRouter {
    enum Tab: String, Hashable, CaseIterable {
        case radar
        case calendar
        case insights
        case settings
    }

    enum QuickAddMode: String, Hashable {
        case catalog
        case scanner
        case custom
    }

    enum ActiveSheet: Identifiable, Hashable {
        case quickAdd(QuickAddMode)
        case paywall
        case cancel(UUID)
        case detail(UUID)

        var id: String {
            switch self {
            case .quickAdd(let mode): return "quickAdd_\(mode.rawValue)"
            case .paywall: return "paywall"
            case .cancel(let uuid): return "cancel_\(uuid.uuidString)"
            case .detail(let uuid): return "detail_\(uuid.uuidString)"
            }
        }
    }

    var selectedTab: Tab = .radar
    var quickAddInitialMode: QuickAddMode = .catalog
    var activeSheet: ActiveSheet? = nil

    var showQuickAdd: Bool {
        get {
            if case .quickAdd = activeSheet { return true }
            return false
        }
        set {
            if newValue {
                activeSheet = .quickAdd(quickAddInitialMode)
            } else if case .quickAdd = activeSheet {
                activeSheet = nil
            }
        }
    }

    var showPaywall: Bool {
        get {
            if case .paywall = activeSheet { return true }
            return false
        }
        set {
            if newValue {
                activeSheet = .paywall
            } else if case .paywall = activeSheet {
                activeSheet = nil
            }
        }
    }

    var activeDetailItemID: UUID? {
        get {
            if case .detail(let id) = activeSheet { return id }
            return nil
        }
        set {
            if let id = newValue {
                activeSheet = .detail(id)
            } else if case .detail = activeSheet {
                activeSheet = nil
            }
        }
    }

    var activeCancelItemID: UUID? {
        get {
            if case .cancel(let id) = activeSheet { return id }
            return nil
        }
        set {
            if let id = newValue {
                activeSheet = .cancel(id)
            } else if case .cancel = activeSheet {
                activeSheet = nil
            }
        }
    }

    init(initialTab: Tab = .radar) {
        self.selectedTab = initialTab
    }

    func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == AppConstants.urlScheme.lowercased() else { return }
        let host = url.host?.lowercased() ?? ""
        let pathComponents = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "paywall":
            showPaywall = true
        case "add":
            selectedTab = .radar
            quickAddInitialMode = .catalog
            showQuickAdd = true
        case "scan", "scanner":
            selectedTab = .radar
            quickAddInitialMode = .scanner
            showQuickAdd = true
        case "item":
            if let idString = pathComponents.first, let uuid = UUID(uuidString: idString) {
                selectedTab = .radar
                activeDetailItemID = uuid
            }
        case "cancel":
            if let idString = pathComponents.first, let uuid = UUID(uuidString: idString) {
                selectedTab = .radar
                activeCancelItemID = uuid
            }
        default:
            break
        }
    }
}
