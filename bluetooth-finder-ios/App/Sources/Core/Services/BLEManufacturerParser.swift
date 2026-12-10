import Foundation

public struct ParsedBLEAdvertisement: Hashable, Sendable {
    public let companyID: UInt16?
    public let companyName: String
    public let appleContinuitySubtype: String?
    public let inferredCategory: BLEDeviceCategory
    public let displayName: String
    public let isLikelyTrackerBeacon: Bool
    public let advertisement: BLERawAdvertisement

    public init(
        companyID: UInt16?,
        companyName: String,
        appleContinuitySubtype: String?,
        inferredCategory: BLEDeviceCategory,
        displayName: String,
        isLikelyTrackerBeacon: Bool,
        advertisement: BLERawAdvertisement
    ) {
        self.companyID = companyID
        self.companyName = companyName
        self.appleContinuitySubtype = appleContinuitySubtype
        self.inferredCategory = inferredCategory
        self.displayName = displayName
        self.isLikelyTrackerBeacon = isLikelyTrackerBeacon
        self.advertisement = advertisement
    }
}

/// Pure-Swift BLE advertisement decoder for manufacturer data, Apple Continuity packets,
/// and GATT service UUID device category inference.
public enum BLEManufacturerParser {
    private static let knownCompanies: [UInt16: String] = [
        0x004C: "Apple",
        0x0075: "Samsung",
        0x012D: "Sony",
        0x009E: "Bose",
        0x0087: "Garmin",
        0x026B: "Fitbit",
        0x067C: "Tile",
        0x0006: "Microsoft",
        0x00E0: "Google",
        0x0059: "Nordic",
        0x038F: "Xiaomi",
        0x0157: "Amazfit"
    ]

    public static func companyName(for companyID: UInt16) -> String {
        knownCompanies[companyID] ?? String(format: "Vendor 0x%04X", companyID)
    }

    public static func parse(
        manufacturerData: Data?,
        serviceUUIDs: [String],
        localName: String?,
        peripheralName: String? = nil,
        txPowerLevel: Int? = nil,
        isConnectable: Bool = true
    ) -> ParsedBLEAdvertisement {
        let cleanedLocal = (localName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedPeripheral = (peripheralName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveName = !cleanedLocal.isEmpty ? cleanedLocal : cleanedPeripheral

        let normalizedUUIDs = serviceUUIDs.map { normalizeServiceUUID($0) }
        let hexString = manufacturerData.map { hexEncoded($0) } ?? ""

        var companyID: UInt16? = nil
        var vendorName = ""
        var appleSubtype: String? = nil
        var companyCategory: BLEDeviceCategory? = nil
        var trackerBeacon = false

        if let data = manufacturerData, data.count >= 2 {
            let id = UInt16(data[0]) | (UInt16(data[1]) << 8)
            companyID = id
            vendorName = companyName(for: id)

            if id == 0x004C, data.count >= 3 {
                let parsedApple = parseAppleContinuity(data: data)
                appleSubtype = parsedApple.subtypeLabel
                companyCategory = parsedApple.category
                trackerBeacon = parsedApple.isTrackerBeacon
            } else {
                let mapped = categoryForCompanyID(id)
                companyCategory = mapped.category
                trackerBeacon = mapped.isTrackerBeacon
            }
        }

        let serviceInference = inferFromServiceUUIDs(normalizedUUIDs)
        let nameInference = inferFromDeviceName(effectiveName)

        let finalCategory: BLEDeviceCategory
        if let nameCat = nameInference {
            finalCategory = nameCat
        } else if let uuidCat = serviceInference.category {
            finalCategory = uuidCat
        } else if let compCat = companyCategory {
            finalCategory = compCat
        } else {
            finalCategory = .generic
        }

        if serviceInference.isTrackerBeacon || finalCategory == .tracker {
            trackerBeacon = true
        }

        let finalDisplayName = resolveDisplayName(
            explicitName: effectiveName,
            vendorName: vendorName,
            appleSubtype: appleSubtype,
            category: finalCategory
        )

        let rawAd = BLERawAdvertisement(
            companyID: companyID,
            companyName: vendorName,
            appleContinuitySubtype: appleSubtype,
            serviceUUIDs: normalizedUUIDs,
            manufacturerDataHex: hexString,
            localName: effectiveName,
            txPowerLevel: txPowerLevel,
            isConnectable: isConnectable
        )

        return ParsedBLEAdvertisement(
            companyID: companyID,
            companyName: vendorName,
            appleContinuitySubtype: appleSubtype,
            inferredCategory: finalCategory,
            displayName: finalDisplayName,
            isLikelyTrackerBeacon: trackerBeacon,
            advertisement: rawAd
        )
    }

    public static func normalizeServiceUUID(_ raw: String) -> String {
        let upper = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if upper.count == 36,
           upper.hasPrefix("0000"),
           upper.hasSuffix("-0000-1000-8000-00805F9B34FB") {
            let start = upper.index(upper.startIndex, offsetBy: 4)
            let end = upper.index(upper.startIndex, offsetBy: 8)
            return String(upper[start..<end])
        }
        return upper
    }

    public static func hexEncoded(_ data: Data) -> String {
        data.map { String(format: "%02X", $0) }.joined()
    }

    private static func parseAppleContinuity(data: Data) -> (subtypeLabel: String, category: BLEDeviceCategory, isTrackerBeacon: Bool) {
        let typeByte = data[2]
        switch typeByte {
        case 0x07:
            return ("AirPods / Beats Proximity", .audio, false)
        case 0x12:
            return ("FindMy / AirTag Beacon", .tracker, true)
        case 0x19:
            return ("Apple Pencil / Accessory", .stylus, false)
        case 0x0F:
            return ("Nearby Action", .computerPhone, false)
        case 0x10:
            return ("Nearby Info", .computerPhone, false)
        case 0x05:
            return ("AirDrop", .computerPhone, false)
        case 0x09:
            return ("AirPlay Target", .audio, false)
        case 0x0C:
            return ("Handoff", .computerPhone, false)
        default:
            return (String(format: "Continuity 0x%02X", typeByte), .computerPhone, false)
        }
    }

    private static func categoryForCompanyID(_ id: UInt16) -> (category: BLEDeviceCategory?, isTrackerBeacon: Bool) {
        switch id {
        case 0x012D, 0x009E: // Sony, Bose
            return (.audio, false)
        case 0x0087, 0x026B, 0x0157: // Garmin, Fitbit, Amazfit
            return (.watchFitness, false)
        case 0x067C: // Tile
            return (.tracker, true)
        case 0x0075, 0x0006, 0x00E0, 0x004C: // Samsung, Microsoft, Google, Apple
            return (.computerPhone, false)
        default:
            return (nil, false)
        }
    }

    private static func inferFromServiceUUIDs(_ uuids: [String]) -> (category: BLEDeviceCategory?, isTrackerBeacon: Bool) {
        let set = Set(uuids)
        if !set.isDisjoint(with: ["FD44", "FEED", "FD5A", "FEAA", "FCD2"]) {
            return (.tracker, true)
        }
        if !set.isDisjoint(with: ["184E", "184F", "1850", "1853", "184D", "110B", "110A", "FE2C"]) {
            return (.audio, false)
        }
        if !set.isDisjoint(with: ["180D", "1814", "1816", "181C", "1826"]) ||
            uuids.contains(where: { $0.hasPrefix("ADABFB00") }) {
            return (.watchFitness, false)
        }
        if set.contains("1812") {
            return (.stylus, false)
        }
        return (nil, false)
    }

    private static func inferFromDeviceName(_ name: String) -> BLEDeviceCategory? {
        guard !name.isEmpty else { return nil }
        let lower = name.lowercased()

        let audioTokens = ["airpods", "beats", "buds", "headphone", "earbud", "speaker", "wh-1000", "wf-1000", "quietcomfort", "bose", "soundbar", "jbl", "sony"]
        if audioTokens.contains(where: { lower.contains($0) }) {
            return .audio
        }

        let stylusTokens = ["pencil", "stylus", "crayon", "surface pen", "s pen"]
        if stylusTokens.contains(where: { lower.contains($0) }) {
            return .stylus
        }

        let watchTokens = ["watch", "fitbit", "garmin", "whoop", "band", "forerunner", "fenix", "versa", "charge", "oura"]
        if watchTokens.contains(where: { lower.contains($0) }) {
            return .watchFitness
        }

        let trackerTokens = ["airtag", "findmy", "tile", "smarttag", "chipolo", "pebblebee", "tracker"]
        if trackerTokens.contains(where: { lower.contains($0) }) {
            return .tracker
        }

        let techTokens = ["iphone", "ipad", "macbook", "imac", "galaxy", "pixel", "surface", "laptop"]
        if techTokens.contains(where: { lower.contains($0) }) {
            return .computerPhone
        }

        return nil
    }

    private static func resolveDisplayName(
        explicitName: String,
        vendorName: String,
        appleSubtype: String?,
        category: BLEDeviceCategory
    ) -> String {
        if !explicitName.isEmpty {
            return explicitName
        }
        if let appleSubtype {
            return appleSubtype
        }
        if !vendorName.isEmpty {
            return "\(vendorName) \(category.shortLabel)"
        }
        return category.localizedTitle
    }
}
