import AVFoundation
import Foundation
import Observation
import UIKit

/// Synthesizes Geiger-style sonar ping audio (`AVAudioEngine`) and synchronized haptic pulses
/// whose pitch and cadence accelerate smoothly as the user approaches the lost BLE device.
@MainActor
@Observable
public final class ProximityFeedbackEngine {
    public static let shared = ProximityFeedbackEngine()

    public var isRunning: Bool = false
    public var isAudioUnavailable: Bool = false

    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var audioFormat: AVAudioFormat?
    private var loopTask: Task<Void, Never>?

    private var currentScore: Double = 0
    private var audioEnabled: Bool = true
    private var hapticsEnabled: Bool = true

    public init() {}

    public func updateTelemetry(
        proximityScore: Double,
        audioEnabled: Bool,
        hapticsEnabled: Bool
    ) {
        self.currentScore = min(100.0, max(0.0, proximityScore))
        self.audioEnabled = audioEnabled
        self.hapticsEnabled = hapticsEnabled
    }

    public func start(
        proximityScore: Double,
        audioEnabled: Bool,
        hapticsEnabled: Bool
    ) {
        updateTelemetry(
            proximityScore: proximityScore,
            audioEnabled: audioEnabled,
            hapticsEnabled: hapticsEnabled
        )
        guard !isRunning else { return }

        isRunning = true
        if audioEnabled {
            setupAudioEngineIfNeeded()
        }

        loopTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.isRunning else { return }
                self.triggerSinglePulse()
                let intervalMs = Self.cadenceMilliseconds(for: self.currentScore)
                try? await Task.sleep(for: .milliseconds(intervalMs))
            }
        }
    }

    public func stop() {
        loopTask?.cancel()
        loopTask = nil
        isRunning = false
        playerNode?.stop()
        if let engine = audioEngine, engine.isRunning {
            engine.pause()
        }
    }

    public static func cadenceMilliseconds(for score: Double) -> Int {
        let clamped = min(100.0, max(0.0, score))
        let ratio = clamped / 100.0
        // Smooth nonlinear curve: ~1550ms when cold -> ~210ms when found
        let ms = 1550.0 - (pow(ratio, 0.85) * 1340.0)
        return max(200, min(1600, Int(ms.rounded())))
    }

    public static func pingFrequencyHz(for score: Double) -> Double {
        let clamped = min(100.0, max(0.0, score))
        return 440.0 + (clamped / 100.0) * 600.0
    }

    private func triggerSinglePulse() {
        let score = currentScore
        if hapticsEnabled {
            let style: UIImpactFeedbackGenerator.FeedbackStyle
            if score >= 88.0 {
                style = .heavy
            } else if score >= 55.0 {
                style = .medium
            } else {
                style = .light
            }
            let generator = UIImpactFeedbackGenerator(style: style)
            generator.prepare()
            generator.impactOccurred(intensity: CGFloat(0.45 + (score / 100.0) * 0.55))
        }

        if audioEnabled {
            playSonarBeep(frequencyHz: Self.pingFrequencyHz(for: score))
        }
    }

    private func setupAudioEngineIfNeeded() {
        if audioEngine != nil && playerNode != nil && audioFormat != nil {
            if let engine = audioEngine, !engine.isRunning {
                try? engine.start()
            }
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            let engine = AVAudioEngine()
            let player = AVAudioPlayerNode()
            guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1) else {
                isAudioUnavailable = true
                return
            }

            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            try engine.start()

            self.audioEngine = engine
            self.playerNode = player
            self.audioFormat = format
            self.isAudioUnavailable = false
        } catch {
            // Silent graceful fallback when simulator or system audio session is unavailable
            self.isAudioUnavailable = true
        }
    }

    private func playSonarBeep(frequencyHz: Double) {
        if audioEngine == nil {
            setupAudioEngineIfNeeded()
        }
        guard !isAudioUnavailable,
              let engine = audioEngine,
              let player = playerNode,
              let format = audioFormat else {
            return
        }

        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                isAudioUnavailable = true
                return
            }
        }

        let sampleRate = format.sampleRate
        let durationSeconds = 0.065
        let frameCount = AVAudioFrameCount(sampleRate * durationSeconds)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
        buffer.frameLength = frameCount

        guard let channelData = buffer.floatChannelData?[0] else { return }
        let twoPiF = 2.0 * Double.pi * frequencyHz
        let total = Int(frameCount)
        for i in 0..<total {
            let t = Double(i) / sampleRate
            let attack = min(1.0, Double(i) / 140.0)
            let decay = exp(-t * 42.0)
            let sample = sin(twoPiF * t) * attack * decay * 0.24
            channelData[i] = Float(sample)
        }

        if !player.isPlaying {
            player.play()
        }
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
    }
}
