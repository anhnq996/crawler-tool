import AVFoundation
import Foundation
import Observation
import Speech

private final class SpeechCaptureBridge: @unchecked Sendable {
    private let lock = NSLock()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var audioEngine: AVAudioEngine?
    private var hasInstalledTap = false
    private var activeTaskToken: UInt64 = 0
    private var completedTaskToken: UInt64 = 0

    func start(
        recognizer: SFSpeechRecognizer,
        useMicrophoneTap: Bool,
        onResult: @escaping @Sendable (String, Bool) -> Void,
        onError: @escaping @Sendable (Error) -> Void
    ) throws {
        stop()

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        lock.lock()
        activeTaskToken &+= 1
        let taskToken = activeTaskToken
        lock.unlock()

        if useMicrophoneTap {
            let engine = AVAudioEngine()
            let inputNode = engine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                throw NSError(
                    domain: AppConstants.bundleIdentifier,
                    code: 3001,
                    userInfo: [NSLocalizedDescriptionKey: L10n.tr("Microphone input format is unavailable for speech tracking.")]
                )
            }

            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                self?.appendPCMBuffer(buffer)
            }

            do {
                engine.prepare()
                try engine.start()
            } catch {
                inputNode.removeTap(onBus: 0)
                throw error
            }

            lock.lock()
            guard activeTaskToken == taskToken else {
                lock.unlock()
                inputNode.removeTap(onBus: 0)
                if engine.isRunning {
                    engine.stop()
                }
                return
            }
            self.audioEngine = engine
            self.hasInstalledTap = true
            self.recognitionRequest = request
            lock.unlock()
        } else {
            lock.lock()
            guard activeTaskToken == taskToken else {
                lock.unlock()
                return
            }
            self.recognitionRequest = request
            lock.unlock()
        }

        let task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }

            if let result {
                var shouldEmitResult = false
                self.lock.lock()
                if self.activeTaskToken == taskToken && self.completedTaskToken != taskToken {
                    shouldEmitResult = true
                    if result.isFinal {
                        self.completedTaskToken = taskToken
                    }
                }
                self.lock.unlock()

                if shouldEmitResult {
                    onResult(result.bestTranscription.formattedString, result.isFinal)
                }
            }

            if let error {
                var shouldEmitError = false
                self.lock.lock()
                if self.activeTaskToken == taskToken && self.completedTaskToken != taskToken {
                    self.completedTaskToken = taskToken
                    shouldEmitError = true
                }
                self.lock.unlock()

                if shouldEmitError {
                    onError(error)
                }
            }
        }

        lock.lock()
        if activeTaskToken == taskToken {
            self.recognitionTask = task
            lock.unlock()
        } else {
            lock.unlock()
            request.endAudio()
            task.cancel()
        }
    }

    func appendPCMBuffer(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        let request = recognitionRequest
        lock.unlock()
        request?.append(buffer)
    }

    func appendSampleBuffer(_ sampleBuffer: CMSampleBuffer) {
        lock.lock()
        let request = recognitionRequest
        lock.unlock()
        request?.appendAudioSampleBuffer(sampleBuffer)
    }

    func stop() {
        lock.lock()
        activeTaskToken &+= 1
        let engine = audioEngine
        let hadTap = hasInstalledTap
        let request = recognitionRequest
        let task = recognitionTask

        audioEngine = nil
        hasInstalledTap = false
        recognitionRequest = nil
        recognitionTask = nil
        lock.unlock()

        if let engine {
            if hadTap {
                engine.inputNode.removeTap(onBus: 0)
            }
            if engine.isRunning {
                engine.stop()
            }
        }
        request?.endAudio()
        task?.cancel()
    }
}

@MainActor
@Observable
public final class VoiceTrackingEngine: CameraAudioSampleConsumer {
    public static let shared = VoiceTrackingEngine()

    public private(set) var authorizationStatus: SFSpeechRecognizerAuthorizationStatus = .notDetermined
    public private(set) var isListening: Bool = false
    public private(set) var isPausedForSilence: Bool = false
    public private(set) var isSimulatedVoiceMode: Bool = false
    public private(set) var currentWordIndex: Int = 0
    public private(set) var totalWordCount: Int = 0
    public private(set) var matchConfidence: Double = 0.0
    public private(set) var lastRecognizedSnippet: String = ""
    public private(set) var statusBannerMessage: String? = nil

    private let bridge = SpeechCaptureBridge()
    private var scriptTokens: [ScriptWordToken] = []
    private var sessionGeneration: Int = 0
    private var lastSpeechTimestamp: Date?
    private var silenceWatchdogTask: Task<Void, Never>?
    private var simulatedVoiceTask: Task<Void, Never>?
    private var autoPauseEnabled: Bool = true
    private var activeLocale: Locale = .current
    private var usingExternalCameraAudio: Bool = false
    private var consecutiveSpeechRestarts: Int = 0
    private var lastRestartAt: Date?
    private var onFallbackToConstantWPM: (() -> Void)?

    public var isUsingExternalCameraAudio: Bool {
        usingExternalCameraAudio
    }

    public init() {
        refreshAuthorizationStatus()
    }

    public static func speechLocaleCandidates(for locale: Locale) -> [String] {
        let raw = locale.identifier.replacingOccurrences(of: "_", with: "-")
        let effective = (raw.isEmpty || raw == AppLanguages.systemCode)
            ? Locale.current.identifier.replacingOccurrences(of: "_", with: "-")
            : raw

        var candidates: [String] = []
        if !effective.isEmpty {
            candidates.append(effective)
        }

        let resolvedLocale = Locale(identifier: effective)
        let lang = resolvedLocale.language.languageCode?.identifier ?? ""
        let script = resolvedLocale.language.script?.identifier ?? ""
        let region = resolvedLocale.region?.identifier ?? ""

        let canonicalKey = !script.isEmpty ? "\(lang)-\(script)" : (!region.isEmpty ? "\(lang)-\(region)" : lang)
        let speechMap: [String: [String]] = [
            "en": ["en-US", "en-GB"],
            "en-US": ["en-US", "en-GB"],
            "en-GB": ["en-GB", "en-US"],
            "vi": ["vi-VN"],
            "ja": ["ja-JP"],
            "ko": ["ko-KR"],
            "de": ["de-DE"],
            "fr": ["fr-FR"],
            "es": ["es-ES", "es-MX"],
            "it": ["it-IT"],
            "pt-BR": ["pt-BR", "pt-PT"],
            "pt-PT": ["pt-PT", "pt-BR"],
            "nl": ["nl-NL"],
            "pl": ["pl-PL"],
            "sv": ["sv-SE"],
            "da": ["da-DK"],
            "nb": ["nb-NO"],
            "no": ["nb-NO"],
            "fi": ["fi-FI"],
            "cs": ["cs-CZ"],
            "tr": ["tr-TR"],
            "zh-Hans": ["zh-CN", "zh-Hans-CN", "zh-Hans"],
            "zh-CN": ["zh-CN", "zh-Hans-CN"],
            "zh-Hant": ["zh-TW", "zh-HK", "zh-Hant-TW", "zh-Hant"],
            "zh-TW": ["zh-TW", "zh-Hant-TW"],
            "zh-HK": ["zh-HK", "zh-TW"],
            "th": ["th-TH"],
            "id": ["id-ID"]
        ]

        if let mapped = speechMap[canonicalKey] {
            candidates.append(contentsOf: mapped)
        }
        if let mappedLang = speechMap[lang] {
            candidates.append(contentsOf: mappedLang)
        }
        if !lang.isEmpty {
            candidates.append(lang)
        }

        var deduplicated: [String] = []
        var seen = Set<String>()
        for candidate in candidates where !candidate.isEmpty && seen.insert(candidate).inserted {
            deduplicated.append(candidate)
        }
        return deduplicated
    }

    public static func resolveSpeechRecognizer(for locale: Locale) -> SFSpeechRecognizer? {
        let supported = SFSpeechRecognizer.supportedLocales()
        let candidates = speechLocaleCandidates(for: locale)

        for candidate in candidates {
            let loc = Locale(identifier: candidate)
            if supported.contains(loc), let recognizer = SFSpeechRecognizer(locale: loc) {
                return recognizer
            }
            if let direct = supported.first(where: {
                $0.identifier.replacingOccurrences(of: "_", with: "-").caseInsensitiveCompare(candidate) == .orderedSame
            }), let recognizer = SFSpeechRecognizer(locale: direct) {
                return recognizer
            }
        }

        let resolvedLang = Locale(identifier: candidates.first ?? "en-US").language.languageCode?.identifier
        if let resolvedLang,
           let langMatch = supported.first(where: { $0.language.languageCode?.identifier == resolvedLang }),
           let recognizer = SFSpeechRecognizer(locale: langMatch) {
            return recognizer
        }

        return SFSpeechRecognizer() ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    }

    public func refreshAuthorizationStatus() {
        authorizationStatus = SFSpeechRecognizer.authorizationStatus()
    }

    public func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        let current = SFSpeechRecognizer.authorizationStatus()
        if current != .notDetermined {
            authorizationStatus = current
            return current
        }

        let resolved: SFSpeechRecognizerAuthorizationStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
        authorizationStatus = resolved
        return resolved
    }

    public func configureScript(_ text: String, resetIndex: Bool = true) {
        scriptTokens = VoiceSyncMatcher.tokenize(text)
        totalWordCount = scriptTokens.count
        if resetIndex {
            currentWordIndex = 0
            matchConfidence = 0.0
            lastRecognizedSnippet = ""
        } else {
            currentWordIndex = min(currentWordIndex, max(0, scriptTokens.count - 1))
        }
    }

    public func seekToWordIndex(_ index: Int) {
        guard !scriptTokens.isEmpty else {
            currentWordIndex = 0
            return
        }
        currentWordIndex = min(max(0, index), scriptTokens.count - 1)
    }

    public func start(
        scriptText: String,
        startWordIndex: Int,
        locale: Locale,
        useExternalCameraAudio: Bool,
        simulateInDemoMode: Bool,
        autoPauseOnSilence: Bool,
        onFallbackToConstantWPM: @escaping () -> Void
    ) async -> Bool {
        stop()

        sessionGeneration += 1
        let activeGeneration = sessionGeneration

        configureScript(scriptText, resetIndex: false)
        seekToWordIndex(startWordIndex)
        self.activeLocale = locale
        self.usingExternalCameraAudio = useExternalCameraAudio
        self.autoPauseEnabled = autoPauseOnSilence
        self.onFallbackToConstantWPM = onFallbackToConstantWPM
        self.statusBannerMessage = nil
        self.isPausedForSilence = false
        self.lastSpeechTimestamp = nil
        self.consecutiveSpeechRestarts = 0
        self.lastRestartAt = nil

        guard !scriptTokens.isEmpty else {
            statusBannerMessage = L10n.tr("Add script text before enabling Voice Sync.")
            return false
        }

        if simulateInDemoMode {
            startSimulatedVoiceSync(generation: activeGeneration)
            return true
        }

        let authStatus = await requestSpeechAuthorization()
        guard activeGeneration == sessionGeneration else {
            return false
        }
        guard authStatus == .authorized else {
            statusBannerMessage = L10n.tr("Speech Recognition unavailable — fell back to Constant WPM scrolling.")
            onFallbackToConstantWPM()
            return false
        }

        let recognizer = Self.resolveSpeechRecognizer(for: locale)

        guard let recognizer, recognizer.isAvailable else {
            statusBannerMessage = L10n.tr("On-device Speech Recognizer is temporarily unavailable — using Constant WPM scrolling.")
            onFallbackToConstantWPM()
            return false
        }

        if !useExternalCameraAudio {
            let audioSession = AVAudioSession.sharedInstance()
            try? audioSession.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try? audioSession.setActive(true)
        }

        do {
            try bridge.start(
                recognizer: recognizer,
                useMicrophoneTap: !useExternalCameraAudio,
                onResult: { [weak self] transcript, isFinal in
                    Task { @MainActor [weak self] in
                        self?.handleTranscriptUpdate(transcript, isFinal: isFinal, generation: activeGeneration)
                    }
                },
                onError: { [weak self] error in
                    Task { @MainActor [weak self] in
                        self?.handleSpeechError(error, generation: activeGeneration)
                    }
                }
            )
            isListening = true
            isSimulatedVoiceMode = false
            startSilenceWatchdog(generation: activeGeneration)
            return true
        } catch {
            statusBannerMessage = L10n.tr("Voice Sync fell back to Constant WPM: %@", error.localizedDescription)
            onFallbackToConstantWPM()
            return false
        }
    }

    public func stop() {
        let shouldDeactivateMicSession = isListening && !usingExternalCameraAudio && !isSimulatedVoiceMode
        sessionGeneration += 1
        silenceWatchdogTask?.cancel()
        silenceWatchdogTask = nil
        simulatedVoiceTask?.cancel()
        simulatedVoiceTask = nil
        bridge.stop()
        isListening = false
        isPausedForSilence = false
        isSimulatedVoiceMode = false
        consecutiveSpeechRestarts = 0
        lastRestartAt = nil
        if shouldDeactivateMicSession {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    public var currentProgressFraction: Double {
        VoiceSyncMatcher.progressFraction(wordIndex: currentWordIndex, totalWords: totalWordCount)
    }

    public nonisolated func receiveAudioSampleBuffer(_ sampleBuffer: CMSampleBuffer) {
        bridge.appendSampleBuffer(sampleBuffer)
    }

    private func handleTranscriptUpdate(_ transcript: String, isFinal: Bool, generation: Int) {
        guard isListening, generation == sessionGeneration else { return }
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        consecutiveSpeechRestarts = 0
        lastSpeechTimestamp = Date()
        isPausedForSilence = false

        let words = trimmed.split(separator: " ")
        lastRecognizedSnippet = words.suffix(4).joined(separator: " ")

        let result = VoiceSyncMatcher.match(
            spokenTranscript: trimmed,
            currentWordIndex: currentWordIndex,
            tokens: scriptTokens
        )
        if result.didAdvance {
            currentWordIndex = result.matchedWordIndex
            matchConfidence = result.confidence
        }

        if isFinal && !result.isAtEnd {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(120))
                await self?.restartRecognitionWindow(generation: generation)
            }
        }
    }

    private func handleSpeechError(_ error: Error, generation: Int) {
        guard isListening, generation == sessionGeneration else { return }
        let nsError = error as NSError
        // Code 216 / 203 / 1110 are normal silence or end-of-utterance restarts from Apple Speech framework
        if nsError.domain == "kAFAssistantErrorDomain" || nsError.code == 1110 {
            let now = Date()
            if let last = lastRestartAt, now.timeIntervalSince(last) < 10.0 {
                consecutiveSpeechRestarts += 1
            } else {
                consecutiveSpeechRestarts = 1
            }
            lastRestartAt = now

            if consecutiveSpeechRestarts < 5 {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(150))
                    await self?.restartRecognitionWindow(generation: generation)
                }
                return
            }
        }
        stop()
        statusBannerMessage = L10n.tr("Voice Sync switched to Constant WPM scrolling.")
        onFallbackToConstantWPM?()
    }

    private func restartRecognitionWindow(generation: Int) async {
        guard isListening, generation == sessionGeneration, !isSimulatedVoiceMode else { return }
        guard let recognizer = Self.resolveSpeechRecognizer(for: activeLocale),
              recognizer.isAvailable else {
            stop()
            statusBannerMessage = L10n.tr("On-device Speech Recognizer is temporarily unavailable — using Constant WPM scrolling.")
            onFallbackToConstantWPM?()
            return
        }
        do {
            try bridge.start(
                recognizer: recognizer,
                useMicrophoneTap: !usingExternalCameraAudio,
                onResult: { [weak self] transcript, isFinal in
                    Task { @MainActor [weak self] in
                        self?.handleTranscriptUpdate(transcript, isFinal: isFinal, generation: generation)
                    }
                },
                onError: { [weak self] error in
                    Task { @MainActor [weak self] in
                        self?.handleSpeechError(error, generation: generation)
                    }
                }
            )
        } catch {
            stop()
            statusBannerMessage = L10n.tr("Voice Sync switched to Constant WPM scrolling.")
            onFallbackToConstantWPM?()
        }
    }

    private func startSilenceWatchdog(generation: Int) {
        silenceWatchdogTask?.cancel()
        silenceWatchdogTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled, let self, self.isListening, generation == self.sessionGeneration else {
                    return
                }
                if self.autoPauseEnabled {
                    self.isPausedForSilence = VoiceSyncMatcher.shouldPauseForSilence(
                        lastSpeechAt: self.lastSpeechTimestamp
                    )
                } else {
                    self.isPausedForSilence = false
                }
            }
        }
    }

    private func startSimulatedVoiceSync(generation: Int) {
        let activeGeneration = generation
        isListening = true
        isSimulatedVoiceMode = true
        isPausedForSilence = false
        statusBannerMessage = L10n.tr("Simulated Voice Sync active for Studio Demo.")

        simulatedVoiceTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(420))
                guard !Task.isCancelled, let self, self.isListening, activeGeneration == self.sessionGeneration else {
                    return
                }
                guard !self.scriptTokens.isEmpty else { continue }
                if self.currentWordIndex < self.scriptTokens.count - 1 {
                    let nextIndex = self.currentWordIndex + 1
                    let token = self.scriptTokens[nextIndex]
                    let result = VoiceSyncMatcher.match(
                        spokenTranscript: token.rawText,
                        currentWordIndex: self.currentWordIndex,
                        tokens: self.scriptTokens
                    )
                    if result.didAdvance {
                        self.currentWordIndex = result.matchedWordIndex
                        self.matchConfidence = result.confidence
                        self.lastRecognizedSnippet = token.rawText
                        self.lastSpeechTimestamp = Date()
                    }
                }
            }
        }
    }
}
