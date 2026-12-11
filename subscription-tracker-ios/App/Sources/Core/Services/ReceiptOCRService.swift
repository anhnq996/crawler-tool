import CoreGraphics
import Foundation
import ImageIO
import Vision

public enum ReceiptOCRError: Error, LocalizedError {
    case noTextDetected
    case recognitionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .noTextDetected:
            return L10n.tr("No readable text was found in this image.")
        case .recognitionFailed(let reason):
            return reason
        }
    }
}

public final class ReceiptOCRService: Sendable {
    public static let shared = ReceiptOCRService()

    public struct RecognizedToken: Sendable {
        public let midY: CGFloat
        public let height: CGFloat
        public let minX: CGFloat
        public let text: String

        public init(midY: CGFloat, height: CGFloat, minX: CGFloat, text: String) {
            self.midY = midY
            self.height = height
            self.minX = minX
            self.text = text
        }
    }

    public init() {}

    /// Clusters Vision text observations that share the same visual horizontal row
    /// (sorted top-to-bottom in Vision normalized coordinates, then left-to-right within each row).
    public static func clusterIntoVisualRows(_ tokens: [RecognizedToken]) -> [String] {
        guard !tokens.isEmpty else { return [] }

        let sortedTokens = tokens.sorted { lhs, rhs in
            if lhs.midY != rhs.midY {
                return lhs.midY > rhs.midY
            }
            return lhs.minX < rhs.minX
        }

        struct VisualRow {
            var sumMidY: CGFloat
            var minHeight: CGFloat
            var tokens: [RecognizedToken]

            var midY: CGFloat {
                sumMidY / CGFloat(tokens.count)
            }
        }

        var rows: [VisualRow] = []

        for token in sortedTokens {
            var bestRowIndex: Int?
            var bestDelta: CGFloat = .greatestFiniteMagnitude

            for (index, row) in rows.enumerated() {
                let tolerance = max(0.012, min(token.height, row.minHeight) * 0.65)
                let delta = abs(token.midY - row.midY)
                if delta <= tolerance && delta < bestDelta {
                    bestDelta = delta
                    bestRowIndex = index
                }
            }

            if let matchIndex = bestRowIndex {
                rows[matchIndex].tokens.append(token)
                rows[matchIndex].sumMidY += token.midY
                rows[matchIndex].minHeight = min(rows[matchIndex].minHeight, token.height)
            } else {
                rows.append(VisualRow(
                    sumMidY: token.midY,
                    minHeight: token.height,
                    tokens: [token]
                ))
            }
        }

        return rows
            .sorted { $0.midY > $1.midY }
            .compactMap { row in
                let merged = row.tokens
                    .sorted { $0.minX < $1.minX }
                    .map(\.text)
                    .joined(separator: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                return merged.isEmpty ? nil : merged
            }
    }

    public func recognizeLines(
        from image: CGImage,
        orientation: CGImagePropertyOrientation = .up,
        preferredLanguages: [String] = []
    ) async throws -> [String] {
        try await Task.detached(priority: .userInitiated) {
            var recognizedTokens: [RecognizedToken] = []
            var recognitionError: Error?

            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    recognitionError = error
                    return
                }
                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    return
                }
                for observation in observations {
                    guard let topCandidate = observation.topCandidates(1).first else { continue }
                    let cleaned = topCandidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !cleaned.isEmpty else { continue }
                    recognizedTokens.append(RecognizedToken(
                        midY: observation.boundingBox.midY,
                        height: observation.boundingBox.height,
                        minX: observation.boundingBox.minX,
                        text: cleaned
                    ))
                }
            }

            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.automaticallyDetectsLanguage = true
            if !preferredLanguages.isEmpty {
                request.recognitionLanguages = preferredLanguages
            }

            let handler = VNImageRequestHandler(cgImage: image, orientation: orientation, options: [:])
            try handler.perform([request])

            if let recognitionError {
                throw ReceiptOCRError.recognitionFailed(recognitionError.localizedDescription)
            }

            let lines = Self.clusterIntoVisualRows(recognizedTokens)
            if lines.isEmpty {
                throw ReceiptOCRError.noTextDetected
            }
            return lines
        }.value
    }
}
