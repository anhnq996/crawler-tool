import Foundation
import SwiftData

/// Historical sighting or user-initiated Last-Seen Map Pin entry.
@Model
public final class SightingRecord {
    public var id: UUID = UUID()
    public var deviceID: UUID? = nil
    public var peripheralUUIDString: String = ""
    public var deviceNameSnapshot: String = ""
    public var rssi: Int = -70
    public var estimatedDistanceMeters: Double = 2.0
    public var latitude: Double? = nil
    public var longitude: Double? = nil
    public var locationLabel: String = ""
    public var recordedAt: Date = Date()
    public var isManualPin: Bool = false
    public var isFoundEvent: Bool = false

    public init(
        id: UUID = UUID(),
        deviceID: UUID? = nil,
        peripheralUUIDString: String,
        deviceNameSnapshot: String,
        rssi: Int,
        estimatedDistanceMeters: Double,
        latitude: Double? = nil,
        longitude: Double? = nil,
        locationLabel: String = "",
        recordedAt: Date = Date(),
        isManualPin: Bool = false,
        isFoundEvent: Bool = false
    ) {
        self.id = id
        self.deviceID = deviceID
        self.peripheralUUIDString = peripheralUUIDString.trimmingCharacters(in: .whitespacesAndNewlines)
        self.deviceNameSnapshot = deviceNameSnapshot.trimmingCharacters(in: .whitespacesAndNewlines)
        self.rssi = rssi
        self.estimatedDistanceMeters = max(0.1, estimatedDistanceMeters)
        self.latitude = latitude
        self.longitude = longitude
        self.locationLabel = locationLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        self.recordedAt = recordedAt
        self.isManualPin = isManualPin
        self.isFoundEvent = isFoundEvent
    }

    public var hasCoordinate: Bool {
        latitude != nil && longitude != nil
    }
}
