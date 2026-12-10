import Foundation
import Observation

/// Interactive virtual BLE radar simulator for iOS Simulator, App Review, and offline testing.
/// Allows testing Kalman smoothing, distance estimation, 30-sample sparklines, trend pills,
/// Unknown Tracker Watch alerts, and Geiger sonar feedback without physical Bluetooth peripherals.
@MainActor
@Observable
public final class SimulatedBLEScanner {
    public static let shared = SimulatedBLEScanner()

    public static let airPodsUUID = UUID(uuidString: "11111111-AAAA-4000-8000-000000000001")!
    public static let pencilUUID = UUID(uuidString: "11111111-AAAA-4000-8000-000000000002")!
    public static let fitbitUUID = UUID(uuidString: "11111111-AAAA-4000-8000-000000000003")!
    public static let sonyUUID = UUID(uuidString: "11111111-AAAA-4000-8000-000000000004")!
    public static let unknownTagUUID = UUID(uuidString: "11111111-AAAA-4000-8000-000000000005")!

    private struct VirtualBlueprint {
        let uuid: UUID
        let name: String
        let manufacturerDataHex: String
        let serviceUUIDs: [String]
        let baseDistanceMeters: Double
        let txPower: Int
    }

    private struct VirtualState {
        let blueprint: VirtualBlueprint
        var filterState: RSSIFilterState?
        var rssiHistory: [RSSISample]
        var firstSeenAt: Date
        var lastSeenAt: Date
        var sightingCount: Int
        var lastRawRSSI: Int
        var isWhitelisted: Bool
    }

    public var isRunning: Bool = false
    public var isAutoWalkEnabled: Bool = false
    public var focusedDeviceUUID: UUID = airPodsUUID
    public var virtualDistanceMeters: Double = 2.4 {
        didSet {
            virtualDistanceMeters = min(15.0, max(0.2, virtualDistanceMeters))
        }
    }
    public var discoveredDevices: [DiscoveredBLEDevice] = []
    public var savedPeripheralUUIDs: Set<UUID> = []

    private var statesByUUID: [UUID: VirtualState] = [:]
    private var tickTask: Task<Void, Never>?
    private var tickCount: Int = 0
    private var autoWalkPhase: Double = 0.0

    public init() {
        resetBlueprints()
        emitTick()
    }

    public func start() {
        guard !isRunning else { return }
        if statesByUUID.isEmpty {
            resetBlueprints()
        }
        isRunning = true
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(400))
                guard let self, !Task.isCancelled else { return }
                self.emitTick()
            }
        }
    }

    public func stop() {
        tickTask?.cancel()
        tickTask = nil
        isRunning = false
    }

    public func focus(on uuid: UUID) {
        focusedDeviceUUID = uuid
        if let existing = discoveredDevices.first(where: { $0.peripheralUUID == uuid }) {
            virtualDistanceMeters = min(15.0, max(0.2, existing.estimatedDistanceMeters))
        }
    }

    public func whitelistUnknownTracker(_ uuid: UUID) {
        guard var state = statesByUUID[uuid] else { return }
        state.isWhitelisted = true
        statesByUUID[uuid] = state
        rebuildDevices()
    }

    public func updateSavedRegistry(peripheralUUIDs: Set<UUID>) {
        savedPeripheralUUIDs = peripheralUUIDs
        rebuildDevices()
    }

    public func device(for uuid: UUID) -> DiscoveredBLEDevice? {
        discoveredDevices.first(where: { $0.peripheralUUID == uuid })
    }

    public func emitTick() {
        tickCount += 1
        if isAutoWalkEnabled {
            autoWalkPhase += 0.24
            let normalized = (sin(autoWalkPhase) + 1.0) / 2.0
            virtualDistanceMeters = 0.25 + normalized * 6.5
        }

        let now = Date()
        for (uuid, var state) in statesByUUID {
            let targetDistance: Double
            if uuid == focusedDeviceUUID {
                targetDistance = virtualDistanceMeters
            } else {
                let drift = sin(Double(tickCount) * 0.18 + Double(uuid.hashValue % 7)) * 0.45
                targetDistance = max(0.3, state.blueprint.baseDistanceMeters + drift)
            }

            let idealRSSI = Double(state.blueprint.txPower) - (10.0 * AppConstants.pathLossExponent * log10(max(0.1, targetDistance)))
            let deterministicJitter = sin(Double(tickCount) * 1.7 + Double(uuid.hashValue % 13)) * 1.8
            let candidateRaw = Int((idealRSSI + deterministicJitter).rounded())
            let rawRSSI = min(-25, max(-102, candidateRaw))

            let nextFilter = RSSISignalFilter.kalmanStep(previous: state.filterState, rawRSSI: rawRSSI)
            state.filterState = nextFilter
            state.lastSeenAt = now
            state.sightingCount += 1
            state.lastRawRSSI = rawRSSI

            if let filtered = nextFilter?.estimate {
                state.rssiHistory.append(
                    RSSISample(
                        timestamp: now,
                        rawRSSI: rawRSSI,
                        filteredRSSI: filtered
                    )
                )
                if state.rssiHistory.count > AppConstants.rssiHistoryMaxCount {
                    state.rssiHistory.removeFirst(state.rssiHistory.count - AppConstants.rssiHistoryMaxCount)
                }
            }

            statesByUUID[uuid] = state
        }

        rebuildDevices()
    }

    private func resetBlueprints() {
        let now = Date()
        let blueprints: [VirtualBlueprint] = [
            VirtualBlueprint(
                uuid: Self.airPodsUUID,
                name: "AirPods Pro (Left Bud)",
                manufacturerDataHex: "4C000719010E2055AA",
                serviceUUIDs: ["184E"],
                baseDistanceMeters: 2.4,
                txPower: -59
            ),
            VirtualBlueprint(
                uuid: Self.pencilUUID,
                name: "Apple Pencil (Studio)",
                manufacturerDataHex: "4C00190204AA11",
                serviceUUIDs: ["1812", "180F"],
                baseDistanceMeters: 1.4,
                txPower: -62
            ),
            VirtualBlueprint(
                uuid: Self.fitbitUUID,
                name: "Fitbit Charge 6",
                manufacturerDataHex: "6B020105AA12",
                serviceUUIDs: ["180D", "ADABFB00-6E7D-4601-BDA2-BFFAA68956BA"],
                baseDistanceMeters: 4.2,
                txPower: -59
            ),
            VirtualBlueprint(
                uuid: Self.sonyUUID,
                name: "Sony WH-1000XM5",
                manufacturerDataHex: "2D0103004499",
                serviceUUIDs: ["184E", "180F"],
                baseDistanceMeters: 6.8,
                txPower: -59
            ),
            VirtualBlueprint(
                uuid: Self.unknownTagUUID,
                name: "",
                manufacturerDataHex: "4C0012190011223344",
                serviceUUIDs: ["FD44"],
                baseDistanceMeters: 3.1,
                txPower: -62
            )
        ]

        statesByUUID.removeAll()
        for bp in blueprints {
            // Pre-seed the unknown tag firstSeenAt back 60s so Unknown Tracker Watch can be demonstrated quickly
            let firstSeen = bp.uuid == Self.unknownTagUUID ? now.addingTimeInterval(-60) : now.addingTimeInterval(-6)
            let initialCount = bp.uuid == Self.unknownTagUUID ? 8 : 1
            statesByUUID[bp.uuid] = VirtualState(
                blueprint: bp,
                filterState: nil,
                rssiHistory: [],
                firstSeenAt: firstSeen,
                lastSeenAt: now,
                sightingCount: initialCount,
                lastRawRSSI: -65,
                isWhitelisted: false
            )
        }
    }

    private func rebuildDevices() {
        let mapped: [DiscoveredBLEDevice] = statesByUUID.values.compactMap { state in
            guard let filterState = state.filterState else { return nil }
            let rawData = dataFromHex(state.blueprint.manufacturerDataHex)
            let parsed = BLEManufacturerParser.parse(
                manufacturerData: rawData,
                serviceUUIDs: state.blueprint.serviceUUIDs,
                localName: state.blueprint.name,
                txPowerLevel: state.blueprint.txPower,
                isConnectable: true
            )

            let distance = RSSISignalFilter.estimateDistanceMeters(
                filteredRSSI: filterState.estimate,
                txPower: state.blueprint.txPower
            )
            let score = RSSISignalFilter.proximityScore(
                filteredRSSI: filterState.estimate,
                txPower: state.blueprint.txPower
            )
            let zone = RSSISignalFilter.zone(forScore: score)
            let trend = RSSISignalFilter.computeTrend(samples: state.rssiHistory)

            let isKnown = savedPeripheralUUIDs.contains(state.blueprint.uuid) || state.isWhitelisted
            let trackerStatus = BLEScannerService.evaluateTrackerAlert(
                isLikelyTracker: parsed.isLikelyTrackerBeacon,
                isSavedOrWhitelisted: isKnown,
                sightingCount: state.sightingCount,
                firstSeenAt: state.firstSeenAt,
                lastSeenAt: state.lastSeenAt,
                companyName: parsed.companyName
            )

            return DiscoveredBLEDevice(
                peripheralUUID: state.blueprint.uuid,
                name: parsed.displayName,
                category: parsed.inferredCategory,
                manufacturerName: parsed.companyName,
                rawRSSI: state.lastRawRSSI,
                filteredRSSI: filterState.estimate,
                estimatedDistanceMeters: distance,
                proximityScore: score,
                proximityZone: zone,
                trend: trend,
                rssiHistory: state.rssiHistory,
                firstSeenAt: state.firstSeenAt,
                lastSeenAt: state.lastSeenAt,
                sightingCount: state.sightingCount,
                isSimulated: true,
                isFlaggedUnknownTracker: trackerStatus.flagged,
                trackerAlertReason: trackerStatus.reason,
                advertisement: parsed.advertisement
            )
        }

        discoveredDevices = mapped.sorted { lhs, rhs in
            if abs(lhs.proximityScore - rhs.proximityScore) > 1.5 {
                return lhs.proximityScore > rhs.proximityScore
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    private func dataFromHex(_ hex: String) -> Data {
        var bytes: [UInt8] = []
        var idx = hex.startIndex
        while idx < hex.endIndex {
            let next = hex.index(idx, offsetBy: 2, limitedBy: hex.endIndex) ?? hex.endIndex
            if let byte = UInt8(hex[idx..<next], radix: 16) {
                bytes.append(byte)
            }
            idx = next
        }
        return Data(bytes)
    }
}
