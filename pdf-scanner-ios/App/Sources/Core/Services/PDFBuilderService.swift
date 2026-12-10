import Foundation
import PDFKit
import UIKit

public struct PDFPageSourceSpec: Sendable {
    public let imageFileName: String
    public let filterPreset: ScanFilterPreset
    public let rotationDegrees: Int
    public let ocrBlocks: [OCRTextBlock]
    public let signatureImageFileName: String?
    public let signatureRect: NormalizedRect?

    public init(
        imageFileName: String,
        filterPreset: ScanFilterPreset,
        rotationDegrees: Int,
        ocrBlocks: [OCRTextBlock] = [],
        signatureImageFileName: String? = nil,
        signatureRect: NormalizedRect? = nil
    ) {
        self.imageFileName = imageFileName
        self.filterPreset = filterPreset
        self.rotationDegrees = rotationDegrees
        self.ocrBlocks = ocrBlocks
        self.signatureImageFileName = signatureImageFileName
        self.signatureRect = signatureRect
    }
}

public struct PDFRenderPageInput {
    public let image: UIImage
    public let ocrBlocks: [OCRTextBlock]
    public let signatureImage: UIImage?
    public let signatureRect: NormalizedRect?

    public init(
        image: UIImage,
        ocrBlocks: [OCRTextBlock] = [],
        signatureImage: UIImage? = nil,
        signatureRect: NormalizedRect? = nil
    ) {
        self.image = image
        self.ocrBlocks = ocrBlocks
        self.signatureImage = signatureImage
        self.signatureRect = signatureRect
    }
}

public enum PDFBuilderError: LocalizedError {
    case noPages
    case failedToCreateEncryptedPDF
    case emptyPassword

    public var errorDescription: String? {
        switch self {
        case .noPages:
            return L10n.tr("Cannot export a PDF with zero pages.")
        case .failedToCreateEncryptedPDF:
            return L10n.tr("Failed to encrypt the exported PDF document.")
        case .emptyPassword:
            return L10n.tr("Enter a password to protect this PDF.")
        }
    }
}

public enum PDFBuilderService {
    public static func calculatePageRect(imageSize: CGSize, pageSize: PDFPageSize) -> CGRect {
        let safeWidth = max(1, imageSize.width)
        let safeHeight = max(1, imageSize.height)

        if let fixed = pageSize.fixedPointSize {
            if safeWidth > safeHeight {
                return CGRect(x: 0, y: 0, width: fixed.height, height: fixed.width)
            }
            return CGRect(x: 0, y: 0, width: fixed.width, height: fixed.height)
        }

        // Auto-fit: normalize width to A4 width (595.2 pt) while preserving exact aspect ratio.
        let targetWidth: CGFloat = 595.2
        let targetHeight = (targetWidth * (safeHeight / safeWidth)).rounded()
        return CGRect(x: 0, y: 0, width: targetWidth, height: max(200, targetHeight))
    }

    public static func calculateAspectFitImageRect(
        imageSize: CGSize,
        in pageRect: CGRect,
        margin: CGFloat = 0
    ) -> CGRect {
        let insetRect = pageRect.insetBy(dx: margin, dy: margin)
        return DocumentImageProcessor.aspectFitRect(contentSize: imageSize, in: insetRect)
    }

    /// Converts a Vision normalized bounding box (bottom-left origin) into UIKit/PDF page coordinates (top-left origin).
    public static func pdfTextRect(from visionBoundingBox: CGRect, imageRect: CGRect) -> CGRect {
        let nx = max(0, min(1, visionBoundingBox.origin.x))
        let ny = max(0, min(1, visionBoundingBox.origin.y))
        let nw = max(0.001, min(1 - nx, visionBoundingBox.size.width))
        let nh = max(0.001, min(1 - ny, visionBoundingBox.size.height))

        let x = imageRect.minX + nx * imageRect.width
        let y = imageRect.minY + (1.0 - (ny + nh)) * imageRect.height
        let width = nw * imageRect.width
        let height = nh * imageRect.height
        return CGRect(x: x, y: y, width: width, height: height)
    }

    public static func buildPDFData(
        pages: [PDFRenderPageInput],
        pageSize: PDFPageSize,
        dpi: PDFExportDPI,
        embedSearchableText: Bool,
        documentTitle: String? = nil,
        userPassword: String? = nil,
        ownerPassword: String? = nil
    ) throws -> Data {
        guard !pages.isEmpty else {
            throw PDFBuilderError.noPages
        }

        if let userPassword, userPassword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw PDFBuilderError.emptyPassword
        }

        let firstRect = calculatePageRect(imageSize: pages[0].image.size, pageSize: pageSize)
        let meta: [String: Any] = [
            kCGPDFContextCreator as String: AppConstants.appName,
            kCGPDFContextTitle as String: documentTitle ?? AppConstants.appName
        ]
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = meta

        let renderer = UIGraphicsPDFRenderer(bounds: firstRect, format: format)
        let rawData = renderer.pdfData { context in
            let margin: CGFloat = pageSize == .auto ? 0 : 14

            for page in pages {
                let scaledImage = DocumentImageProcessor.downsample(
                    page.image,
                    maxDimension: dpi.maxPixelDimension
                )
                let pageRect = calculatePageRect(imageSize: scaledImage.size, pageSize: pageSize)
                context.beginPage(withBounds: pageRect, pageInfo: [:])

                UIColor.white.setFill()
                context.fill(pageRect)

                let imageRect = calculateAspectFitImageRect(
                    imageSize: scaledImage.size,
                    in: pageRect,
                    margin: margin
                )
                scaledImage.draw(in: imageRect)

                if let sig = page.signatureImage, let normRect = page.signatureRect {
                    let sigBounds = CGRect(
                        x: imageRect.minX + CGFloat(normRect.x) * imageRect.width,
                        y: imageRect.minY + CGFloat(normRect.y) * imageRect.height,
                        width: CGFloat(normRect.width) * imageRect.width,
                        height: CGFloat(normRect.height) * imageRect.height
                    )
                    let fittedSig = DocumentImageProcessor.aspectFitRect(contentSize: sig.size, in: sigBounds)
                    sig.draw(in: fittedSig)
                }

                if embedSearchableText {
                    drawInvisibleOCRBlocks(page.ocrBlocks, in: imageRect, cgContext: context.cgContext)
                }
            }
        }

        guard let cleanPassword = userPassword?.trimmingCharacters(in: .whitespacesAndNewlines),
              !cleanPassword.isEmpty else {
            return rawData
        }

        guard let pdfDoc = PDFDocument(data: rawData) else {
            throw PDFBuilderError.failedToCreateEncryptedPDF
        }

        let cleanOwner = (ownerPassword?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
            $0.isEmpty ? nil : $0
        } ?? cleanPassword

        let tempEncryptedURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("VaultScan-Enc-\(UUID().uuidString).pdf")
        defer {
            try? FileManager.default.removeItem(at: tempEncryptedURL)
        }

        let writeOptions: [PDFDocumentWriteOption: Any] = [
            .userPasswordOption: cleanPassword,
            .ownerPasswordOption: cleanOwner
        ]
        guard pdfDoc.write(to: tempEncryptedURL, withOptions: writeOptions),
              let encryptedData = try? Data(contentsOf: tempEncryptedURL) else {
            throw PDFBuilderError.failedToCreateEncryptedPDF
        }
        return encryptedData
    }

    @MainActor
    public static func makePageSourceSpecs(for documents: [ScannedDocument]) -> [PDFPageSourceSpec] {
        var specs: [PDFPageSourceSpec] = []
        for doc in documents {
            for page in doc.sortedPages {
                specs.append(
                    PDFPageSourceSpec(
                        imageFileName: page.imageFileName,
                        filterPreset: page.filterPreset,
                        rotationDegrees: page.rotationDegrees,
                        ocrBlocks: page.ocrBlocks,
                        signatureImageFileName: page.signatureImageFileName,
                        signatureRect: page.signatureRect
                    )
                )
            }
        }
        return specs
    }

    @MainActor
    public static func prepareRenderInputs(
        for documents: [ScannedDocument],
        storage: DocumentStorageService = .shared,
        dpi: PDFExportDPI
    ) -> [PDFRenderPageInput] {
        let specs = makePageSourceSpecs(for: documents)
        return prepareRenderInputs(from: specs, storage: storage, dpi: dpi)
    }

    public static func prepareRenderInputs(
        from specs: [PDFPageSourceSpec],
        storage: DocumentStorageService = .shared,
        dpi: PDFExportDPI
    ) -> [PDFRenderPageInput] {
        var inputs: [PDFRenderPageInput] = []
        for spec in specs {
            guard let raw = storage.loadImage(fileName: spec.imageFileName) else { continue }
            let processed = DocumentImageProcessor.applyFilter(
                spec.filterPreset,
                to: raw,
                rotationDegrees: spec.rotationDegrees,
                maxDimension: dpi.maxPixelDimension
            )
            let sig = storage.loadImage(fileName: spec.signatureImageFileName)
            inputs.append(
                PDFRenderPageInput(
                    image: processed,
                    ocrBlocks: spec.ocrBlocks,
                    signatureImage: sig,
                    signatureRect: spec.signatureRect
                )
            )
        }
        return inputs
    }

    public static func buildPDFData(
        from specs: [PDFPageSourceSpec],
        storage: DocumentStorageService = .shared,
        pageSize: PDFPageSize,
        dpi: PDFExportDPI,
        embedSearchableText: Bool,
        documentTitle: String? = nil,
        userPassword: String? = nil,
        ownerPassword: String? = nil
    ) async throws -> Data {
        try await Task.detached(priority: .userInitiated) {
            let inputs = prepareRenderInputs(from: specs, storage: storage, dpi: dpi)
            return try buildPDFData(
                pages: inputs,
                pageSize: pageSize,
                dpi: dpi,
                embedSearchableText: embedSearchableText,
                documentTitle: documentTitle,
                userPassword: userPassword,
                ownerPassword: ownerPassword
            )
        }.value
    }

    public static func renderExportJPEGData(
        from specs: [PDFPageSourceSpec],
        storage: DocumentStorageService = .shared,
        dpi: PDFExportDPI
    ) async -> [Data] {
        await Task.detached(priority: .userInitiated) {
            let inputs = prepareRenderInputs(from: specs, storage: storage, dpi: dpi)
            var result: [Data] = []
            for input in inputs {
                let finalImg: UIImage
                if let sig = input.signatureImage, let rect = input.signatureRect {
                    finalImg = DocumentImageProcessor.compositeSignature(sig, onto: input.image, normalizedRect: rect)
                } else {
                    finalImg = input.image
                }
                if let jpg = finalImg.jpegData(compressionQuality: 0.90) {
                    result.append(jpg)
                }
            }
            return result
        }.value
    }

    private static func drawInvisibleOCRBlocks(
        _ blocks: [OCRTextBlock],
        in imageRect: CGRect,
        cgContext: CGContext
    ) {
        for block in blocks {
            let trimmed = block.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }

            let rect = pdfTextRect(from: block.boundingBox, imageRect: imageRect)
            let fontSize = max(4.0, rect.height * 0.82)
            let font = UIFont.systemFont(ofSize: fontSize)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor.clear
            ]
            let nsString = trimmed as NSString
            let naturalSize = nsString.size(withAttributes: attrs)
            guard naturalSize.width > 0, naturalSize.height > 0 else { continue }

            let scaleX = max(0.15, min(3.0, rect.width / naturalSize.width))
            cgContext.saveGState()
            cgContext.translateBy(x: rect.minX, y: rect.minY)
            cgContext.scaleBy(x: scaleX, y: 1.0)
            nsString.draw(at: .zero, withAttributes: attrs)
            cgContext.restoreGState()
        }
    }
}
