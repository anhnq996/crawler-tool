import Foundation

public struct WidgetTVSummary: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let name: String
    public let roomName: String
    public let brand: TVBrand
    public let ipAddress: String
    public let isDemo: Bool
    public let hasMACAddress: Bool

    public init(
        id: UUID,
        name: String,
        roomName: String,
        brand: TVBrand,
        ipAddress: String,
        isDemo: Bool,
        hasMACAddress: Bool
    ) {
        self.id = id
        self.name = name
        self.roomName = roomName
        self.brand = brand
        self.ipAddress = ipAddress
        self.isDemo = isDemo
        self.hasMACAddress = hasMACAddress
    }

    public var displaySubtitle: String {
        let trimmedRoom = roomName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedRoom.isEmpty {
            return brand.shortName
        }
        return "\(trimmedRoom) · \(brand.shortName)"
    }
}

public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let activeDevice: WidgetTVSummary?
    public let savedDeviceCount: Int
    public let isPro: Bool
    public let updatedAt: Date

    public init(
        activeDevice: WidgetTVSummary?,
        savedDeviceCount: Int,
        isPro: Bool,
        updatedAt: Date = Date()
    ) {
        self.activeDevice = activeDevice
        self.savedDeviceCount = savedDeviceCount
        self.isPro = isPro
        self.updatedAt = updatedAt
    }

    public static func empty(isPro: Bool = false) -> WidgetSnapshot {
        WidgetSnapshot(
            activeDevice: nil,
            savedDeviceCount: 0,
            isPro: isPro,
            updatedAt: Date()
        )
    }

    public static func placeholder(locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let sampleName = L10n.tr("Living Room TV", locale: locale)
        let sampleRoom = L10n.tr("Living Room", locale: locale)
        return WidgetSnapshot(
            activeDevice: WidgetTVSummary(
                id: UUID(),
                name: sampleName,
                roomName: sampleRoom,
                brand: .samsungTizen,
                ipAddress: "192.168.1.42",
                isDemo: false,
                hasMACAddress: true
            ),
            savedDeviceCount: 2,
            isPro: true,
            updatedAt: Date()
        )
    }
}

public enum WidgetSnapshotStore {
    private static let snapshotKey = "beamremote.widget.snapshot.v1"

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
