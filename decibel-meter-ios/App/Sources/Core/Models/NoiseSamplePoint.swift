import Foundation
import SwiftData

@Model
public final class NoiseSamplePoint {
    public var id: UUID = UUID()
    public var sessionID: UUID = UUID()
    public var timestamp: Date = Date()
    public var elapsedSeconds: Double = 0
    public var decibelValue: Double = 0
    public var peakDecibelValue: Double = 0
    public var weightingRaw: String = FrequencyWeighting.aWeighted.rawValue
    public var isExceedance: Bool = false
    public var session: NoiseSession? = nil

    public init(
        id: UUID = UUID(),
        sessionID: UUID = UUID(),
        timestamp: Date = Date(),
        elapsedSeconds: Double = 0,
        decibelValue: Double = 0,
        peakDecibelValue: Double = 0,
        weighting: FrequencyWeighting = .aWeighted,
        isExceedance: Bool = false,
        session: NoiseSession? = nil
    ) {
        self.id = id
        self.sessionID = session?.id ?? sessionID
        self.timestamp = timestamp
        self.elapsedSeconds = max(0, elapsedSeconds)
        self.decibelValue = decibelValue
        self.peakDecibelValue = max(decibelValue, peakDecibelValue)
        self.weightingRaw = weighting.rawValue
        self.isExceedance = isExceedance
        self.session = session
    }

    public var weighting: FrequencyWeighting {
        get { FrequencyWeighting(rawValue: weightingRaw) ?? .aWeighted }
        set { weightingRaw = newValue.rawValue }
    }

    public var exposureZone: NoiseExposureZone {
        NoiseExposureZone.from(decibels: decibelValue)
    }
}
