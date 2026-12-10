import Foundation
import SwiftData

@Model
public final class TVDevice {
    public var id: UUID = UUID()
    public var name: String = ""
    public var roomName: String = ""
    public var brandRaw: String = TVBrand.samsungTizen.rawValue
    public var ipAddress: String = ""
    public var port: Int = 8002
    public var macAddress: String = ""
    public var pairingToken: String = ""
    public var modelName: String = ""
    public var isDemo: Bool = false
    public var isFavorite: Bool = false
    public var lastConnectedAt: Date? = nil
    public var sortOrder: Int = 0
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    public init(
        id: UUID = UUID(),
        name: String,
        roomName: String = "",
        brand: TVBrand = .samsungTizen,
        ipAddress: String,
        port: Int? = nil,
        macAddress: String = "",
        pairingToken: String = "",
        modelName: String = "",
        isDemo: Bool = false,
        isFavorite: Bool = false,
        lastConnectedAt: Date? = nil,
        sortOrder: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = Self.sanitizeName(name, fallbackBrand: brand)
        self.roomName = roomName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.brandRaw = brand.rawValue
        self.ipAddress = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedPort = port ?? brand.defaultPort
        self.port = resolvedPort > 0 ? min(65_535, resolvedPort) : brand.defaultPort
        self.macAddress = macAddress.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.pairingToken = pairingToken.trimmingCharacters(in: .whitespacesAndNewlines)
        self.modelName = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.isDemo = isDemo || brand == .demoTV
        self.isFavorite = isFavorite
        self.lastConnectedAt = lastConnectedAt
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var brand: TVBrand {
        get { TVBrand(rawValue: brandRaw) ?? .samsungTizen }
        set { brandRaw = newValue.rawValue }
    }

    public var displaySubtitle: String {
        let trimmedRoom = roomName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedRoom.isEmpty {
            return brand.displayName
        }
        return "\(trimmedRoom) · \(brand.shortName)"
    }

    public var hasMACAddress: Bool {
        !macAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public func toWidgetSummary() -> WidgetTVSummary {
        WidgetTVSummary(
            id: id,
            name: name,
            roomName: roomName,
            brand: brand,
            ipAddress: ipAddress,
            isDemo: isDemo,
            hasMACAddress: hasMACAddress
        )
    }

    public static func sanitizeName(_ raw: String, fallbackBrand: TVBrand) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallbackBrand.displayName : trimmed
    }
}
