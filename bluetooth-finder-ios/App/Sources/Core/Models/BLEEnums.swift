import Foundation

public enum DistanceUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case meters
    case feet

    public var id: String { rawValue }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .meters: return L10n.tr("Meters (m)", locale: locale)
        case .feet: return L10n.tr("Feet (ft)", locale: locale)
        }
    }

    public func formatDistance(meters: Double, locale: Locale = L10n.activeLocale) -> String {
        let clamped = max(0.1, meters)
        switch self {
        case .meters:
            return L10n.tr("%.1f m", locale: locale, arguments: [clamped])
        case .feet:
            let feet = clamped * 3.28084
            return L10n.tr("%.1f ft", locale: locale, arguments: [feet])
        }
    }
}

public enum TrendDirection: String, Codable, CaseIterable, Identifiable, Sendable {
    case gettingCloser
    case movingAway
    case steady

    public var id: String { rawValue }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .gettingCloser: return L10n.tr("Getting Closer", locale: locale)
        case .movingAway: return L10n.tr("Moving Away", locale: locale)
        case .steady: return L10n.tr("Steady", locale: locale)
        }
    }

    public var sfSymbol: String {
        switch self {
        case .gettingCloser: return "arrow.up.right.circle.fill"
        case .movingAway: return "arrow.down.right.circle.fill"
        case .steady: return "equal.circle.fill"
        }
    }

    public var accentColorHex: String {
        switch self {
        case .gettingCloser: return "#10B981"
        case .movingAway: return "#F59E0B"
        case .steady: return "#06B6D4"
        }
    }
}

public struct RSSISample: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let rawRSSI: Int
    public let filteredRSSI: Double

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        rawRSSI: Int,
        filteredRSSI: Double
    ) {
        self.id = id
        self.timestamp = timestamp
        self.rawRSSI = rawRSSI
        self.filteredRSSI = filteredRSSI
    }
}

public struct BLERawAdvertisement: Codable, Hashable, Sendable {
    public let companyID: UInt16?
    public let companyName: String
    public let appleContinuitySubtype: String?
    public let serviceUUIDs: [String]
    public let manufacturerDataHex: String
    public let localName: String
    public let txPowerLevel: Int?
    public let isConnectable: Bool

    public init(
        companyID: UInt16? = nil,
        companyName: String = "",
        appleContinuitySubtype: String? = nil,
        serviceUUIDs: [String] = [],
        manufacturerDataHex: String = "",
        localName: String = "",
        txPowerLevel: Int? = nil,
        isConnectable: Bool = true
    ) {
        self.companyID = companyID
        self.companyName = companyName
        self.appleContinuitySubtype = appleContinuitySubtype
        self.serviceUUIDs = serviceUUIDs
        self.manufacturerDataHex = manufacturerDataHex
        self.localName = localName
        self.txPowerLevel = txPowerLevel
        self.isConnectable = isConnectable
    }

    public var formattedCompanyID: String {
        guard let companyID else { return "—" }
        return String(format: "0x%04X", companyID)
    }
}

public struct DiscoveredBLEDevice: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let peripheralUUID: UUID
    public let name: String
    public let category: BLEDeviceCategory
    public let manufacturerName: String
    public let rawRSSI: Int
    public let filteredRSSI: Double
    public let estimatedDistanceMeters: Double
    public let proximityScore: Double
    public let proximityZone: ProximityZone
    public let trend: TrendDirection
    public let rssiHistory: [RSSISample]
    public let firstSeenAt: Date
    public let lastSeenAt: Date
    public let sightingCount: Int
    public let isSimulated: Bool
    public let isFlaggedUnknownTracker: Bool
    public let trackerAlertReason: String?
    public let advertisement: BLERawAdvertisement

    public init(
        peripheralUUID: UUID,
        name: String,
        category: BLEDeviceCategory,
        manufacturerName: String,
        rawRSSI: Int,
        filteredRSSI: Double,
        estimatedDistanceMeters: Double,
        proximityScore: Double,
        proximityZone: ProximityZone,
        trend: TrendDirection,
        rssiHistory: [RSSISample],
        firstSeenAt: Date,
        lastSeenAt: Date,
        sightingCount: Int,
        isSimulated: Bool = false,
        isFlaggedUnknownTracker: Bool = false,
        trackerAlertReason: String? = nil,
        advertisement: BLERawAdvertisement = BLERawAdvertisement()
    ) {
        self.id = peripheralUUID
        self.peripheralUUID = peripheralUUID
        self.name = name
        self.category = category
        self.manufacturerName = manufacturerName
        self.rawRSSI = rawRSSI
        self.filteredRSSI = filteredRSSI
        self.estimatedDistanceMeters = estimatedDistanceMeters
        self.proximityScore = proximityScore
        self.proximityZone = proximityZone
        self.trend = trend
        self.rssiHistory = rssiHistory
        self.firstSeenAt = firstSeenAt
        self.lastSeenAt = lastSeenAt
        self.sightingCount = sightingCount
        self.isSimulated = isSimulated
        self.isFlaggedUnknownTracker = isFlaggedUnknownTracker
        self.trackerAlertReason = trackerAlertReason
        self.advertisement = advertisement
    }

    public var signalBarCount: Int {
        if proximityScore >= 78 { return 4 }
        if proximityScore >= 52 { return 3 }
        if proximityScore >= 26 { return 2 }
        return 1
    }
}
