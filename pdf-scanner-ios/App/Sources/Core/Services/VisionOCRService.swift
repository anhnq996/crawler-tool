import Foundation
import ImageIO
import UIKit
import Vision

public struct OCRRecognitionResult: Sendable {
    public let fullText: String
    public let blocks: [OCRTextBlock]

    public init(fullText: String, blocks: [OCRTextBlock]) {
        self.fullText = fullText
        self.blocks = blocks
    }
}

public enum VisionOCRError: LocalizedError {
    case invalidImage

    public var errorDescription: String? {
        switch self {
        case .invalidImage:
            return L10n.tr("Could not read image pixels for on-device OCR.")
        }
    }
}

public enum VisionOCRService {
    public static func defaultPreferredLanguages(for locale: Locale = L10n.activeLocale) -> [String] {
        var langs: [String] = []
        let raw = locale.identifier.replacingOccurrences(of: "_", with: "-")
        if !raw.isEmpty, raw != AppLanguages.systemCode {
            langs.append(raw)
        }
        if let langCode = locale.language.languageCode?.identifier {
            let mapped = (langCode == "no") ? "nb" : langCode
            if !langs.contains(mapped) {
                langs.append(mapped)
            }
        }
        for fallback in ["en-US", "vi-VN"] where !langs.contains(fallback) {
            langs.append(fallback)
        }
        return langs
    }

    public static func recognizeText(
        in image: UIImage,
        preferredLanguages: [String]? = nil
    ) async throws -> OCRRecognitionResult {
        let prepared = DocumentImageProcessor.normalizedUpImage(image)
        guard let cgImage = prepared.cgImage else {
            throw VisionOCRError.invalidImage
        }
        let targetLanguages = preferredLanguages ?? defaultPreferredLanguages()

        return try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.automaticallyDetectsLanguage = true

            if let supported = try? request.supportedRecognitionLanguages(), !supported.isEmpty {
                let supportedSet = Set(supported)
                let chosen = targetLanguages.filter { candidate in
                    if supportedSet.contains(candidate) { return true }
                    let prefix = candidate.split(separator: "-").first.map(String.init) ?? candidate
                    return supported.contains(where: { $0 == prefix || $0.hasPrefix("\(prefix)-") })
                }.compactMap { candidate -> String? in
                    if supportedSet.contains(candidate) { return candidate }
                    let prefix = candidate.split(separator: "-").first.map(String.init) ?? candidate
                    return supported.first(where: { $0 == prefix || $0.hasPrefix("\(prefix)-") })
                }
                if !chosen.isEmpty {
                    request.recognitionLanguages = Array(NSOrderedSet(array: chosen)) as? [String] ?? chosen
                }
            }

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
            try handler.perform([request])

            let observations = request.results ?? []
            let sorted = observations.sorted { lhs, rhs in
                let dy = abs(lhs.boundingBox.midY - rhs.boundingBox.midY)
                if dy > 0.015 {
                    return lhs.boundingBox.midY > rhs.boundingBox.midY
                }
                return lhs.boundingBox.minX < rhs.boundingBox.minX
            }

            var blocks: [OCRTextBlock] = []
            var lines: [String] = []

            for obs in sorted {
                guard let candidate = obs.topCandidates(1).first else { continue }
                let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { continue }
                blocks.append(
                    OCRTextBlock(
                        text: text,
                        visionBoundingBox: obs.boundingBox,
                        confidence: candidate.confidence
                    )
                )
                lines.append(text)
            }

            return OCRRecognitionResult(
                fullText: lines.joined(separator: "\n"),
                blocks: blocks
            )
        }.value
    }

    public static func recognizeText(
        imageFileName: String,
        filterPreset: ScanFilterPreset,
        rotationDegrees: Int,
        storage: DocumentStorageService = .shared
    ) async throws -> OCRRecognitionResult {
        let filteredImage: UIImage = try await Task.detached(priority: .userInitiated) {
            guard let raw = storage.loadImage(fileName: imageFileName) else {
                throw VisionOCRError.invalidImage
            }
            return DocumentImageProcessor.applyFilter(
                filterPreset,
                to: raw,
                rotationDegrees: rotationDegrees,
                maxDimension: 2200
            )
        }.value
        return try await recognizeText(in: filteredImage)
    }
}
