import CoreBluetooth
import Foundation
import Observation

@MainActor
@Observable
public final class BLEScannerService: NSObject, CBCentralManagerDelegate {
    public static let shared = BLEScannerService()

    public var bluetoothState: CBManagerState = .unknown
    public var isScanning: Bool = false
    public var discoveredDevices: [DiscoveredBLEDevice] = []
    public var lastErrorMessage: String? = nil

    public var savedPeripheralUUIDs: Set<UUID> = []
    public var txPowerOverrides: [UUID: Int] = [:]
    public var focusedPeripheralUUID: UUID? = nil

    private struct TrackedEntry {
        let peripheralUUID: UUID
        var filterState: RSSIFilterState?
        var rssiHistory: [RSSISample]
        var firstSeenAt: Date
        var lastSeenAt: Date
        var sightingCount: Int
        var lastRawRSSI: Int
        var parsed: ParsedBLEAdvertisement
        var isWhitelistedTracker: Bool
    }

    private var centralManager: CBCentralManager?
    private var wantsToScan = false
    private var entriesByUUID: [UUID: TrackedEntry] = [:]
    private var stalePruneTask: Task<Void, Never>?
    private var pendingRebuildTask: Task<Void, Never>?
    private var lastRebuildAt: Date = .distantPast
    private static let minRebuildIntervalSeconds: TimeInterval = 0.25

    public override init() {
        super.init()
    }

    public func startScanning() {
        lastErrorMessage = nil
        wantsToScan = true

        if centralManager == nil {
            let queue = DispatchQueue(label: "com.helpfulbench.bluetoothfinder.ble", qos: .userInitiated)
            centralManager = CBCentralManager(
                delegate: self,
                queue: queue,
                options: [CBCentralManagerOptionShowPowerAlertKey: true]
            )
        }

        if let manager = centralManager {
            bluetoothState = manager.state
            switch manager.state {
            case .poweredOn:
                beginCentralScan(manager)
            case .unknown:
                isScanning = true
            default:
                handleBluetoothStateUpdate(manager.state)
            }
        }

        startPruneLoopIfNeeded()
    }

    public func stopScanning() {
        wantsToScan = false
        centralManager?.stopScan()
        isScanning = false
        stalePruneTask?.cancel()
        stalePruneTask = nil
        pendingRebuildTask?.cancel()
        pendingRebuildTask = nil
    }

    public func clearDiscovered() {
        pendingRebuildTask?.cancel()
        pendingRebuildTask = nil
        entriesByUUID.removeAll()
        discoveredDevices = []
    }

    public func whitelistUnknownTracker(_ uuid: UUID) {
        guard var entry = entriesByUUID[uuid] else { return }
        entry.isWhitelistedTracker = true
        entriesByUUID[uuid] = entry
        rebuildSortedDevices()
    }

    public func updateSavedRegistry(peripheralUUIDs: Set<UUID>, txOverrides: [UUID: Int]) {
        self.savedPeripheralUUIDs = peripheralUUIDs
        self.txPowerOverrides = txOverrides
        rebuildSortedDevices()
    }

    public func refreshLocalizedMessages(locale: Locale = L10n.activeLocale) {
        switch bluetoothState {
        case .poweredOff:
            lastErrorMessage = L10n.tr("Bluetooth is turned off. Turn on Bluetooth in Control Center to scan nearby devices.", locale: locale)
        case .unauthorized:
            lastErrorMessage = L10n.tr("Bluetooth permission is denied. Enable Bluetooth for SignalPing in iOS Settings.", locale: locale)
        case .unsupported:
            lastErrorMessage = L10n.tr("Bluetooth Low Energy hardware is unavailable on this simulator. Enable Demo Radar to test.", locale: locale)
        case .resetting:
            lastErrorMessage = L10n.tr("Bluetooth radio is resetting…", locale: locale)
        default:
            break
        }
        rebuildSortedDevices()
    }

    public func device(for peripheralUUID: UUID) -> DiscoveredBLEDevice? {
        discoveredDevices.first(where: { $0.peripheralUUID == peripheralUUID })
    }

    /// Evaluates whether an unknown tracker beacon warrants an Unknown Tracker Watch alert.
    nonisolated public static func evaluateTrackerAlert(
        isLikelyTracker: Bool,
        isSavedOrWhitelisted: Bool,
        sightingCount: Int,
        firstSeenAt: Date,
        lastSeenAt: Date,
        companyName: String
    ) -> (flagged: Bool, reason: String?) {
        guard isLikelyTracker, !isSavedOrWhitelisted else {
            return (false, nil)
        }
        let duration = lastSeenAt.timeIntervalSince(firstSeenAt)
        guard sightingCount >= AppConstants.trackerMinSightings,
              duration >= AppConstants.trackerPersistenceSeconds else {
            return (false, nil)
        }
        let vendor = companyName.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = vendor.isEmpty ? L10n.tr("Unknown BLE Tracker") : vendor
        let seconds = Int(duration.rounded())
        let reason = L10n.tr("Persistent %@ tracker beacon detected (%d pings over %ds).", label, sightingCount, seconds)
        return (true, reason)
    }

    // MARK: - CBCentralManagerDelegate (nonisolated Obj-C callbacks -> @MainActor)

    nonisolated public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let state = central.state
        Task { @MainActor [weak self] in
            self?.handleBluetoothStateUpdate(state)
        }
    }

    nonisolated public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let peripheralUUID = peripheral.identifier
        let peripheralName = peripheral.name
        let rawRSSI = RSSI.intValue
        let manufacturerData = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data
        let serviceUUIDObjects = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let serviceUUIDStrings = serviceUUIDObjects.map(\.uuidString)
        let localName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let txPower = (advertisementData[CBAdvertisementDataTxPowerLevelKey] as? NSNumber)?.intValue
        let isConnectable = (advertisementData[CBAdvertisementDataIsConnectable] as? NSNumber)?.boolValue ?? true

        Task { @MainActor [weak self] in
            self?.handleDiscovery(
                peripheralUUID: peripheralUUID,
                peripheralName: peripheralName,
                rawRSSI: rawRSSI,
                manufacturerData: manufacturerData,
                serviceUUIDStrings: serviceUUIDStrings,
                localName: localName,
                txPowerLevel: txPower,
                isConnectable: isConnectable
            )
        }
    }

    // MARK: - @MainActor State & Signal Ingestion

    private func handleBluetoothStateUpdate(_ state: CBManagerState) {
        bluetoothState = state
        switch state {
        case .poweredOn:
            lastErrorMessage = nil
            if wantsToScan, let manager = centralManager {
                beginCentralScan(manager)
            }
        case .poweredOff:
            isScanning = false
            lastErrorMessage = L10n.tr("Bluetooth is turned off. Turn on Bluetooth in Control Center to scan nearby devices.")
        case .unauthorized:
            isScanning = false
            lastErrorMessage = L10n.tr("Bluetooth permission is denied. Enable Bluetooth for SignalPing in iOS Settings.")
        case .unsupported:
            isScanning = false
            lastErrorMessage = L10n.tr("Bluetooth Low Energy hardware is unavailable on this simulator. Enable Demo Radar to test.")
        case .resetting:
            isScanning = false
            lastErrorMessage = L10n.tr("Bluetooth radio is resetting…")
        case .unknown:
            break
        @unknown default:
            break
        }
    }

    private func beginCentralScan(_ manager: CBCentralManager) {
        if !manager.isScanning {
            manager.scanForPeripherals(
                withServices: nil,
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
            )
        }
        isScanning = true
        startPruneLoopIfNeeded()
    }

    private func handleDiscovery(
        peripheralUUID: UUID,
        peripheralName: String?,
        rawRSSI: Int,
        manufacturerData: Data?,
        serviceUUIDStrings: [String],
        localName: String?,
        txPowerLevel: Int?,
        isConnectable: Bool
    ) {
        guard RSSISignalFilter.isValidRSSI(rawRSSI) else {
            return
        }

        let now = Date()
        let parsed = BLEManufacturerParser.parse(
            manufacturerData: manufacturerData,
            serviceUUIDs: serviceUUIDStrings,
            localName: localName,
            peripheralName: peripheralName,
            txPowerLevel: txPowerLevel,
            isConnectable: isConnectable
        )

        var entry = entriesByUUID[peripheralUUID] ?? TrackedEntry(
            peripheralUUID: peripheralUUID,
            filterState: nil,
            rssiHistory: [],
            firstSeenAt: now,
            lastSeenAt: now,
            sightingCount: 0,
            lastRawRSSI: rawRSSI,
            parsed: parsed,
            isWhitelistedTracker: false
        )

        let nextFilter = RSSISignalFilter.kalmanStep(previous: entry.filterState, rawRSSI: rawRSSI)
        entry.filterState = nextFilter
        entry.lastSeenAt = now
        entry.sightingCount += 1
        entry.lastRawRSSI = rawRSSI
        entry.parsed = parsed

        if let filteredValue = nextFilter?.estimate {
            entry.rssiHistory.append(
                RSSISample(
                    timestamp: now,
                    rawRSSI: rawRSSI,
                    filteredRSSI: filteredValue
                )
            )
            if entry.rssiHistory.count > AppConstants.rssiHistoryMaxCount {
                entry.rssiHistory.removeFirst(entry.rssiHistory.count - AppConstants.rssiHistoryMaxCount)
            }
        }

        let isNewPeripheral = (entriesByUUID[peripheralUUID] == nil)
        entriesByUUID[peripheralUUID] = entry
        scheduleRebuild(immediate: isNewPeripheral)
    }

    private func scheduleRebuild(immediate: Bool) {
        let elapsed = Date().timeIntervalSince(lastRebuildAt)
        if immediate || elapsed >= Self.minRebuildIntervalSeconds {
            pendingRebuildTask?.cancel()
            pendingRebuildTask = nil
            rebuildSortedDevices()
            return
        }

        guard pendingRebuildTask == nil else { return }
        let remaining = max(0.03, Self.minRebuildIntervalSeconds - elapsed)
        pendingRebuildTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            guard let self, !Task.isCancelled else { return }
            self.pendingRebuildTask = nil
            self.rebuildSortedDevices()
        }
    }

    private func startPruneLoopIfNeeded() {
        guard stalePruneTask == nil else { return }
        stalePruneTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                self.pruneStaleEntries()
            }
        }
    }

    private func pruneStaleEntries() {
        let now = Date()
        var removedAny = false
        for (uuid, entry) in entriesByUUID {
            if uuid == focusedPeripheralUUID {
                continue
            }
            if now.timeIntervalSince(entry.lastSeenAt) > AppConstants.staleDeviceTimeoutSeconds {
                entriesByUUID.removeValue(forKey: uuid)
                removedAny = true
            }
        }
        if removedAny {
            rebuildSortedDevices()
        }
    }

    private func rebuildSortedDevices() {
        lastRebuildAt = Date()
        let mapped: [DiscoveredBLEDevice] = entriesByUUID.values.compactMap { entry in
            guard let filterState = entry.filterState else { return nil }
            let txPower = txPowerOverrides[entry.peripheralUUID]
                ?? entry.parsed.advertisement.txPowerLevel
                ?? entry.parsed.inferredCategory.defaultTxPower

            let distance = RSSISignalFilter.estimateDistanceMeters(
                filteredRSSI: filterState.estimate,
                txPower: txPower
            )
            let score = RSSISignalFilter.proximityScore(
                filteredRSSI: filterState.estimate,
                txPower: txPower
            )
            let zone = RSSISignalFilter.zone(forScore: score)
            let trend = RSSISignalFilter.computeTrend(samples: entry.rssiHistory)

            let isKnown = savedPeripheralUUIDs.contains(entry.peripheralUUID) || entry.isWhitelistedTracker
            let trackerStatus = Self.evaluateTrackerAlert(
                isLikelyTracker: entry.parsed.isLikelyTrackerBeacon,
                isSavedOrWhitelisted: isKnown,
                sightingCount: entry.sightingCount,
                firstSeenAt: entry.firstSeenAt,
                lastSeenAt: entry.lastSeenAt,
                companyName: entry.parsed.companyName
            )

            return DiscoveredBLEDevice(
                peripheralUUID: entry.peripheralUUID,
                name: entry.parsed.displayName,
                category: entry.parsed.inferredCategory,
                manufacturerName: entry.parsed.companyName,
                rawRSSI: entry.lastRawRSSI,
                filteredRSSI: filterState.estimate,
                estimatedDistanceMeters: distance,
                proximityScore: score,
                proximityZone: zone,
                trend: trend,
                rssiHistory: entry.rssiHistory,
                firstSeenAt: entry.firstSeenAt,
                lastSeenAt: entry.lastSeenAt,
                sightingCount: entry.sightingCount,
                isSimulated: false,
                isFlaggedUnknownTracker: trackerStatus.flagged,
                trackerAlertReason: trackerStatus.reason,
                advertisement: entry.parsed.advertisement
            )
        }

        discoveredDevices = mapped.sorted { lhs, rhs in
            if abs(lhs.proximityScore - rhs.proximityScore) > 2.0 {
                return lhs.proximityScore > rhs.proximityScore
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }
}
