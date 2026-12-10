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

    public init() {}

    public func recognizeLines(
        from image: CGImage,
        orientation: CGImagePropertyOrientation = .up,
        preferredLanguages: [String] = []
    ) async throws -> [String] {
        try await Task.detached(priority: .userInitiated) {
            var recognizedObservations: [(y: CGFloat, x: CGFloat, text: String)] = []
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
                    recognizedObservations.append((
                        y: observation.boundingBox.midY,
                        x: observation.boundingBox.minX,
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

            // Sort top-to-bottom (Vision origin is bottom-left), then left-to-right on similar rows.
            let sorted = recognizedObservations.sorted { lhs, rhs in
                if abs(lhs.y - rhs.y) > 0.015 {
                    return lhs.y > rhs.y
                }
                return lhs.x < rhs.x
            }

            let lines = sorted.map(\.text)
            if lines.isEmpty {
                throw ReceiptOCRError.noTextDetected
            }
            return lines
        }.value
    }
}
