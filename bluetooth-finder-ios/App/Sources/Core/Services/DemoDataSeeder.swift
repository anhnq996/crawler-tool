import Foundation
import SwiftData

public enum DemoDataSeeder {
    @MainActor
    @discardableResult
    public static func seedIfNeeded(
        into context: ModelContext,
        locale: Locale = L10n.activeLocale,
        forceReset: Bool = false
    ) -> Int {
        if forceReset {
            let existingDevices = (try? context.fetch(FetchDescriptor<SavedBLEDevice>())) ?? []
            for item in existingDevices where item.isSimulated {
                context.delete(item)
            }
            let existingSightings = (try? context.fetch(FetchDescriptor<SightingRecord>())) ?? []
            let demoUUIDStrings = Set([
                SimulatedBLEScanner.airPodsUUID.uuidString,
                SimulatedBLEScanner.pencilUUID.uuidString
            ])
            for record in existingSightings where demoUUIDStrings.contains(record.peripheralUUIDString) {
                context.delete(record)
            }
        }

        let currentDevices = (try? context.fetch(FetchDescriptor<SavedBLEDevice>())) ?? []
        var inserted = 0
        let now = Date()

        let hasAirPods = currentDevices.contains {
            $0.peripheralUUIDString == SimulatedBLEScanner.airPodsUUID.uuidString
        }
        if !hasAirPods {
            let airPods = SavedBLEDevice(
                peripheralUUIDString: SimulatedBLEScanner.airPodsUUID.uuidString,
                name: L10n.tr("AirPods Pro (Left Bud)", locale: locale),
                category: .audio,
                manufacturerName: "Apple",
                txPowerCalibration: -59,
                notes: L10n.tr("Left earbud case ping profile", locale: locale),
                isFavorite: true,
                isSimulated: true,
                lastKnownRSSI: -58,
                lastKnownDistanceMeters: 1.8,
                lastSeenAt: now.addingTimeInterval(-180),
                lastPinLatitude: 37.3346,
                lastPinLongitude: -122.0090,
                lastPinLabel: L10n.tr("Home Studio Desk", locale: locale),
                lastPinUpdatedAt: now.addingTimeInterval(-180),
                sortOrder: 0,
                createdAt: now.addingTimeInterval(-86_400)
            )
            context.insert(airPods)
            inserted += 1

            let pin1 = SightingRecord(
                deviceID: airPods.id,
                peripheralUUIDString: airPods.peripheralUUIDString,
                deviceNameSnapshot: airPods.name,
                rssi: -58,
                estimatedDistanceMeters: 1.8,
                latitude: 37.3346,
                longitude: -122.0090,
                locationLabel: L10n.tr("Home Studio Desk", locale: locale),
                recordedAt: now.addingTimeInterval(-180),
                isManualPin: true
            )
            context.insert(pin1)
        }

        let hasPencil = currentDevices.contains {
            $0.peripheralUUIDString == SimulatedBLEScanner.pencilUUID.uuidString
        }
        if !hasPencil {
            let pencil = SavedBLEDevice(
                peripheralUUIDString: SimulatedBLEScanner.pencilUUID.uuidString,
                name: L10n.tr("Apple Pencil (Studio)", locale: locale),
                category: .stylus,
                manufacturerName: "Apple",
                txPowerCalibration: -62,
                notes: L10n.tr("Magnetic side-attach stylus", locale: locale),
                isFavorite: false,
                isSimulated: true,
                lastKnownRSSI: -64,
                lastKnownDistanceMeters: 1.4,
                lastSeenAt: now.addingTimeInterval(-900),
                lastPinLatitude: 37.3318,
                lastPinLongitude: -122.0312,
                lastPinLabel: L10n.tr("Downtown Coffee Table", locale: locale),
                lastPinUpdatedAt: now.addingTimeInterval(-900),
                sortOrder: 1,
                createdAt: now.addingTimeInterval(-43_200)
            )
            context.insert(pencil)
            inserted += 1

            let pin2 = SightingRecord(
                deviceID: pencil.id,
                peripheralUUIDString: pencil.peripheralUUIDString,
                deviceNameSnapshot: pencil.name,
                rssi: -64,
                estimatedDistanceMeters: 1.4,
                latitude: 37.3318,
                longitude: -122.0312,
                locationLabel: L10n.tr("Downtown Coffee Table", locale: locale),
                recordedAt: now.addingTimeInterval(-900),
                isManualPin: true
            )
            context.insert(pin2)
        }

        try? context.save()
        return inserted
    }
}
