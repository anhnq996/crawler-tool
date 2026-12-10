import Foundation
import SwiftData

public struct SavedBLEDeviceBackupRecord: Codable, Hashable, Sendable {
    public let id: UUID
    public let peripheralUUIDString: String
    public let name: String
    public let category: BLEDeviceCategory
    public let manufacturerName: String
    public let txPowerCalibration: Int
    public let notes: String
    public let isFavorite: Bool
    public let isSimulated: Bool
    public let lastKnownRSSI: Int?
    public let lastKnownDistanceMeters: Double?
    public let lastSeenAt: Date?
    public let lastPinLatitude: Double?
    public let lastPinLongitude: Double?
    public let lastPinLabel: String
    public let lastPinUpdatedAt: Date?
    public let sortOrder: Int
    public let createdAt: Date
}

public struct SightingBackupRecord: Codable, Hashable, Sendable {
    public let id: UUID
    public let deviceID: UUID?
    public let peripheralUUIDString: String
    public let deviceNameSnapshot: String
    public let rssi: Int
    public let estimatedDistanceMeters: Double
    public let latitude: Double?
    public let longitude: Double?
    public let locationLabel: String
    public let recordedAt: Date
    public let isManualPin: Bool
    public let isFoundEvent: Bool
}

public struct BLEBackupArchive: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let devices: [SavedBLEDeviceBackupRecord]
    public let sightings: [SightingBackupRecord]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        devices: [SavedBLEDeviceBackupRecord],
        sightings: [SightingBackupRecord]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.devices = devices
        self.sightings = sightings
    }
}

public struct DecodedBLEBackup: Sendable {
    public let devices: [SavedBLEDeviceBackupRecord]
    public let sightings: [SightingBackupRecord]
    public let exportedAt: Date
}

public enum BLEBackupService {
    public static func makeCSVString(devices: [SavedBLEDevice]) -> String {
        var rows: [String] = [
            "Name,Category,Manufacturer,Peripheral UUID,TX Power (dBm),Last RSSI,Last Distance (m),Pin Label,Latitude,Longitude,Last Seen,Created At"
        ]

        // Per-call ISO8601DateFormatter avoids thread-safety issues on shared formatters
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        for device in devices {
            let rssiText = device.lastKnownRSSI.map(String.init) ?? ""
            let distText = device.lastKnownDistanceMeters.map { String(format: "%.2f", $0) } ?? ""
            let latText = device.lastPinLatitude.map { String(format: "%.6f", $0) } ?? ""
            let lonText = device.lastPinLongitude.map { String(format: "%.6f", $0) } ?? ""
            let lastSeenText = device.lastSeenAt.map { formatter.string(from: $0) } ?? ""

            let cols = [
                csvEscape(device.name),
                csvEscape(device.category.rawValue),
                csvEscape(device.manufacturerName),
                csvEscape(device.peripheralUUIDString),
                String(device.txPowerCalibration),
                csvEscape(rssiText),
                csvEscape(distText),
                csvEscape(device.lastPinLabel),
                csvEscape(latText),
                csvEscape(lonText),
                csvEscape(lastSeenText),
                csvEscape(formatter.string(from: device.createdAt))
            ]
            rows.append(cols.joined(separator: ","))
        }

        return rows.joined(separator: "\n")
    }

    public static func makeJSONData(
        devices: [SavedBLEDevice],
        sightings: [SightingRecord]
    ) throws -> Data {
        let deviceRecords = devices.map { device in
            SavedBLEDeviceBackupRecord(
                id: device.id,
                peripheralUUIDString: device.peripheralUUIDString,
                name: device.name,
                category: device.category,
                manufacturerName: device.manufacturerName,
                txPowerCalibration: device.txPowerCalibration,
                notes: device.notes,
                isFavorite: device.isFavorite,
                isSimulated: device.isSimulated,
                lastKnownRSSI: device.lastKnownRSSI,
                lastKnownDistanceMeters: device.lastKnownDistanceMeters,
                lastSeenAt: device.lastSeenAt,
                lastPinLatitude: device.lastPinLatitude,
                lastPinLongitude: device.lastPinLongitude,
                lastPinLabel: device.lastPinLabel,
                lastPinUpdatedAt: device.lastPinUpdatedAt,
                sortOrder: device.sortOrder,
                createdAt: device.createdAt
            )
        }

        let sightingRecords = sightings.map { sighting in
            SightingBackupRecord(
                id: sighting.id,
                deviceID: sighting.deviceID,
                peripheralUUIDString: sighting.peripheralUUIDString,
                deviceNameSnapshot: sighting.deviceNameSnapshot,
                rssi: sighting.rssi,
                estimatedDistanceMeters: sighting.estimatedDistanceMeters,
                latitude: sighting.latitude,
                longitude: sighting.longitude,
                locationLabel: sighting.locationLabel,
                recordedAt: sighting.recordedAt,
                isManualPin: sighting.isManualPin,
                isFoundEvent: sighting.isFoundEvent
            )
        }

        let archive = BLEBackupArchive(devices: deviceRecords, sightings: sightingRecords)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    public static func decodeJSONBackup(_ data: Data) throws -> DecodedBLEBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let archive = try decoder.decode(BLEBackupArchive.self, from: data)

        var seenDeviceIDs = Set<UUID>()
        var cleanDevices: [SavedBLEDeviceBackupRecord] = []
        for record in archive.devices {
            guard seenDeviceIDs.insert(record.id).inserted else { continue }
            let cleanUUID = record.peripheralUUIDString.trimmingCharacters(in: .whitespacesAndNewlines)
            guard UUID(uuidString: cleanUUID) != nil else { continue }

            cleanDevices.append(
                SavedBLEDeviceBackupRecord(
                    id: record.id,
                    peripheralUUIDString: cleanUUID,
                    name: SavedBLEDevice.sanitizeName(record.name, fallbackCategory: record.category),
                    category: record.category,
                    manufacturerName: record.manufacturerName.trimmingCharacters(in: .whitespacesAndNewlines),
                    txPowerCalibration: SavedBLEDevice.clampTxPower(record.txPowerCalibration),
                    notes: record.notes.trimmingCharacters(in: .whitespacesAndNewlines),
                    isFavorite: record.isFavorite,
                    isSimulated: record.isSimulated,
                    lastKnownRSSI: record.lastKnownRSSI,
                    lastKnownDistanceMeters: record.lastKnownDistanceMeters,
                    lastSeenAt: record.lastSeenAt,
                    lastPinLatitude: record.lastPinLatitude,
                    lastPinLongitude: record.lastPinLongitude,
                    lastPinLabel: record.lastPinLabel.trimmingCharacters(in: .whitespacesAndNewlines),
                    lastPinUpdatedAt: record.lastPinUpdatedAt,
                    sortOrder: record.sortOrder,
                    createdAt: record.createdAt
                )
            )
        }

        var seenSightingIDs = Set<UUID>()
        var cleanSightings: [SightingBackupRecord] = []
        for sighting in archive.sightings {
            guard seenSightingIDs.insert(sighting.id).inserted else { continue }
            cleanSightings.append(
                SightingBackupRecord(
                    id: sighting.id,
                    deviceID: sighting.deviceID,
                    peripheralUUIDString: sighting.peripheralUUIDString.trimmingCharacters(in: .whitespacesAndNewlines),
                    deviceNameSnapshot: sighting.deviceNameSnapshot.trimmingCharacters(in: .whitespacesAndNewlines),
                    rssi: sighting.rssi,
                    estimatedDistanceMeters: max(0.1, sighting.estimatedDistanceMeters),
                    latitude: sighting.latitude,
                    longitude: sighting.longitude,
                    locationLabel: sighting.locationLabel.trimmingCharacters(in: .whitespacesAndNewlines),
                    recordedAt: sighting.recordedAt,
                    isManualPin: sighting.isManualPin,
                    isFoundEvent: sighting.isFoundEvent
                )
            )
        }

        return DecodedBLEBackup(
            devices: cleanDevices,
            sightings: cleanSightings,
            exportedAt: archive.exportedAt
        )
    }

    @MainActor
    @discardableResult
    public static func restore(
        _ backup: DecodedBLEBackup,
        into context: ModelContext
    ) -> (devicesInserted: Int, sightingsInserted: Int) {
        let existingDevices = (try? context.fetch(FetchDescriptor<SavedBLEDevice>())) ?? []
        let existingSightings = (try? context.fetch(FetchDescriptor<SightingRecord>())) ?? []

        let existingDeviceIDs = Set(existingDevices.map(\.id))
        let existingSightingIDs = Set(existingSightings.map(\.id))

        var insertedDevices = 0
        for record in backup.devices where !existingDeviceIDs.contains(record.id) {
            let device = SavedBLEDevice(
                id: record.id,
                peripheralUUIDString: record.peripheralUUIDString,
                name: record.name,
                category: record.category,
                manufacturerName: record.manufacturerName,
                txPowerCalibration: record.txPowerCalibration,
                notes: record.notes,
                isFavorite: record.isFavorite,
                isSimulated: record.isSimulated,
                lastKnownRSSI: record.lastKnownRSSI,
                lastKnownDistanceMeters: record.lastKnownDistanceMeters,
                lastSeenAt: record.lastSeenAt,
                lastPinLatitude: record.lastPinLatitude,
                lastPinLongitude: record.lastPinLongitude,
                lastPinLabel: record.lastPinLabel,
                lastPinUpdatedAt: record.lastPinUpdatedAt,
                sortOrder: record.sortOrder,
                createdAt: record.createdAt
            )
            context.insert(device)
            insertedDevices += 1
        }

        var insertedSightings = 0
        for record in backup.sightings where !existingSightingIDs.contains(record.id) {
            let sighting = SightingRecord(
                id: record.id,
                deviceID: record.deviceID,
                peripheralUUIDString: record.peripheralUUIDString,
                deviceNameSnapshot: record.deviceNameSnapshot,
                rssi: record.rssi,
                estimatedDistanceMeters: record.estimatedDistanceMeters,
                latitude: record.latitude,
                longitude: record.longitude,
                locationLabel: record.locationLabel,
                recordedAt: record.recordedAt,
                isManualPin: record.isManualPin,
                isFoundEvent: record.isFoundEvent
            )
            context.insert(sighting)
            insertedSightings += 1
        }

        try? context.save()
        return (insertedDevices, insertedSightings)
    }

    public static func writeTemporaryCSV(devices: [SavedBLEDevice]) throws -> URL {
        let csv = makeCSVString(devices: devices)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("SignalPing-Devices-\(Int(Date().timeIntervalSince1970)).csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    public static func writeTemporaryJSON(
        devices: [SavedBLEDevice],
        sightings: [SightingRecord]
    ) throws -> URL {
        let data = try makeJSONData(devices: devices, sightings: sightings)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("SignalPing-Backup-\(Int(Date().timeIntervalSince1970)).json")
        try data.write(to: url, atomically: true)
        return url
    }

    private static func csvEscape(_ raw: String) -> String {
        var sanitized = raw
        if let first = sanitized.first, ["=", "+", "-", "@", "\t", "\r"].contains(String(first)) {
            sanitized = "'" + sanitized
        }
        let escaped = sanitized.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }
}
