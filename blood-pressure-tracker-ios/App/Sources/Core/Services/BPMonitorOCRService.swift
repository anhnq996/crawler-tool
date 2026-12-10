import CoreGraphics
import Foundation
import ImageIO
import Vision

public enum BPMonitorOCRError: Error, LocalizedError {
    case noTextDetected
    case recognitionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .noTextDetected:
            return L10n.tr("No readable numbers were found on the blood pressure monitor.")
        case .recognitionFailed(let reason):
            return reason
        }
    }
}

/// On-device Apple Vision OCR service tailored for digital blood pressure monitor displays.
/// Always accepts explicit `CGImagePropertyOrientation` so physical iPhone camera EXIF rotation never breaks OCR.
public final class BPMonitorOCRService: Sendable {
    public static let shared = BPMonitorOCRService()

    public init() {}

    public func recognizeObservations(
        from image: CGImage,
        orientation: CGImagePropertyOrientation = .up,
        preferredLanguages: [String] = ["en-US"],
        usesLanguageCorrection: Bool = false
    ) async throws -> [RecognizedTextObservation] {
        try await Task.detached(priority: .userInitiated) {
            var observations: [RecognizedTextObservation] = []
            var recognitionError: Error?

            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    recognitionError = error
                    return
                }
                guard let results = request.results as? [VNRecognizedTextObservation] else {
                    return
                }
                for item in results {
                    guard let top = item.topCandidates(1).first else { continue }
                    let cleaned = top.string.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !cleaned.isEmpty else { continue }
                    observations.append(
                        RecognizedTextObservation(
                            text: cleaned,
                            midY: Double(item.boundingBox.midY),
                            minX: Double(item.boundingBox.minX),
                            height: Double(item.boundingBox.height),
                            confidence: top.confidence
                        )
                    )
                }
            }

            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = usesLanguageCorrection
            if usesLanguageCorrection {
                request.automaticallyDetectsLanguage = true
            }
            let resolvedLanguages = Self.resolveRecognitionLanguages(
                preferredLanguages: preferredLanguages,
                for: request
            )
            if !resolvedLanguages.isEmpty {
                request.recognitionLanguages = resolvedLanguages
            }

            let handler = VNImageRequestHandler(cgImage: image, orientation: orientation, options: [:])
            try handler.perform([request])

            if let recognitionError {
                throw BPMonitorOCRError.recognitionFailed(recognitionError.localizedDescription)
            }

            let sorted = observations.sorted { lhs, rhs in
                if abs(lhs.midY - rhs.midY) > 0.03 {
                    return lhs.midY > rhs.midY
                }
                return lhs.minX < rhs.minX
            }

            if sorted.isEmpty {
                throw BPMonitorOCRError.noTextDetected
            }
            return sorted
        }.value
    }

    public func recognizeLines(
        from image: CGImage,
        orientation: CGImagePropertyOrientation = .up,
        preferredLanguages: [String] = ["en-US"]
    ) async throws -> [String] {
        let observations = try await recognizeObservations(
            from: image,
            orientation: orientation,
            preferredLanguages: preferredLanguages,
            usesLanguageCorrection: false
        )
        return observations.map(\.text)
    }

    /// Runs a two-pass on-device OCR strategy:
    /// 1. Digit-first pass (`usesLanguageCorrection = false`) ideal for 7-segment LCD screens.
    /// 2. Language-assisted fallback (`usesLanguageCorrection = true`) if pass 1 couldn't extract a complete BP pair.
    public func scanMonitor(
        from image: CGImage,
        orientation: CGImagePropertyOrientation = .up,
        preferredLanguages: [String] = ["en-US"]
    ) async throws -> ParsedBPReading {
        let primaryObservations = try await recognizeObservations(
            from: image,
            orientation: orientation,
            preferredLanguages: preferredLanguages,
            usesLanguageCorrection: false
        )
        let primaryParsed = BPReadingParser.parse(observations: primaryObservations)
        if primaryParsed.isPhysiologicallyValid && primaryParsed.confidence >= 0.80 {
            return primaryParsed
        }

        if let secondaryObservations = try? await recognizeObservations(
            from: image,
            orientation: orientation,
            preferredLanguages: preferredLanguages,
            usesLanguageCorrection: true
        ) {
            let secondaryParsed = BPReadingParser.parse(observations: secondaryObservations)
            if secondaryParsed.isPhysiologicallyValid && (!primaryParsed.isPhysiologicallyValid || secondaryParsed.confidence > primaryParsed.confidence) {
                return secondaryParsed
            }
        }

        return primaryParsed
    }

    /// Resolves requested locale codes against Vision's supported recognition languages on the device
    /// (for example mapping `"vi"` or `"vi-VN"` -> iOS 17 `"vi-VT"`, while preserving `"en-US"` fallback).
    private static func resolveRecognitionLanguages(
        preferredLanguages: [String],
        for request: VNRecognizeTextRequest
    ) -> [String] {
        guard let supported = try? request.supportedRecognitionLanguages(), !supported.isEmpty else {
            return preferredLanguages
        }

        let supportedByLower = Dictionary(
            supported.map { ($0.lowercased(), $0) },
            uniquingKeysWith: { first, _ in first }
        )

        var resolved: [String] = []
        var seen = Set<String>()

        func appendIfNew(_ code: String) {
            let key = code.lowercased()
            guard !seen.contains(key) else { return }
            seen.insert(key)
            resolved.append(code)
        }

        let candidates = preferredLanguages + ["en-US"]
        for raw in candidates {
            let normalized = raw
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "_", with: "-")
            guard !normalized.isEmpty else { continue }
            let lower = normalized.lowercased()

            if let exact = supportedByLower[lower] {
                appendIfNew(exact)
                continue
            }

            let primarySubtag = lower.split(separator: "-").first.map(String.init) ?? lower
            if let prefixMatch = supported.first(where: { candidate in
                let cLower = candidate.lowercased()
                return cLower == primarySubtag || cLower.hasPrefix(primarySubtag + "-")
            }) {
                appendIfNew(prefixMatch)
            }
        }

        return resolved
    }
}
