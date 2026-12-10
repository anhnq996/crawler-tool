import XCTest
@testable import Teleprompter

final class VoiceSyncMatcherTests: XCTestCase {
    func testTokenizePreservesOrderAndStripsPunctuation() {
        let script = "Welcome back, creators! Today we test CueLens—zero cloud uploads."
        let tokens = VoiceSyncMatcher.tokenize(script)

        XCTAssertEqual(tokens.count, 10)
        XCTAssertEqual(tokens[0].normalized, "welcome")
        XCTAssertEqual(tokens[2].normalized, "creators")
        XCTAssertEqual(tokens[9].normalized, "uploads")
        XCTAssertEqual(tokens.map(\.index), Array(0..<10))
    }

    func testExactSequentialAdvanceAndCompletion() {
        let tokens = VoiceSyncMatcher.tokenize("Start your camera lens check right now")
        let step1 = VoiceSyncMatcher.match(
            spokenTranscript: "start your camera",
            currentWordIndex: 0,
            tokens: tokens
        )
        XCTAssertTrue(step1.didAdvance)
        XCTAssertEqual(step1.matchedWordIndex, 2)
        XCTAssertFalse(step1.isAtEnd)

        let step2 = VoiceSyncMatcher.match(
            spokenTranscript: "camera lens check right now",
            currentWordIndex: step1.matchedWordIndex,
            tokens: tokens
        )
        XCTAssertTrue(step2.didAdvance)
        XCTAssertEqual(step2.matchedWordIndex, 6)
        XCTAssertTrue(step2.isAtEnd)
    }

    func testFuzzyLookaheadRecoversWhenWordsSkippedOrMisrecognized() {
        let tokens = VoiceSyncMatcher.tokenize(
            "Place your teleprompter script directly below the front camera lens for natural eye contact"
        )
        // Speaker skips "script directly" and Speech slightly misrecognizes "teleprompter" -> "teleprompters"
        let result = VoiceSyncMatcher.match(
            spokenTranscript: "place your teleprompters below the front",
            currentWordIndex: 0,
            tokens: tokens,
            lookaheadWindow: 12
        )
        XCTAssertTrue(result.didAdvance)
        XCTAssertEqual(result.matchedWordIndex, 7) // "front"
    }

    func testShortStopwordDoesNotJumpFarAheadOnSingleCoincidence() {
        let tokens = VoiceSyncMatcher.tokenize(
            "Welcome studio creators today let us focus on lighting framing audio and pacing in every take"
        )
        // Single short token "in" far ahead at index 13 should not jump from index 0
        let result = VoiceSyncMatcher.match(
            spokenTranscript: "in",
            currentWordIndex: 0,
            tokens: tokens,
            lookaheadWindow: 15
        )
        XCTAssertFalse(result.didAdvance)
        XCTAssertEqual(result.matchedWordIndex, 0)
    }

    func testSilencePauseDetectionAndProgressFraction() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertFalse(VoiceSyncMatcher.shouldPauseForSilence(lastSpeechAt: nil, now: now))
        XCTAssertFalse(VoiceSyncMatcher.shouldPauseForSilence(lastSpeechAt: now.addingTimeInterval(-0.6), now: now, thresholdSeconds: 1.4))
        XCTAssertTrue(VoiceSyncMatcher.shouldPauseForSilence(lastSpeechAt: now.addingTimeInterval(-1.6), now: now, thresholdSeconds: 1.4))

        XCTAssertEqual(VoiceSyncMatcher.progressFraction(wordIndex: 0, totalWords: 11), 0.0, accuracy: 0.001)
        XCTAssertEqual(VoiceSyncMatcher.progressFraction(wordIndex: 5, totalWords: 11), 0.5, accuracy: 0.001)
        XCTAssertEqual(VoiceSyncMatcher.progressFraction(wordIndex: 10, totalWords: 11), 1.0, accuracy: 0.001)
    }
}
