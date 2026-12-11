import Foundation
import HealthKit
import Observation

public enum HealthKitSyncError: Error, LocalizedError {
    case unavailable
    case notAuthorized
    case invalidReading
    case syncFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unavailable:
            return L10n.tr("Apple Health is not available on this device.")
        case .notAuthorized:
            return L10n.tr("Apple Health permission has not been granted. Enable access in the Health app.")
        case .invalidReading:
            return L10n.tr("The blood pressure reading is outside physiological bounds.")
        case .syncFailed(let message):
            return message
        }
    }
}

public struct HealthKitImportedReading: Hashable, Sendable {
    public let sampleID: String
    public let systolic: Int
    public let diastolic: Int
    public let pulse: Int?
    public let measuredAt: Date

    public init(
        sampleID: String,
        systolic: Int,
        diastolic: Int,
        pulse: Int?,
        measuredAt: Date
    ) {
        self.sampleID = sampleID
        self.systolic = systolic
        self.diastolic = diastolic
        self.pulse = pulse
        self.measuredAt = measuredAt
    }
}

/// On-device Apple HealthKit bridge for reading and writing blood pressure correlations & heart rate.
/// IMPORTANT: Authorization is requested strictly on underlying HKQuantityTypes (systolic, diastolic, heartRate)
/// because passing HKCorrelationType(.bloodPressure) directly to requestAuthorization throws an exception on iOS.
@MainActor
@Observable
public final class HealthKitSyncService {
    public static let shared = HealthKitSyncService()

    public let isAvailable: Bool
    public var isAuthorized: Bool = false
    public var hasCompletedAuthorizationPrompt: Bool = false
    public var isSyncing: Bool = false
    public var lastSyncedAt: Date? = nil
    public var lastErrorMessage: String? = nil

    private let healthStore: HKHealthStore?
    private let defaults: UserDefaults

    private enum Keys {
        static let lastSyncedTimestamp = "pulselog.healthkit.lastSyncedAt"
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store
        let available = HKHealthStore.isHealthDataAvailable()
        self.isAvailable = available
        self.healthStore = available ? HKHealthStore() : nil

        let ts = store.double(forKey: Keys.lastSyncedTimestamp)
        if ts > 0 {
            self.lastSyncedAt = Date(timeIntervalSince1970: ts)
        }
        refreshAuthorizationState()
    }

    public func refreshAuthorizationState() {
        guard let healthStore,
              let sysType = HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic),
              let diaType = HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic) else {
            isAuthorized = false
            return
        }
        let sysStatus = healthStore.authorizationStatus(for: sysType)
        let diaStatus = healthStore.authorizationStatus(for: diaType)
        isAuthorized = (sysStatus == .sharingAuthorized && diaStatus == .sharingAuthorized)
    }

    public func requestAuthorization() async -> Bool {
        lastErrorMessage = nil
        guard isAvailable, let healthStore else {
            lastErrorMessage = HealthKitSyncError.unavailable.localizedDescription
            isAuthorized = false
            return false
        }

        guard let sysType = HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic),
              let diaType = HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic),
              let hrType = HKObjectType.quantityType(forIdentifier: .heartRate) else {
            lastErrorMessage = HealthKitSyncError.unavailable.localizedDescription
            return false
        }

        let shareTypes: Set<HKSampleType> = [sysType, diaType, hrType]
        let readTypes: Set<HKObjectType> = [sysType, diaType, hrType]

        do {
            let granted: Bool = try await withCheckedThrowingContinuation { continuation in
                healthStore.requestAuthorization(toShare: shareTypes, read: readTypes) { success, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: success)
                    }
                }
            }
            if granted {
                hasCompletedAuthorizationPrompt = true
            }
            refreshAuthorizationState()
            if !granted || !isAuthorized {
                lastErrorMessage = HealthKitSyncError.notAuthorized.localizedDescription
                return false
            }
            return true
        } catch {
            lastErrorMessage = error.localizedDescription
            isAuthorized = false
            return false
        }
    }

    @discardableResult
    public func saveReading(_ reading: BPReading) async throws -> String {
        guard isAvailable, let healthStore else {
            throw HealthKitSyncError.unavailable
        }
        guard BPFormatting.isValidBloodPressure(systolic: reading.systolic, diastolic: reading.diastolic) else {
            throw HealthKitSyncError.invalidReading
        }
        guard let sysType = HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic),
              let diaType = HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic),
              let bpCorrelationType = HKObjectType.correlationType(forIdentifier: .bloodPressure) else {
            throw HealthKitSyncError.unavailable
        }

        let sysAuthorized = healthStore.authorizationStatus(for: sysType) == .sharingAuthorized
        let diaAuthorized = healthStore.authorizationStatus(for: diaType) == .sharingAuthorized
        guard sysAuthorized && diaAuthorized else {
            refreshAuthorizationState()
            throw HealthKitSyncError.notAuthorized
        }

        let mmHg = HKUnit.millimeterOfMercury()
        let sysQuantity = HKQuantity(unit: mmHg, doubleValue: Double(reading.systolic))
        let diaQuantity = HKQuantity(unit: mmHg, doubleValue: Double(reading.diastolic))

        let metadata: [String: Any] = [
            HKMetadataKeyExternalUUID: reading.id.uuidString,
            HKMetadataKeyWasUserEntered: true
        ]

        let sysSample = HKQuantitySample(
            type: sysType,
            quantity: sysQuantity,
            start: reading.measuredAt,
            end: reading.measuredAt,
            metadata: metadata
        )
        let diaSample = HKQuantitySample(
            type: diaType,
            quantity: diaQuantity,
            start: reading.measuredAt,
            end: reading.measuredAt,
            metadata: metadata
        )

        let correlation = HKCorrelation(
            type: bpCorrelationType,
            start: reading.measuredAt,
            end: reading.measuredAt,
            objects: [sysSample, diaSample],
            metadata: metadata
        )

        var objectsToSave: [HKObject] = [correlation]

        if let pulse = reading.pulse,
           BPFormatting.isValidPulse(pulse),
           let hrType = HKObjectType.quantityType(forIdentifier: .heartRate),
           healthStore.authorizationStatus(for: hrType) == .sharingAuthorized {
            let bpmUnit = HKUnit.count().unitDivided(by: .minute())
            let hrQuantity = HKQuantity(unit: bpmUnit, doubleValue: Double(pulse))
            let hrSample = HKQuantitySample(
                type: hrType,
                quantity: hrQuantity,
                start: reading.measuredAt,
                end: reading.measuredAt,
                metadata: metadata
            )
            objectsToSave.append(hrSample)
        }

        try await saveObjects(objectsToSave, store: healthStore)
        recordSyncTimestamp()
        return correlation.uuid.uuidString
    }

    /// Exports local readings that have not yet been written to Apple Health (`healthKitSampleID == nil`)
    /// and updates `healthKitSampleID` on each successfully saved `BPReading`.
    public func exportUnsyncedReadings(_ readings: [BPReading]) async -> (exportedCount: Int, firstError: String?) {
        let unsynced = readings.filter { $0.healthKitSampleID == nil }
        guard !unsynced.isEmpty else {
            return (0, nil)
        }
        guard isAvailable else {
            return (0, HealthKitSyncError.unavailable.localizedDescription)
        }
        refreshAuthorizationState()
        guard isAuthorized else {
            return (0, HealthKitSyncError.notAuthorized.localizedDescription)
        }

        isSyncing = true
        defer { isSyncing = false }

        var exportedCount = 0
        var firstError: String? = nil
        for reading in unsynced {
            do {
                let sampleID = try await saveReading(reading)
                reading.healthKitSampleID = sampleID
                reading.updatedAt = Date()
                exportedCount += 1
            } catch {
                if firstError == nil {
                    firstError = error.localizedDescription
                }
            }
        }
        return (exportedCount, firstError)
    }

    public func fetchRecentReadings(
        since startDate: Date? = nil,
        limit: Int = 200
    ) async throws -> [HealthKitImportedReading] {
        guard isAvailable, let healthStore else {
            throw HealthKitSyncError.unavailable
        }
        guard let bpCorrelationType = HKObjectType.correlationType(forIdentifier: .bloodPressure),
              let sysType = HKObjectType.quantityType(forIdentifier: .bloodPressureSystolic),
              let diaType = HKObjectType.quantityType(forIdentifier: .bloodPressureDiastolic) else {
            throw HealthKitSyncError.unavailable
        }

        isSyncing = true
        lastErrorMessage = nil
        defer { isSyncing = false }

        let predicate: NSPredicate?
        if let startDate {
            predicate = HKQuery.predicateForSamples(withStart: startDate, end: nil, options: .strictStartDate)
        } else {
            predicate = nil
        }

        let correlations = try await queryCorrelations(
            type: bpCorrelationType,
            predicate: predicate,
            limit: limit,
            store: healthStore
        )

        guard !correlations.isEmpty else {
            recordSyncTimestamp()
            return []
        }

        // Batch-fetch heart rate samples spanning the fetched correlations so we avoid N+1 queries.
        let earliest = correlations.map(\.startDate).min() ?? Date()
        let latest = correlations.map(\.endDate).max() ?? Date()
        let hrSamples = (try? await queryHeartRates(
            from: earliest.addingTimeInterval(-180),
            to: latest.addingTimeInterval(180),
            store: healthStore
        )) ?? []

        let mmHg = HKUnit.millimeterOfMercury()
        let bpmUnit = HKUnit.count().unitDivided(by: .minute())

        var imported: [HealthKitImportedReading] = []
        imported.reserveCapacity(correlations.count)

        for correlation in correlations {
            let sysSample = correlation.objects(for: sysType).first as? HKQuantitySample
            let diaSample = correlation.objects(for: diaType).first as? HKQuantitySample
            guard let sysSample, let diaSample else { continue }

            let sys = Int(sysSample.quantity.doubleValue(for: mmHg).rounded())
            let dia = Int(diaSample.quantity.doubleValue(for: mmHg).rounded())
            guard BPFormatting.isValidBloodPressure(systolic: sys, diastolic: dia) else { continue }

            let nearestHR = hrSamples
                .min { abs($0.startDate.timeIntervalSince(correlation.startDate)) < abs($1.startDate.timeIntervalSince(correlation.startDate)) }
            let matchedPulse: Int?
            if let nearestHR, abs(nearestHR.startDate.timeIntervalSince(correlation.startDate)) <= 120 {
                let bpm = Int(nearestHR.quantity.doubleValue(for: bpmUnit).rounded())
                matchedPulse = BPFormatting.isValidPulse(bpm) ? bpm : nil
            } else {
                matchedPulse = nil
            }

            imported.append(
                HealthKitImportedReading(
                    sampleID: correlation.uuid.uuidString,
                    systolic: sys,
                    diastolic: dia,
                    pulse: matchedPulse,
                    measuredAt: correlation.startDate
                )
            )
        }

        recordSyncTimestamp()
        return imported
    }

    /// Returns new deduplicated `BPReading` objects ready for insertion into SwiftData.
    public func importNewReadings(
        existingReadings: [BPReading],
        profileID: UUID,
        since startDate: Date? = nil
    ) async throws -> [BPReading] {
        let fetched = try await fetchRecentReadings(since: startDate)
        var existingSampleIDs = Set(existingReadings.compactMap(\.healthKitSampleID))

        var newlyCreated: [BPReading] = []
        for item in fetched {
            if existingSampleIDs.contains(item.sampleID) {
                continue
            }
            let duplicateTimestamp = existingReadings.contains { existing in
                existing.profileID == profileID
                    && existing.systolic == item.systolic
                    && existing.diastolic == item.diastolic
                    && abs(existing.measuredAt.timeIntervalSince(item.measuredAt)) <= 60
            }
            if duplicateTimestamp {
                continue
            }

            existingSampleIDs.insert(item.sampleID)
            let reading = BPReading(
                profileID: profileID,
                systolic: item.systolic,
                diastolic: item.diastolic,
                pulse: item.pulse,
                measuredAt: item.measuredAt,
                arm: .left,
                posture: .seated,
                tags: [],
                medicationNote: "",
                notes: L10n.tr("Imported from Apple Health"),
                healthKitSampleID: item.sampleID
            )
            newlyCreated.append(reading)
        }
        return newlyCreated
    }

    // MARK: - Private Async Bridges

    private func recordSyncTimestamp() {
        let now = Date()
        lastSyncedAt = now
        defaults.set(now.timeIntervalSince1970, forKey: Keys.lastSyncedTimestamp)
    }

    private func saveObjects(_ objects: [HKObject], store: HKHealthStore) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            store.save(objects) { success, error in
                if let error {
                    continuation.resume(throwing: HealthKitSyncError.syncFailed(error.localizedDescription))
                } else if success {
                    continuation.resume(returning: ())
                } else {
                    continuation.resume(throwing: HealthKitSyncError.notAuthorized)
                }
            }
        }
    }

    private func queryCorrelations(
        type: HKCorrelationType,
        predicate: NSPredicate?,
        limit: Int,
        store: HKHealthStore
    ) async throws -> [HKCorrelation] {
        try await withCheckedThrowingContinuation { continuation in
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: limit,
                sortDescriptors: [sort]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: HealthKitSyncError.syncFailed(error.localizedDescription))
                    return
                }
                let correlations = (samples as? [HKCorrelation]) ?? []
                continuation.resume(returning: correlations)
            }
            store.execute(query)
        }
    }

    private func queryHeartRates(
        from startDate: Date,
        to endDate: Date,
        store: HKHealthStore
    ) async throws -> [HKQuantitySample] {
        guard let hrType = HKObjectType.quantityType(forIdentifier: .heartRate) else {
            return []
        }
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: [])
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: hrType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: (samples as? [HKQuantitySample]) ?? [])
            }
            store.execute(query)
        }
    }
}
