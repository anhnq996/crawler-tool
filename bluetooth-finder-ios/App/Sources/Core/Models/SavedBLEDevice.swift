import Foundation
import SwiftData

/// Saved Bluetooth device tracked by the user.
/// CloudKit-friendly SwiftData schema: no `@Attribute(.unique)`, all stored properties defaulted or optional.
@Model
public final class SavedBLEDevice {
    public var id: UUID = UUID()
    public var peripheralUUIDString: String = ""
    public var name: String = ""
    public var categoryRaw: String = BLEDeviceCategory.generic.rawValue
    public var manufacturerName: String = ""
    public var txPowerCalibration: Int = AppConstants.defaultTxPowerDBM
    public var notes: String = ""
    public var isFavorite: Bool = false
    public var isSimulated: Bool = false
    public var lastKnownRSSI: Int? = nil
    public var lastKnownDistanceMeters: Double? = nil
    public var lastSeenAt: Date? = nil
    public var lastPinLatitude: Double? = nil
    public var lastPinLongitude: Double? = nil
    public var lastPinLabel: String = ""
    public var lastPinUpdatedAt: Date? = nil
    public var sortOrder: Int = 0
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    public init(
        id: UUID = UUID(),
        peripheralUUIDString: String,
        name: String,
        category: BLEDeviceCategory = .generic,
        manufacturerName: String = "",
        txPowerCalibration: Int = AppConstants.defaultTxPowerDBM,
        notes: String = "",
        isFavorite: Bool = false,
        isSimulated: Bool = false,
        lastKnownRSSI: Int? = nil,
        lastKnownDistanceMeters: Double? = nil,
        lastSeenAt: Date? = nil,
        lastPinLatitude: Double? = nil,
        lastPinLongitude: Double? = nil,
        lastPinLabel: String = "",
        lastPinUpdatedAt: Date? = nil,
        sortOrder: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.peripheralUUIDString = peripheralUUIDString.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = Self.sanitizeName(name, fallbackCategory: category)
        self.categoryRaw = category.rawValue
        self.manufacturerName = manufacturerName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.txPowerCalibration = Self.clampTxPower(txPowerCalibration)
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        self.isFavorite = isFavorite
        self.isSimulated = isSimulated
        self.lastKnownRSSI = lastKnownRSSI
        self.lastKnownDistanceMeters = lastKnownDistanceMeters
        self.lastSeenAt = lastSeenAt
        self.lastPinLatitude = lastPinLatitude
        self.lastPinLongitude = lastPinLongitude
        self.lastPinLabel = lastPinLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        self.lastPinUpdatedAt = lastPinUpdatedAt
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var category: BLEDeviceCategory {
        get { BLEDeviceCategory(rawValue: categoryRaw) ?? .generic }
        set {
            categoryRaw = newValue.rawValue
            updatedAt = Date()
        }
    }

    public var peripheralUUID: UUID? {
        UUID(uuidString: peripheralUUIDString)
    }

    public var hasLocationPin: Bool {
        lastPinLatitude != nil && lastPinLongitude != nil
    }

    public func toWidgetSummary() -> WidgetBLEDeviceSummary {
        WidgetBLEDeviceSummary(
            id: id,
            peripheralUUIDString: peripheralUUIDString,
            name: name,
            category: category,
            manufacturerName: manufacturerName,
            lastKnownRSSI: lastKnownRSSI,
            lastKnownDistanceMeters: lastKnownDistanceMeters,
            lastPinLabel: lastPinLabel,
            lastSeenAt: lastSeenAt,
            isSimulated: isSimulated,
            hasLocationPin: hasLocationPin
        )
    }

    public static func sanitizeName(_ raw: String, fallbackCategory: BLEDeviceCategory) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallbackCategory.localizedTitle : trimmed
    }

    public static func clampTxPower(_ raw: Int) -> Int {
        min(-30, max(-95, raw))
    }
}
