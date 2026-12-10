import Foundation

public struct RecognizedTextObservation: Hashable, Sendable {
    public let text: String
    public let midY: Double
    public let minX: Double
    public let height: Double
    public let confidence: Float

    public init(
        text: String,
        midY: Double,
        minX: Double,
        height: Double,
        confidence: Float = 1.0
    ) {
        self.text = text
        self.midY = midY
        self.minX = minX
        self.height = height
        self.confidence = confidence
    }
}

public struct ParsedBPReading: Hashable, Sendable {
    public let systolic: Int?
    public let diastolic: Int?
    public let pulse: Int?
    public let confidence: Double
    public let needsConfirmation: Bool
    public let warnings: [String]
    public let rawLines: [String]

    public var hasCompleteBP: Bool {
        systolic != nil && diastolic != nil
    }

    public var isPhysiologicallyValid: Bool {
        guard let systolic, let diastolic else { return false }
        return BPFormatting.isValidBloodPressure(systolic: systolic, diastolic: diastolic)
    }

    public init(
        systolic: Int?,
        diastolic: Int?,
        pulse: Int?,
        confidence: Double,
        needsConfirmation: Bool = true,
        warnings: [String] = [],
        rawLines: [String] = []
    ) {
        self.systolic = systolic
        self.diastolic = diastolic
        self.pulse = pulse
        self.confidence = min(1.0, max(0.0, confidence))
        self.needsConfirmation = needsConfirmation
        self.warnings = warnings
        self.rawLines = rawLines
    }
}

/// Pure-Swift deterministic parser extracting Systolic, Diastolic, and Pulse values
/// from digital blood pressure monitor LCD displays and printed health logs.
/// Enforces strict `systolic > diastolic` validation so readings are never silently swapped.
public enum BPReadingParser {
    private static let systolicRange = 70...260
    private static let diastolicRange = 40...160
    private static let pulseRange = 35...220
    private static let minNormalPulsePressure = 15

    public static func parse(observations: [RecognizedTextObservation]) -> ParsedBPReading {
        // Vision coordinates use bottom-left origin: larger midY is higher on screen.
        let sorted = observations.sorted { lhs, rhs in
            if abs(lhs.midY - rhs.midY) > 0.03 {
                return lhs.midY > rhs.midY
            }
            return lhs.minX < rhs.minX
        }
        let lines = sorted.map(\.text)
        return parse(lines: lines)
    }

    public static func parse(lines: [String]) -> ParsedBPReading {
        let cleanedLines = lines
            .map { separateMergedBPLabels(in: $0.trimmingCharacters(in: .whitespacesAndNewlines)) }
            .filter { !$0.isEmpty }

        guard !cleanedLines.isEmpty else {
            return ParsedBPReading(
                systolic: nil,
                diastolic: nil,
                pulse: nil,
                confidence: 0.0,
                needsConfirmation: true,
                warnings: [L10n.tr("No numbers were detected. Please enter your reading manually.")],
                rawLines: []
            )
        }

        // Strategy 1: Explicit slash pair e.g. "128/82" or "134 / 86 mmHg"
        if let slashResult = parseSlashFormat(lines: cleanedLines) {
            return slashResult
        }

        // Strategy 2: Labeled monitor displays (SYS / DIA / PUL, English & Vietnamese)
        if let labeledResult = parseLabeledLines(lines: cleanedLines) {
            return labeledResult
        }

        // Strategy 3: Classic stacked digital cuff LCD (Top = SYS, Middle = DIA, Bottom = PUL)
        if let stackedResult = parseStackedDisplay(lines: cleanedLines) {
            return stackedResult
        }

        return ParsedBPReading(
            systolic: nil,
            diastolic: nil,
            pulse: nil,
            confidence: 0.0,
            needsConfirmation: true,
            warnings: [L10n.tr("Could not reliably identify Systolic and Diastolic values. Please verify and enter manually.")],
            rawLines: cleanedLines
        )
    }

    // MARK: - Strategy 1: Explicit Slash Pair

    private static func parseSlashFormat(lines: [String]) -> ParsedBPReading? {
        // Avoid confusing calendar dates like 12/10/2026 or 08/25 with BP readings.
        let slashPattern = #"(?<![0-9/])\b(\d{2,3})\s*/\s*(\d{2,3})\b(?![0-9/])"#
        guard let regex = try? NSRegularExpression(pattern: slashPattern) else { return nil }

        for line in lines {
            let sanitized = stripNoisePatterns(from: line)
            let nsLine = sanitized as NSString
            let matches = regex.matches(in: sanitized, range: NSRange(location: 0, length: nsLine.length))
            for match in matches {
                guard match.numberOfRanges >= 3,
                      let sys = Int(nsLine.substring(with: match.range(at: 1))),
                      let dia = Int(nsLine.substring(with: match.range(at: 2))) else {
                    continue
                }
                // Reject obvious calendar dates like 12/31 or 10/12 (sys < 70)
                guard systolicRange.contains(sys),
                      diastolicRange.contains(dia),
                      sys > dia,
                      (sys - dia) >= minNormalPulsePressure else {
                    continue
                }

                let pulse = extractLabeledPulse(from: lines) ?? extractTrailingPulse(from: sanitized, excluding: [sys, dia])
                return ParsedBPReading(
                    systolic: sys,
                    diastolic: dia,
                    pulse: pulse,
                    confidence: pulse != nil ? 0.94 : 0.88,
                    needsConfirmation: true,
                    warnings: [],
                    rawLines: lines
                )
            }
        }
        return nil
    }

    // MARK: - Strategy 2: Labeled Lines (SYS / DIA / PUL)

    private static func parseLabeledLines(lines: [String]) -> ParsedBPReading? {
        var systolic: Int?
        var diastolic: Int?
        var pulse: Int?

        for (index, rawLine) in lines.enumerated() {
            let lower = normalizedLabelText(rawLine)
            let sameLineNumbers = extractStandaloneIntegers(from: stripNoisePatterns(from: rawLine))
            let nextLineNumbers: [Int] = (index + 1 < lines.count)
                ? extractStandaloneIntegers(from: stripNoisePatterns(from: lines[index + 1]))
                : []
            let prevLineNumbers: [Int] = (index > 0)
                ? extractStandaloneIntegers(from: stripNoisePatterns(from: lines[index - 1]))
                : []

            if systolic == nil && containsSystolicLabel(lower) {
                systolic = pickFirst(in: sameLineNumbers, range: systolicRange)
                    ?? pickFirst(in: nextLineNumbers, range: systolicRange)
                    ?? pickFirst(in: prevLineNumbers, range: systolicRange)
            }

            if diastolic == nil && containsDiastolicLabel(lower) {
                diastolic = pickFirst(in: sameLineNumbers, range: diastolicRange)
                    ?? pickFirst(in: nextLineNumbers, range: diastolicRange)
                    ?? pickFirst(in: prevLineNumbers, range: diastolicRange)
            }

            if pulse == nil && containsPulseLabel(lower) {
                pulse = pickFirst(in: sameLineNumbers, range: pulseRange)
                    ?? pickFirst(in: nextLineNumbers, range: pulseRange)
                    ?? pickFirst(in: prevLineNumbers, range: pulseRange)
            }
        }

        // If labels exist for SYS & DIA, verify strict systolic > diastolic.
        if let sys = systolic, let dia = diastolic {
            if sys > dia && BPFormatting.isValidBloodPressure(systolic: sys, diastolic: dia) {
                var warnings: [String] = []
                if (sys - dia) < minNormalPulsePressure {
                    warnings.append(L10n.tr("Systolic and Diastolic are unusually close. Please verify against your monitor."))
                }
                let confidence = pulse != nil ? 0.93 : 0.86
                return ParsedBPReading(
                    systolic: sys,
                    diastolic: dia,
                    pulse: pulse,
                    confidence: warnings.isEmpty ? confidence : 0.72,
                    needsConfirmation: true,
                    warnings: warnings,
                    rawLines: lines
                )
            } else {
                // Never silently swap invalid labeled values — warn and reject.
                return ParsedBPReading(
                    systolic: nil,
                    diastolic: nil,
                    pulse: pulse,
                    confidence: 0.25,
                    needsConfirmation: true,
                    warnings: [L10n.tr("Detected Systolic was not greater than Diastolic. Please verify and enter manually.")],
                    rawLines: lines
                )
            }
        }

        return nil
    }

    // MARK: - Strategy 3: Unlabeled Vertical Stacked Monitor Display

    private static func parseStackedDisplay(lines: [String]) -> ParsedBPReading? {
        var candidates: [Int] = []
        for line in lines {
            let cleaned = stripNoisePatterns(from: line)
            let ints = extractStandaloneIntegers(from: cleaned)
            for value in ints {
                if (35...260).contains(value) {
                    candidates.append(value)
                }
            }
        }

        guard candidates.count >= 2 else { return nil }

        let labeledPulse = extractLabeledPulse(from: lines)

        // Classic 3-number stacked LCD: [SYS, DIA, PUL]
        if candidates.count >= 3 {
            let top = candidates[0]
            let mid = candidates[1]
            let bottom = candidates[2]

            if systolicRange.contains(top),
               diastolicRange.contains(mid),
               top > mid,
               (top - mid) >= minNormalPulsePressure {
                let resolvedPulse: Int?
                if let labeledPulse, pulseRange.contains(labeledPulse) {
                    resolvedPulse = labeledPulse
                } else if pulseRange.contains(bottom) {
                    resolvedPulse = bottom
                } else {
                    resolvedPulse = nil
                }

                var warnings: [String] = []
                var confidence = 0.82

                // Guard against the real-world Run #15 complaint: Diastolic vs Pulse confusion!
                if let p = resolvedPulse,
                   diastolicRange.contains(p),
                   pulseRange.contains(mid),
                   p > mid,
                   (top - p) >= minNormalPulsePressure,
                   labeledPulse == nil {
                    confidence = 0.72
                    warnings.append(L10n.tr("Please verify Diastolic and Pulse match your monitor screen."))
                }

                return ParsedBPReading(
                    systolic: top,
                    diastolic: mid,
                    pulse: resolvedPulse,
                    confidence: confidence,
                    needsConfirmation: true,
                    warnings: warnings,
                    rawLines: lines
                )
            }
        }

        // 2-number display (or 3 numbers where first wasn't SYS, e.g. memory slot number slipped in)
        for i in 0..<(candidates.count - 1) {
            let sys = candidates[i]
            let dia = candidates[i + 1]
            if systolicRange.contains(sys),
               diastolicRange.contains(dia),
               sys > dia,
               (sys - dia) >= minNormalPulsePressure {
                let maybePulse: Int?
                if let labeledPulse, pulseRange.contains(labeledPulse) {
                    maybePulse = labeledPulse
                } else if i + 2 < candidates.count, pulseRange.contains(candidates[i + 2]) {
                    maybePulse = candidates[i + 2]
                } else {
                    maybePulse = nil
                }

                var warnings: [String] = []
                if i > 0 {
                    warnings.append(L10n.tr("Extra numbers were detected on screen. Please verify all values."))
                }
                return ParsedBPReading(
                    systolic: sys,
                    diastolic: dia,
                    pulse: maybePulse,
                    confidence: i == 0 ? 0.78 : 0.65,
                    needsConfirmation: true,
                    warnings: warnings,
                    rawLines: lines
                )
            }
        }

        return nil
    }

    // MARK: - Normalization & Token Extraction Helpers

    /// Separates merged LCD label+number tokens (e.g., `"SYS128"`, `"DIA82"`, `"PUL72"`, `"HR68"`)
    /// so label detection matches and model-number stripping never deletes real vitals.
    private static func separateMergedBPLabels(in line: String) -> String {
        guard let regex = try? NSRegularExpression(
            pattern: #"(?i)\b(SYS|DIA|PUL|HR)\s*[:=]?\s*(\d{2,3})\b"#
        ) else {
            return line
        }
        let range = NSRange(location: 0, length: (line as NSString).length)
        return regex.stringByReplacingMatches(in: line, range: range, withTemplate: "$1 $2")
    }

    private static func stripNoisePatterns(from line: String) -> String {
        var text = separateMergedBPLabels(in: line)
        // Fix common 7-segment LCD OCR confusions only when adjacent to digits (e.g. "12O" -> "120", "12O/8O" -> "120/80")
        text = fixSevenSegmentDigits(text)

        let noisePatterns = [
            // ISO or slash full dates: 2026-12-10, 12/10/2026, 12.10.2026
            #"\b\d{4}[-/.]\d{1,2}[-/.]\d{1,2}\b"#,
            #"\b\d{1,2}[-/.]\d{1,2}[-/.]\d{2,4}\b"#,
            // Clock times: 08:30, 8:45 AM, 20:15
            #"\b\d{1,2}:\d{2}(?:\s*[APap][Mm])?\b"#,
            // Model numbers like HEM-7120, BP7450, BM28, UA-651
            #"\b[A-Za-z]{2,4}[-]?\d{2,5}[A-Za-z]?\b"#,
            // Memory slot indicators like M1, M12, MEM 14, NO.3
            #"(?i)\b(?:MEM|MEMORY|NO\.?|M)\s*#?\s*\d{1,3}\b"#,
            // Battery percentages like 98%
            #"\b\d{1,3}%"#
        ]

        for pattern in noisePatterns {
            if let regex = try? NSRegularExpression(pattern: pattern) {
                let range = NSRange(location: 0, length: (text as NSString).length)
                text = regex.stringByReplacingMatches(in: text, range: range, withTemplate: " ")
            }
        }

        return text
    }

    private static func fixSevenSegmentDigits(_ input: String) -> String {
        // Only substitute O/o -> 0 or I/l -> 1 inside digit-heavy tokens (e.g. "12O", "8O", "l18", "12O/8O")
        let tokens = input.split(separator: " ", omittingEmptySubsequences: false)
        let fixed = tokens.map { rawToken -> String in
            let token = String(rawToken)
            let digitCount = token.filter(\.isNumber).count
            let maxLength = token.contains("/") ? 7 : 4
            guard digitCount >= 1 && token.count <= maxLength else { return token }
            let allowedChars = CharacterSet(charactersIn: "0123456789OoIl/")
            guard token.unicodeScalars.allSatisfy({ allowedChars.contains($0) }) else {
                return token
            }
            return token
                .replacingOccurrences(of: "O", with: "0")
                .replacingOccurrences(of: "o", with: "0")
                .replacingOccurrences(of: "I", with: "1")
                .replacingOccurrences(of: "l", with: "1")
        }
        return fixed.joined(separator: " ")
    }

    private static func extractStandaloneIntegers(from text: String) -> [Int] {
        guard let regex = try? NSRegularExpression(pattern: #"(?<![A-Za-z0-9.])\d{2,3}(?![A-Za-z0-9.])"#) else {
            return []
        }
        let nsText = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsText.length))
        return matches.compactMap { Int(nsText.substring(with: $0.range)) }
    }

    private static func extractLabeledPulse(from lines: [String]) -> Int? {
        for (index, rawLine) in lines.enumerated() {
            let lower = normalizedLabelText(rawLine)
            guard containsPulseLabel(lower) else { continue }
            let same = extractStandaloneIntegers(from: stripNoisePatterns(from: rawLine))
            if let hit = pickFirst(in: same, range: pulseRange) {
                return hit
            }
            if index + 1 < lines.count {
                let next = extractStandaloneIntegers(from: stripNoisePatterns(from: lines[index + 1]))
                if let hit = pickFirst(in: next, range: pulseRange) {
                    return hit
                }
            }
            if index > 0 {
                let prev = extractStandaloneIntegers(from: stripNoisePatterns(from: lines[index - 1]))
                if let hit = pickFirst(in: prev, range: pulseRange) {
                    return hit
                }
            }
        }
        return nil
    }

    private static func extractTrailingPulse(from sanitizedLine: String, excluding: [Int]) -> Int? {
        let ints = extractStandaloneIntegers(from: sanitizedLine)
        for value in ints where !excluding.contains(value) && pulseRange.contains(value) {
            return value
        }
        return nil
    }

    private static func pickFirst(in numbers: [Int], range: ClosedRange<Int>) -> Int? {
        numbers.first { range.contains($0) }
    }

    private static func normalizedLabelText(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    private static func containsSystolicLabel(_ normalizedLower: String) -> Bool {
        let patterns = [
            #"\bsys\b"#,
            #"\bsystolic\b"#,
            #"\btam\s*thu\b"#,
            #"\bupper\b"#
        ]
        return matchesAny(normalizedLower, patterns: patterns)
    }

    private static func containsDiastolicLabel(_ normalizedLower: String) -> Bool {
        let patterns = [
            #"\bdia\b"#,
            #"\bdiastolic\b"#,
            #"\btam\s*truong\b"#,
            #"\blower\b"#
        ]
        return matchesAny(normalizedLower, patterns: patterns)
    }

    private static func containsPulseLabel(_ normalizedLower: String) -> Bool {
        let patterns = [
            #"\bpul\b"#,
            #"\bpulse\b"#,
            #"\bbpm\b"#,
            #"\bhr\b"#,
            #"\bheart\s*rate\b"#,
            #"/min\b"#,
            #"\bnhip\s*tim\b"#,
            #"\bmach\b"#,
            #"\bp\s*[:=]"#
        ]
        return matchesAny(normalizedLower, patterns: patterns)
    }

    private static func matchesAny(_ text: String, patterns: [String]) -> Bool {
        let nsText = text as NSString
        let range = NSRange(location: 0, length: nsText.length)
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
               regex.firstMatch(in: text, range: range) != nil {
                return true
            }
        }
        return false
    }
}
