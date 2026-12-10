import Foundation
import SwiftData

public struct TVDeviceBackupRecord: Codable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let roomName: String
    public let brand: TVBrand
    public let ipAddress: String
    public let port: Int
    public let macAddress: String
    public let pairingToken: String
    public let modelName: String
    public let isDemo: Bool
    public let isFavorite: Bool
    public let sortOrder: Int
    public let createdAt: Date
}

public struct TVMacroBackupRecord: Codable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let symbolName: String
    public let accentHex: String
    public let deviceID: UUID?
    public let steps: [TVMacroStep]
    public let createdAt: Date
}

public struct TVBackupArchive: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let devices: [TVDeviceBackupRecord]
    public let macros: [TVMacroBackupRecord]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        devices: [TVDeviceBackupRecord],
        macros: [TVMacroBackupRecord]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.devices = devices
        self.macros = macros
    }
}

public struct DecodedTVBackup: Sendable {
    public let devices: [TVDeviceBackupRecord]
    public let macros: [TVMacroBackupRecord]
    public let exportedAt: Date
}

public enum TVBackupService {
    public static func makeCSVString(devices: [TVDevice]) -> String {
        var rows: [String] = [
            "Name,Room,Brand,IP Address,Port,MAC Address,Model,Demo,Created At"
        ]

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        for device in devices {
            let cols = [
                csvEscape(device.name),
                csvEscape(device.roomName),
                csvEscape(device.brand.displayName),
                csvEscape(device.ipAddress),
                String(device.port),
                csvEscape(device.macAddress),
                csvEscape(device.modelName),
                device.isDemo ? "true" : "false",
                csvEscape(formatter.string(from: device.createdAt))
            ]
            rows.append(cols.joined(separator: ","))
        }

        return rows.joined(separator: "\n")
    }

    public static func makeJSONData(
        devices: [TVDevice],
        macros: [TVMacro],
        includePairingTokens: Bool = false
    ) throws -> Data {
        let deviceRecords = devices.map { device in
            TVDeviceBackupRecord(
                id: device.id,
                name: device.name,
                roomName: device.roomName,
                brand: device.brand,
                ipAddress: device.ipAddress,
                port: device.port,
                macAddress: device.macAddress,
                pairingToken: includePairingTokens ? device.pairingToken : "",
                modelName: device.modelName,
                isDemo: device.isDemo,
                isFavorite: device.isFavorite,
                sortOrder: device.sortOrder,
                createdAt: device.createdAt
            )
        }

        let macroRecords = macros.map { macro in
            TVMacroBackupRecord(
                id: macro.id,
                name: macro.name,
                symbolName: macro.symbolName,
                accentHex: macro.accentHex,
                deviceID: macro.deviceID,
                steps: macro.steps,
                createdAt: macro.createdAt
            )
        }

        let archive = TVBackupArchive(devices: deviceRecords, macros: macroRecords)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    public static func decodeJSONBackup(_ data: Data) throws -> DecodedTVBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let archive = try decoder.decode(TVBackupArchive.self, from: data)

        var seenDeviceIDs = Set<UUID>()
        var cleanDevices: [TVDeviceBackupRecord] = []
        for record in archive.devices {
            guard seenDeviceIDs.insert(record.id).inserted else { continue }
            let cleanIP = record.ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
            guard LANHostValidator.isValidLANTargetHost(cleanIP) else { continue }
            let cleanName = TVDevice.sanitizeName(record.name, fallbackBrand: record.brand)
            let safePort = (1...65_535).contains(record.port) ? record.port : record.brand.defaultPort
            cleanDevices.append(
                TVDeviceBackupRecord(
                    id: record.id,
                    name: cleanName,
                    roomName: record.roomName.trimmingCharacters(in: .whitespacesAndNewlines),
                    brand: record.brand,
                    ipAddress: cleanIP,
                    port: safePort,
                    macAddress: record.macAddress.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
                    pairingToken: record.pairingToken.trimmingCharacters(in: .whitespacesAndNewlines),
                    modelName: record.modelName.trimmingCharacters(in: .whitespacesAndNewlines),
                    isDemo: record.isDemo || record.brand == .demoTV,
                    isFavorite: record.isFavorite,
                    sortOrder: record.sortOrder,
                    createdAt: record.createdAt
                )
            )
        }

        var seenMacroIDs = Set<UUID>()
        var cleanMacros: [TVMacroBackupRecord] = []
        for macro in archive.macros {
            guard seenMacroIDs.insert(macro.id).inserted else { continue }
            let cleanName = TVMacro.sanitizeName(macro.name)
            cleanMacros.append(
                TVMacroBackupRecord(
                    id: macro.id,
                    name: cleanName,
                    symbolName: macro.symbolName.isEmpty ? "sparkles" : macro.symbolName,
                    accentHex: macro.accentHex.isEmpty ? "#6366F1" : macro.accentHex,
                    deviceID: macro.deviceID,
                    steps: macro.steps,
                    createdAt: macro.createdAt
                )
            )
        }

        return DecodedTVBackup(
            devices: cleanDevices,
            macros: cleanMacros,
            exportedAt: archive.exportedAt
        )
    }

    @MainActor
    @discardableResult
    public static func restore(
        _ backup: DecodedTVBackup,
        into context: ModelContext
    ) -> (devicesInserted: Int, macrosInserted: Int) {
        let existingDevices = (try? context.fetch(FetchDescriptor<TVDevice>())) ?? []
        let existingMacros = (try? context.fetch(FetchDescriptor<TVMacro>())) ?? []

        let existingDeviceIDs = Set(existingDevices.map(\.id))
        let existingMacroIDs = Set(existingMacros.map(\.id))

        var insertedDevices = 0
        for record in backup.devices where !existingDeviceIDs.contains(record.id) {
            let device = TVDevice(
                id: record.id,
                name: record.name,
                roomName: record.roomName,
                brand: record.brand,
                ipAddress: record.ipAddress,
                port: record.port,
                macAddress: record.macAddress,
                pairingToken: record.pairingToken,
                modelName: record.modelName,
                isDemo: record.isDemo,
                isFavorite: record.isFavorite,
                sortOrder: record.sortOrder,
                createdAt: record.createdAt
            )
            context.insert(device)
            insertedDevices += 1
        }

        var insertedMacros = 0
        for record in backup.macros where !existingMacroIDs.contains(record.id) {
            let macro = TVMacro(
                id: record.id,
                name: record.name,
                symbolName: record.symbolName,
                accentHex: record.accentHex,
                deviceID: record.deviceID,
                steps: record.steps,
                createdAt: record.createdAt
            )
            context.insert(macro)
            insertedMacros += 1
        }

        try? context.save()
        return (insertedDevices, insertedMacros)
    }

    public static func writeTemporaryCSV(devices: [TVDevice]) throws -> URL {
        let csv = makeCSVString(devices: devices)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("BeamRemote-TVs-\(Int(Date().timeIntervalSince1970)).csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    public static func writeTemporaryJSON(
        devices: [TVDevice],
        macros: [TVMacro],
        includePairingTokens: Bool = false
    ) throws -> URL {
        let data = try makeJSONData(devices: devices, macros: macros, includePairingTokens: includePairingTokens)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("BeamRemote-Backup-\(Int(Date().timeIntervalSince1970)).json")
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
