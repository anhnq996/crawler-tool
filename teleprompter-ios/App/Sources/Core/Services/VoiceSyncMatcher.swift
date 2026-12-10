import Foundation

public struct ScriptWordToken: Equatable, Hashable, Sendable {
    public let index: Int
    public let rawText: String
    public let normalized: String
    public let folded: String

    public init(index: Int, rawText: String, normalized: String, folded: String) {
        self.index = index
        self.rawText = rawText
        self.normalized = normalized
        self.folded = folded
    }
}

public struct VoiceMatchResult: Equatable, Sendable {
    public let matchedWordIndex: Int
    public let confidence: Double
    public let didAdvance: Bool
    public let isAtEnd: Bool

    public init(
        matchedWordIndex: Int,
        confidence: Double,
        didAdvance: Bool,
        isAtEnd: Bool
    ) {
        self.matchedWordIndex = matchedWordIndex
        self.confidence = confidence
        self.didAdvance = didAdvance
        self.isAtEnd = isAtEnd
    }
}

/// Pure, deterministic speech-to-script alignment engine using a bounded forward lookahead
/// window and Levenshtein fuzzy similarity so skipped or slightly misrecognized words never stall scrolling.
public enum VoiceSyncMatcher {
    public static func tokenize(_ text: String) -> [ScriptWordToken] {
        guard !text.isEmpty else { return [] }
        var tokens: [ScriptWordToken] = []
        let range = text.startIndex..<text.endIndex
        text.enumerateSubstrings(in: range, options: [.byWords]) { substring, _, _, _ in
            guard let raw = substring else { return }
            let trimmed = raw.trimmingCharacters(in: .punctuationCharacters.union(.symbols))
            guard !trimmed.isEmpty else { return }
            let lower = trimmed.lowercased()
            let folded = lower.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            tokens.append(
                ScriptWordToken(
                    index: tokens.count,
                    rawText: trimmed,
                    normalized: lower,
                    folded: folded
                )
            )
        }
        return tokens
    }

    public static func match(
        spokenTranscript: String,
        currentWordIndex: Int,
        tokens: [ScriptWordToken],
        lookaheadWindow: Int = AppConstants.voiceLookaheadWindow
    ) -> VoiceMatchResult {
        guard !tokens.isEmpty else {
            return VoiceMatchResult(matchedWordIndex: 0, confidence: 0, didAdvance: false, isAtEnd: true)
        }

        let clampedCurrent = min(max(0, currentWordIndex), tokens.count - 1)
        let spokenTokens = tokenize(spokenTranscript)
        guard !spokenTokens.isEmpty else {
            return VoiceMatchResult(
                matchedWordIndex: clampedCurrent,
                confidence: 0,
                didAdvance: false,
                isAtEnd: clampedCurrent >= tokens.count - 1
            )
        }

        let recentSpoken = Array(spokenTokens.suffix(5))
        let searchStart = clampedCurrent
        let searchEnd = min(tokens.count - 1, clampedCurrent + max(1, lookaheadWindow))

        var bestIndex = clampedCurrent
        var bestScore = 0.0

        for candidateIndex in searchStart...searchEnd {
            let candidate = tokens[candidateIndex]
            let lastSpoken = recentSpoken[recentSpoken.count - 1]
            let headScore = wordSimilarity(lastSpoken, candidate)

            // Try matching against trailing 2-word or 3-word phrases anchored at candidateIndex
            var phraseScore = headScore
            var matchedWords = headScore >= 0.72 ? 1 : 0

            if recentSpoken.count >= 2 && candidateIndex >= 1 {
                let prevSpoken = recentSpoken[recentSpoken.count - 2]
                let prevExact = wordSimilarity(prevSpoken, tokens[candidateIndex - 1])
                let prevSkipOne = candidateIndex >= 2
                    ? wordSimilarity(prevSpoken, tokens[candidateIndex - 2]) * 0.92
                    : 0.0
                let bestPrev = max(prevExact, prevSkipOne)

                if bestPrev >= 0.72 && headScore >= 0.65 {
                    phraseScore = (headScore + bestPrev) * 0.92
                    matchedWords = 2
                } else if bestPrev >= 0.85 && candidateIndex - clampedCurrent <= 4 {
                    // Handles final spoken token slightly misheard when preceding word clearly matched
                    phraseScore = max(phraseScore, bestPrev * 0.88)
                }
            }

            if recentSpoken.count >= 3 && candidateIndex >= 2 && matchedWords >= 2 {
                let thirdSpoken = recentSpoken[recentSpoken.count - 3]
                let thirdSim = wordSimilarity(thirdSpoken, tokens[candidateIndex - 2])
                if thirdSim >= 0.72 {
                    phraseScore += thirdSim * 0.45
                    matchedWords = 3
                }
            }

            // Guard against stray 1-2 char stopwords jumping far ahead on single-word coincidence
            let jumpDistance = candidateIndex - clampedCurrent
            if matchedWords < 2 && candidate.folded.count <= 2 && jumpDistance > 3 {
                continue
            }
            if matchedWords == 0 {
                continue
            }

            let distancePenalty = Double(jumpDistance) * 0.035
            let netScore = phraseScore - distancePenalty

            if netScore > bestScore {
                bestScore = netScore
                bestIndex = candidateIndex
            }
        }

        // Fallback: if trailing word was noise/filler, test second-to-last spoken word within narrow window
        if bestScore < 0.65 && recentSpoken.count >= 2 {
            let penultSpoken = recentSpoken[recentSpoken.count - 2]
            let narrowEnd = min(tokens.count - 1, clampedCurrent + min(5, max(1, lookaheadWindow)))
            for candidateIndex in searchStart...narrowEnd {
                let sim = wordSimilarity(penultSpoken, tokens[candidateIndex])
                guard sim >= 0.84 else { continue }
                if tokens[candidateIndex].folded.count <= 2 && candidateIndex - clampedCurrent > 2 {
                    continue
                }
                let net = sim - Double(candidateIndex - clampedCurrent) * 0.04
                if net > bestScore {
                    bestScore = net
                    bestIndex = candidateIndex
                }
            }
        }

        let didAdvance = bestIndex > clampedCurrent && bestScore >= 0.62
        let finalIndex = didAdvance ? bestIndex : clampedCurrent
        let normalizedConfidence = min(1.0, max(0.0, bestScore / 1.85))
        let isAtEnd = finalIndex >= tokens.count - 1

        return VoiceMatchResult(
            matchedWordIndex: finalIndex,
            confidence: didAdvance ? normalizedConfidence : 0.0,
            didAdvance: didAdvance,
            isAtEnd: isAtEnd
        )
    }

    public static func wordSimilarity(_ lhs: ScriptWordToken, _ rhs: ScriptWordToken) -> Double {
        if lhs.normalized == rhs.normalized || lhs.folded == rhs.folded {
            return 1.0
        }
        let a = lhs.folded
        let b = rhs.folded
        let maxLen = max(a.count, b.count)
        guard maxLen > 0 else { return 0.0 }

        if min(a.count, b.count) >= 4 && (a.hasPrefix(b) || b.hasPrefix(a)) && abs(a.count - b.count) <= 2 {
            return 0.86
        }

        let distance = levenshteinDistance(Array(a), Array(b))
        let ratio = 1.0 - (Double(distance) / Double(maxLen))
        return max(0.0, ratio)
    }

    public static func shouldPauseForSilence(
        lastSpeechAt: Date?,
        now: Date = Date(),
        thresholdSeconds: TimeInterval = AppConstants.voiceSilencePauseSeconds
    ) -> Bool {
        guard let lastSpeechAt else { return false }
        return now.timeIntervalSince(lastSpeechAt) >= thresholdSeconds
    }

    public static func progressFraction(wordIndex: Int, totalWords: Int) -> Double {
        guard totalWords > 1 else { return totalWords == 1 ? 1.0 : 0.0 }
        let clamped = min(max(0, wordIndex), totalWords - 1)
        return Double(clamped) / Double(totalWords - 1)
    }

    private static func levenshteinDistance(_ lhs: [Character], _ rhs: [Character]) -> Int {
        if lhs.isEmpty { return rhs.count }
        if rhs.isEmpty { return lhs.count }

        var prev = Array(0...rhs.count)
        var curr = Array(repeating: 0, count: rhs.count + 1)

        for i in 1...lhs.count {
            curr[0] = i
            for j in 1...rhs.count {
                let cost = lhs[i - 1] == rhs[j - 1] ? 0 : 1
                curr[j] = min(
                    prev[j] + 1,
                    curr[j - 1] + 1,
                    prev[j - 1] + cost
                )
            }
            swap(&prev, &curr)
        }
        return prev[rhs.count]
    }
}
