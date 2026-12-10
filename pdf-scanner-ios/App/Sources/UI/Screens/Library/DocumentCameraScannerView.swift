import PDFKit
import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import VisionKit

public struct DocumentCameraScannerView: UIViewControllerRepresentable {
    public let onScanCompleted: @MainActor ([UIImage]) -> Void
    public let onCancel: @MainActor () -> Void
    public let onError: @MainActor (Error) -> Void

    public init(
        onScanCompleted: @escaping @MainActor ([UIImage]) -> Void,
        onCancel: @escaping @MainActor () -> Void,
        onError: @escaping @MainActor (Error) -> Void
    ) {
        self.onScanCompleted = onScanCompleted
        self.onCancel = onCancel
        self.onError = onError
    }

    public static var isCameraScannerSupported: Bool {
        VNDocumentCameraViewController.isSupported
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(
            onScanCompleted: onScanCompleted,
            onCancel: onCancel,
            onError: onError
        )
    }

    public func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    public func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    public final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        private let onScanCompleted: @MainActor ([UIImage]) -> Void
        private let onCancel: @MainActor () -> Void
        private let onError: @MainActor (Error) -> Void

        init(
            onScanCompleted: @escaping @MainActor ([UIImage]) -> Void,
            onCancel: @escaping @MainActor () -> Void,
            onError: @escaping @MainActor (Error) -> Void
        ) {
            self.onScanCompleted = onScanCompleted
            self.onCancel = onCancel
            self.onError = onError
        }

        public func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFinishWith scan: VNDocumentCameraScan
        ) {
            var pages: [UIImage] = []
            pages.reserveCapacity(scan.pageCount)
            for idx in 0..<scan.pageCount {
                pages.append(scan.imageOfPage(at: idx))
            }
            Task { @MainActor in
                onScanCompleted(pages)
            }
        }

        public func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            Task { @MainActor in
                onCancel()
            }
        }

        public func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFailWithError error: Error
        ) {
            Task { @MainActor in
                onError(error)
            }
        }
    }
}

public enum DocumentImportHelper {
    public static func imagesFromPhotoPickerItems(_ items: [PhotosPickerItem]) async -> [UIImage] {
        var result: [UIImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self) {
                autoreleasepool {
                    if let image = UIImage(data: data) {
                        let normalized = DocumentImageProcessor.normalizedUpImage(image)
                        let bounded = DocumentImageProcessor.downsample(
                            normalized,
                            maxDimension: PDFExportDPI.archival300.maxPixelDimension
                        )
                        result.append(bounded)
                    }
                }
            }
        }
        return result
    }

    public static func imagesFromFileURLs(_ urls: [URL], maxPagesPerPDF: Int = 40) -> [UIImage] {
        var result: [UIImage] = []
        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }

            if url.pathExtension.lowercased() == "pdf",
               let pdfDoc = PDFDocument(url: url) {
                let pageLimit = min(pdfDoc.pageCount, maxPagesPerPDF)
                for idx in 0..<pageLimit {
                    autoreleasepool {
                        guard let page = pdfDoc.page(at: idx) else { return }
                        if let rendered = renderPDFPage(page) {
                            result.append(rendered)
                        }
                    }
                }
            } else if let data = try? Data(contentsOf: url) {
                autoreleasepool {
                    if let image = UIImage(data: data) {
                        let normalized = DocumentImageProcessor.normalizedUpImage(image)
                        let bounded = DocumentImageProcessor.downsample(
                            normalized,
                            maxDimension: PDFExportDPI.archival300.maxPixelDimension
                        )
                        result.append(bounded)
                    }
                }
            }
        }
        return result
    }

    private static func renderPDFPage(_ page: PDFPage, targetLongEdge: CGFloat = 2000) -> UIImage? {
        let bounds = page.bounds(for: .mediaBox)
        guard bounds.width > 0, bounds.height > 0 else { return nil }
        let longest = max(bounds.width, bounds.height)
        let scale = targetLongEdge / longest
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            let cg = ctx.cgContext
            cg.saveGState()
            cg.translateBy(x: 0, y: size.height)
            cg.scaleBy(x: scale, y: -scale)
            cg.translateBy(x: -bounds.origin.x, y: -bounds.origin.y)
            page.draw(with: .mediaBox, to: cg)
            cg.restoreGState()
        }
    }
}

public enum ScannerSourceAction: Sendable {
    case camera
    case photos
    case files
    case sample
}

public struct ScannerFallbackSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    public let canUseCamera: Bool
    public let onSelectAction: @MainActor (ScannerSourceAction) -> Void

    public init(
        canUseCamera: Bool,
        onSelectAction: @escaping @MainActor (ScannerSourceAction) -> Void
    ) {
        self.canUseCamera = canUseCamera
        self.onSelectAction = onSelectAction
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    if canUseCamera {
                        Button {
                            onSelectAction(.camera)
                            dismiss()
                        } label: {
                            Label(L10n.tr("Scan with Camera", locale: locale), systemImage: "camera.viewfinder")
                                .foregroundStyle(ThemeColors.brandPrimary)
                        }
                    } else {
                        HStack(spacing: 12) {
                            Image(systemName: "camera.metering.unknown")
                                .foregroundStyle(ThemeColors.amberSeal)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(L10n.tr("Camera Scanner Unavailable Here", locale: locale))
                                    .font(AppTypography.cardTitle)
                                Text(L10n.tr("Document camera requires a physical iPhone or iPad camera. Import photos, PDFs, or generate a sample scan below.", locale: locale))
                                    .font(AppTypography.caption)
                                    .foregroundStyle(ThemeColors.textSecondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    Button {
                        onSelectAction(.photos)
                        dismiss()
                    } label: {
                        Label(L10n.tr("Import from Photos", locale: locale), systemImage: "photo.on.rectangle.angled")
                    }

                    Button {
                        onSelectAction(.files)
                        dismiss()
                    } label: {
                        Label(L10n.tr("Import PDF or Image File", locale: locale), systemImage: "folder.badge.plus")
                    }

                    Button {
                        onSelectAction(.sample)
                        dismiss()
                    } label: {
                        Label(L10n.tr("Create Sample Scanned Document", locale: locale), systemImage: "doc.badge.plus")
                    }
                } header: {
                    Text(L10n.tr("Add Document Source", locale: locale))
                } footer: {
                    Text(L10n.tr("All imported images and PDFs are processed 100% locally on your device.", locale: locale))
                }
            }
            .navigationTitle(L10n.tr("New Scan", locale: locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("Cancel", locale: locale)) {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
