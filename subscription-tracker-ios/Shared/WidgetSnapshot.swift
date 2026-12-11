import Foundation

public struct WidgetUpcomingItem: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let amountFormatted: String
    public let brandColorHex: String
    public let iconSymbol: String
    public let monogram: String
    public let isTrial: Bool
    public let deadlineDate: Date
    public let daysRemaining: Int
    public let hoursRemaining: Int
    public let urgencyRaw: String

    public init(
        id: UUID,
        name: String,
        amountFormatted: String,
        brandColorHex: String,
        iconSymbol: String,
        monogram: String,
        isTrial: Bool,
        deadlineDate: Date,
        daysRemaining: Int,
        hoursRemaining: Int,
        urgencyRaw: String
    ) {
        self.id = id
        self.name = name
        self.amountFormatted = amountFormatted
        self.brandColorHex = brandColorHex
        self.iconSymbol = iconSymbol
        self.monogram = monogram
        self.isTrial = isTrial
        self.deadlineDate = deadlineDate
        self.daysRemaining = daysRemaining
        self.hoursRemaining = hoursRemaining
        self.urgencyRaw = urgencyRaw
    }
}

public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let updatedAt: Date
    public let isPro: Bool
    public let baseCurrencyCode: String
    public let monthlyTotalFormatted: String
    public let yearlyTotalFormatted: String
    public let activeCount: Int
    public let trialCount: Int
    public let upcomingItems: [WidgetUpcomingItem]

    public init(
        updatedAt: Date = Date(),
        isPro: Bool = false,
        baseCurrencyCode: String = "USD",
        monthlyTotalFormatted: String = "$0.00",
        yearlyTotalFormatted: String = "$0.00",
        activeCount: Int = 0,
        trialCount: Int = 0,
        upcomingItems: [WidgetUpcomingItem] = []
    ) {
        self.updatedAt = updatedAt
        self.isPro = isPro
        self.baseCurrencyCode = baseCurrencyCode
        self.monthlyTotalFormatted = monthlyTotalFormatted
        self.yearlyTotalFormatted = yearlyTotalFormatted
        self.activeCount = activeCount
        self.trialCount = trialCount
        self.upcomingItems = upcomingItems
    }

    public static func placeholder(locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let code = locale.currency?.identifier ?? "USD"
        let zero = CurrencyFormatting.format(0, currencyCode: code, locale: locale)
        return WidgetSnapshot(
            updatedAt: Date(),
            isPro: false,
            baseCurrencyCode: code,
            monthlyTotalFormatted: zero,
            yearlyTotalFormatted: zero,
            activeCount: 0,
            trialCount: 0,
            upcomingItems: []
        )
    }
}

public enum WidgetSnapshotStore {
    private static let storageKey = "subward.widget.snapshot.v1"

    private static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
    }

    public static func save(_ snapshot: WidgetSnapshot) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }

        sharedDefaults.set(data, forKey: storageKey)
        if sharedDefaults !== UserDefaults.standard {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    public static func load() -> WidgetSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let data = sharedDefaults.data(forKey: storageKey),
           let decoded = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return decoded
        }

        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? decoder.decode(WidgetSnapshot.self, from: data) {
            return decoded
        }

        return WidgetSnapshot.placeholder()
    }
}
