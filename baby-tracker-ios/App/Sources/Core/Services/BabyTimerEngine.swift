import Foundation
import Observation

public struct PersistedNursingState: Codable, Equatable, Sendable {
    public var babyID: UUID?
    public var activeSide: BreastSide?
    public var isPaused: Bool
    public var leftAccumulatedSeconds: TimeInterval
    public var rightAccumulatedSeconds: TimeInterval
    public var segmentStartedAt: Date?
    public var sessionStartedAt: Date?
    public var lastActiveSide: BreastSide

    public init(
        babyID: UUID? = nil,
        activeSide: BreastSide? = nil,
        isPaused: Bool = false,
        leftAccumulatedSeconds: TimeInterval = 0,
        rightAccumulatedSeconds: TimeInterval = 0,
        segmentStartedAt: Date? = nil,
        sessionStartedAt: Date? = nil,
        lastActiveSide: BreastSide = .left
    ) {
        self.babyID = babyID
        self.activeSide = activeSide
        self.isPaused = isPaused
        self.leftAccumulatedSeconds = max(0, leftAccumulatedSeconds)
        self.rightAccumulatedSeconds = max(0, rightAccumulatedSeconds)
        self.segmentStartedAt = segmentStartedAt
        self.sessionStartedAt = sessionStartedAt
        self.lastActiveSide = lastActiveSide
    }

    public var hasActiveSession: Bool {
        sessionStartedAt != nil && babyID != nil
    }

    public var isRunning: Bool {
        hasActiveSession && !isPaused && activeSide != nil && segmentStartedAt != nil
    }
}

public struct PersistedSleepState: Codable, Equatable, Sendable {
    public var babyID: UUID?
    public var sleepType: SleepType
    public var isPaused: Bool
    public var accumulatedSeconds: TimeInterval
    public var segmentStartedAt: Date?
    public var sessionStartedAt: Date?

    public init(
        babyID: UUID? = nil,
        sleepType: SleepType = .nap,
        isPaused: Bool = false,
        accumulatedSeconds: TimeInterval = 0,
        segmentStartedAt: Date? = nil,
        sessionStartedAt: Date? = nil
    ) {
        self.babyID = babyID
        self.sleepType = sleepType
        self.isPaused = isPaused
        self.accumulatedSeconds = max(0, accumulatedSeconds)
        self.segmentStartedAt = segmentStartedAt
        self.sessionStartedAt = sessionStartedAt
    }

    public var hasActiveSession: Bool {
        sessionStartedAt != nil && babyID != nil
    }

    public var isRunning: Bool {
        hasActiveSession && !isPaused && segmentStartedAt != nil
    }
}

public struct CompletedNursingPayload: Equatable, Sendable {
    public let babyID: UUID
    public let startedAt: Date
    public let endedAt: Date
    public let leftSeconds: Int
    public let rightSeconds: Int
    public let lastSide: BreastSide
}

public struct CompletedSleepPayload: Equatable, Sendable {
    public let babyID: UUID
    public let startedAt: Date
    public let endedAt: Date
    public let durationSeconds: Int
    public let sleepType: SleepType
}

/// Persistent wall-clock timer engine for Left/Right nursing and Nap/Night sleep.
/// Persists every segment transition immediately to App Group UserDefaults so backgrounding,
/// screen lock, or app termination never drops elapsed time or leaves the UI stuck on one breast side.
@MainActor
@Observable
public final class BabyTimerEngine {
    public static let shared = BabyTimerEngine()

    public private(set) var nursing: PersistedNursingState
    public private(set) var sleep: PersistedSleepState
    public private(set) var nextRecommendedSideByBaby: [String: String]

    private let defaults: UserDefaults

    private enum Keys {
        static let nursingState = "cribnote.timer.nursing.v1"
        static let sleepState = "cribnote.timer.sleep.v1"
        static let nextSideMap = "cribnote.timer.nextSideByBaby.v1"
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store

        let decoder = JSONDecoder()
        if let data = store.data(forKey: Keys.nursingState),
           let decoded = try? decoder.decode(PersistedNursingState.self, from: data) {
            self.nursing = decoded
        } else {
            self.nursing = PersistedNursingState()
        }

        if let data = store.data(forKey: Keys.sleepState),
           let decoded = try? decoder.decode(PersistedSleepState.self, from: data) {
            self.sleep = decoded
        } else {
            self.sleep = PersistedSleepState()
        }

        if let savedMap = store.dictionary(forKey: Keys.nextSideMap) as? [String: String] {
            self.nextRecommendedSideByBaby = savedMap
        } else {
            self.nextRecommendedSideByBaby = [:]
        }
    }

    public var hasAnyRunningTimer: Bool {
        nursing.isRunning || sleep.isRunning
    }

    // MARK: - Nursing Left / Right Persistence & Anti-Stuck State Machine

    public func isNursingActive(for babyID: UUID) -> Bool {
        nursing.hasActiveSession && nursing.babyID == babyID
    }

    public func leftSeconds(for babyID: UUID, at now: Date = Date()) -> TimeInterval {
        guard isNursingActive(for: babyID) else { return 0 }
        var total = nursing.leftAccumulatedSeconds
        if !nursing.isPaused, nursing.activeSide == .left, let start = nursing.segmentStartedAt {
            total += max(0, now.timeIntervalSince(start))
        }
        return total
    }

    public func rightSeconds(for babyID: UUID, at now: Date = Date()) -> TimeInterval {
        guard isNursingActive(for: babyID) else { return 0 }
        var total = nursing.rightAccumulatedSeconds
        if !nursing.isPaused, nursing.activeSide == .right, let start = nursing.segmentStartedAt {
            total += max(0, now.timeIntervalSince(start))
        }
        return total
    }

    public func totalNursingSeconds(for babyID: UUID, at now: Date = Date()) -> TimeInterval {
        leftSeconds(for: babyID, at: now) + rightSeconds(for: babyID, at: now)
    }

    public func recommendedNextSide(for babyID: UUID, fallbackLastSide: BreastSide? = nil) -> BreastSide {
        if let raw = nextRecommendedSideByBaby[babyID.uuidString],
           let stored = BreastSide(rawValue: raw) {
            return stored
        }
        if let fallbackLastSide {
            return fallbackLastSide.opposite
        }
        return .left
    }

    public func setRecommendedNextSide(_ side: BreastSide, for babyID: UUID) {
        nextRecommendedSideByBaby[babyID.uuidString] = side.rawValue
        persistNextSideMap()
    }

    public func toggleRecommendedNextSide(for babyID: UUID, fallbackLastSide: BreastSide? = nil) {
        let current = recommendedNextSide(for: babyID, fallbackLastSide: fallbackLastSide)
        setRecommendedNextSide(current.opposite, for: babyID)
    }

    /// Tapping Left or Right:
    /// - If idle (or belonging to another baby with 0s), starts on `side`.
    /// - If currently running on `side`, pauses and banks elapsed time cleanly.
    /// - If currently running on the opposite side, banks opposite side and immediately starts `side` (never stuck!).
    /// - If paused on either side, resumes immediately on `side`.
    public func startOrToggleNursing(side: BreastSide, babyID: UUID, at now: Date = Date()) {
        if !isNursingActive(for: babyID) {
            nursing = PersistedNursingState(
                babyID: babyID,
                activeSide: side,
                isPaused: false,
                leftAccumulatedSeconds: 0,
                rightAccumulatedSeconds: 0,
                segmentStartedAt: now,
                sessionStartedAt: now,
                lastActiveSide: side
            )
            persistNursing()
            return
        }

        if !nursing.isPaused {
            bankRunningNursingSegment(at: now)
            if nursing.activeSide == side {
                nursing.isPaused = true
                nursing.segmentStartedAt = nil
            } else {
                nursing.activeSide = side
                nursing.lastActiveSide = side
                nursing.isPaused = false
                nursing.segmentStartedAt = now
            }
        } else {
            nursing.activeSide = side
            nursing.lastActiveSide = side
            nursing.isPaused = false
            nursing.segmentStartedAt = now
        }
        persistNursing()
    }

    /// Explicitly switches active nursing side without pausing, banking elapsed time on the previous side.
    public func switchNursingSide(to side: BreastSide, babyID: UUID, at now: Date = Date()) {
        if !isNursingActive(for: babyID) {
            startOrToggleNursing(side: side, babyID: babyID, at: now)
            return
        }
        if !nursing.isPaused {
            bankRunningNursingSegment(at: now)
        }
        nursing.activeSide = side
        nursing.lastActiveSide = side
        nursing.isPaused = false
        nursing.segmentStartedAt = now
        persistNursing()
    }

    public func pauseNursing(for babyID: UUID, at now: Date = Date()) {
        guard isNursingActive(for: babyID), !nursing.isPaused else { return }
        bankRunningNursingSegment(at: now)
        nursing.isPaused = true
        nursing.segmentStartedAt = nil
        persistNursing()
    }

    public func resumeNursing(for babyID: UUID, at now: Date = Date()) {
        guard isNursingActive(for: babyID), nursing.isPaused else { return }
        let side = nursing.activeSide ?? nursing.lastActiveSide
        nursing.activeSide = side
        nursing.lastActiveSide = side
        nursing.isPaused = false
        nursing.segmentStartedAt = now
        persistNursing()
    }

    public func finishNursing(for babyID: UUID, at now: Date = Date()) -> CompletedNursingPayload? {
        guard isNursingActive(for: babyID), let start = nursing.sessionStartedAt else {
            return nil
        }
        if !nursing.isPaused {
            bankRunningNursingSegment(at: now)
        }

        var leftSecs = Int(nursing.leftAccumulatedSeconds.rounded())
        var rightSecs = Int(nursing.rightAccumulatedSeconds.rounded())
        let finalSide = nursing.activeSide ?? nursing.lastActiveSide

        if leftSecs == 0 && rightSecs == 0 {
            if finalSide == .left {
                leftSecs = 1
            } else {
                rightSecs = 1
            }
        }

        let safeEnd = now >= start ? now : start
        let payload = CompletedNursingPayload(
            babyID: babyID,
            startedAt: start,
            endedAt: safeEnd,
            leftSeconds: leftSecs,
            rightSeconds: rightSecs,
            lastSide: finalSide
        )

        nextRecommendedSideByBaby[babyID.uuidString] = finalSide.opposite.rawValue
        persistNextSideMap()

        nursing = PersistedNursingState()
        persistNursing()
        return payload
    }

    public func discardNursing(for babyID: UUID) {
        guard isNursingActive(for: babyID) else { return }
        nursing = PersistedNursingState()
        persistNursing()
    }

    private func bankRunningNursingSegment(at now: Date) {
        guard !nursing.isPaused, let start = nursing.segmentStartedAt else { return }
        let delta = max(0, now.timeIntervalSince(start))
        switch nursing.activeSide {
        case .left:
            nursing.leftAccumulatedSeconds += delta
        case .right:
            nursing.rightAccumulatedSeconds += delta
        case .none:
            break
        }
    }

    // MARK: - Sleep (Nap / Night) Persistence

    public func isSleepActive(for babyID: UUID) -> Bool {
        sleep.hasActiveSession && sleep.babyID == babyID
    }

    public func sleepSeconds(for babyID: UUID, at now: Date = Date()) -> TimeInterval {
        guard isSleepActive(for: babyID) else { return 0 }
        var total = sleep.accumulatedSeconds
        if !sleep.isPaused, let start = sleep.segmentStartedAt {
            total += max(0, now.timeIntervalSince(start))
        }
        return total
    }

    public func startSleep(type: SleepType, babyID: UUID, at now: Date = Date()) {
        if isSleepActive(for: babyID) {
            sleep.sleepType = type
            if sleep.isPaused {
                sleep.isPaused = false
                sleep.segmentStartedAt = now
            }
            persistSleep()
            return
        }

        sleep = PersistedSleepState(
            babyID: babyID,
            sleepType: type,
            isPaused: false,
            accumulatedSeconds: 0,
            segmentStartedAt: now,
            sessionStartedAt: now
        )
        persistSleep()
    }

    public func toggleSleepPause(for babyID: UUID, at now: Date = Date()) {
        guard isSleepActive(for: babyID) else { return }
        if !sleep.isPaused {
            if let start = sleep.segmentStartedAt {
                sleep.accumulatedSeconds += max(0, now.timeIntervalSince(start))
            }
            sleep.isPaused = true
            sleep.segmentStartedAt = nil
        } else {
            sleep.isPaused = false
            sleep.segmentStartedAt = now
        }
        persistSleep()
    }

    public func setSleepType(_ type: SleepType, for babyID: UUID) {
        guard isSleepActive(for: babyID) else { return }
        sleep.sleepType = type
        persistSleep()
    }

    public func finishSleep(for babyID: UUID, at now: Date = Date()) -> CompletedSleepPayload? {
        guard isSleepActive(for: babyID), let start = sleep.sessionStartedAt else {
            return nil
        }
        if !sleep.isPaused, let segStart = sleep.segmentStartedAt {
            sleep.accumulatedSeconds += max(0, now.timeIntervalSince(segStart))
        }

        let secs = max(60, Int(sleep.accumulatedSeconds.rounded()))
        let safeEnd = now >= start ? now : start
        let payload = CompletedSleepPayload(
            babyID: babyID,
            startedAt: start,
            endedAt: safeEnd,
            durationSeconds: secs,
            sleepType: sleep.sleepType
        )

        sleep = PersistedSleepState()
        persistSleep()
        return payload
    }

    public func discardSleep(for babyID: UUID) {
        guard isSleepActive(for: babyID) else { return }
        sleep = PersistedSleepState()
        persistSleep()
    }

    public func clearAll() {
        nursing = PersistedNursingState()
        sleep = PersistedSleepState()
        nextRecommendedSideByBaby = [:]
        persistNursing()
        persistSleep()
        persistNextSideMap()
    }

    // MARK: - Persistence Helpers

    private func persistNursing() {
        if let data = try? JSONEncoder().encode(nursing) {
            defaults.set(data, forKey: Keys.nursingState)
        }
    }

    private func persistSleep() {
        if let data = try? JSONEncoder().encode(sleep) {
            defaults.set(data, forKey: Keys.sleepState)
        }
    }

    private func persistNextSideMap() {
        defaults.set(nextRecommendedSideByBaby, forKey: Keys.nextSideMap)
    }
}
