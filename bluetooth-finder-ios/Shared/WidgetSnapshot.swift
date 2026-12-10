import Foundation

public struct WidgetBLEDeviceSummary: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let peripheralUUIDString: String
    public let name: String
    public let category: BLEDeviceCategory
    public let manufacturerName: String
    public let lastKnownRSSI: Int?
    public let lastKnownDistanceMeters: Double?
    public let lastPinLabel: String
    public let lastSeenAt: Date?
    public let isSimulated: Bool
    public let hasLocationPin: Bool

    public init(
        id: UUID,
        peripheralUUIDString: String,
        name: String,
        category: BLEDeviceCategory,
        manufacturerName: String,
        lastKnownRSSI: Int? = nil,
        lastKnownDistanceMeters: Double? = nil,
        lastPinLabel: String = "",
        lastSeenAt: Date? = nil,
        isSimulated: Bool = false,
        hasLocationPin: Bool = false
    ) {
        self.id = id
        self.peripheralUUIDString = peripheralUUIDString
        self.name = name
        self.category = category
        self.manufacturerName = manufacturerName
        self.lastKnownRSSI = lastKnownRSSI
        self.lastKnownDistanceMeters = lastKnownDistanceMeters
        self.lastPinLabel = lastPinLabel
        self.lastSeenAt = lastSeenAt
        self.isSimulated = isSimulated
        self.hasLocationPin = hasLocationPin
    }

    public func formattedDistance(useMetric: Bool, locale: Locale = L10n.activeLocale) -> String? {
        guard let meters = lastKnownDistanceMeters else { return nil }
        let clamped = max(0.1, meters)
        if useMetric {
            return L10n.tr("~%.1f m", locale: locale, arguments: [clamped])
        } else {
            let feet = clamped * 3.28084
            return L10n.tr("~%.1f ft", locale: locale, arguments: [feet])
        }
    }

    public func displaySubtitle(useMetric: Bool, locale: Locale = L10n.activeLocale) -> String {
        let trimmedBrand = manufacturerName.trimmingCharacters(in: .whitespacesAndNewlines)
        let brandText = trimmedBrand.isEmpty ? category.shortLabel(locale: locale) : trimmedBrand
        if let distance = formattedDistance(useMetric: useMetric, locale: locale) {
            return "\(brandText) · \(distance)"
        }
        let trimmedPin = lastPinLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedPin.isEmpty {
            return "\(brandText) · \(trimmedPin)"
        }
        return brandText
    }
}

public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let pinnedDevice: WidgetBLEDeviceSummary?
    public let savedDeviceCount: Int
    public let nearbyCount: Int
    public let isPro: Bool
    public let usesMetricUnits: Bool
    public let updatedAt: Date

    public init(
        pinnedDevice: WidgetBLEDeviceSummary?,
        savedDeviceCount: Int,
        nearbyCount: Int,
        isPro: Bool,
        usesMetricUnits: Bool = true,
        updatedAt: Date = Date()
    ) {
        self.pinnedDevice = pinnedDevice
        self.savedDeviceCount = savedDeviceCount
        self.nearbyCount = nearbyCount
        self.isPro = isPro
        self.usesMetricUnits = usesMetricUnits
        self.updatedAt = updatedAt
    }

    public static func empty(isPro: Bool = false, usesMetricUnits: Bool = true) -> WidgetSnapshot {
        WidgetSnapshot(
            pinnedDevice: nil,
            savedDeviceCount: 0,
            nearbyCount: 0,
            isPro: isPro,
            usesMetricUnits: usesMetricUnits,
            updatedAt: Date()
        )
    }

    public static func placeholder(locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let sampleName = L10n.tr("AirPods Pro", locale: locale)
        let samplePin = L10n.tr("Living Room Desk", locale: locale)
        return WidgetSnapshot(
            pinnedDevice: WidgetBLEDeviceSummary(
                id: UUID(),
                peripheralUUIDString: UUID().uuidString,
                name: sampleName,
                category: .audio,
                manufacturerName: "Apple",
                lastKnownRSSI: -56,
                lastKnownDistanceMeters: 1.3,
                lastPinLabel: samplePin,
                lastSeenAt: Date(),
                isSimulated: false,
                hasLocationPin: true
            ),
            savedDeviceCount: 2,
            nearbyCount: 4,
            isPro: true,
            usesMetricUnits: true,
            updatedAt: Date()
        )
    }
}

public enum WidgetSnapshotStore {
    private static let snapshotKey = "signalping.widget.snapshot.v1"

    public static func save(_ snapshot: WidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = try? JSONEncoder().encode(snapshot) else {
            return
        }
        defaults.set(data, forKey: snapshotKey)
    }

    public static func load() -> WidgetSnapshot? {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = defaults.data(forKey: snapshotKey),
              let decoded = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return nil
        }
        return decoded
    }
}
