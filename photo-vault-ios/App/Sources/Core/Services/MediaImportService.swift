import AVFoundation
import CryptoKit
import Foundation
import PDFKit
import Photos
import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

public struct VaultMovieTransferable: Transferable {
    public let tempURL: URL

    public static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.tempURL)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let dest = FileManager.default.temporaryDirectory
                .appendingPathComponent("aegis-import-\(UUID().uuidString).\(ext)")
            try FileManager.default.copyItem(at: received.file, to: dest)
            return Self(tempURL: dest)
        }
    }
}

public struct BatchImportSummary: Sendable {
    public let importedCount: Int
    public let skippedForFreeLimit: Int
    public let skippedForProVideo: Int
    public let importedAssetIdentifiers: [String]
}

public enum MediaImportError: LocalizedError {
    case unsupportedFileType
    case emptyMediaData

    public var errorDescription: String? {
        switch self {
        case .unsupportedFileType:
            return L10n.tr("This file format is not supported by AegisVault.")
        case .emptyMediaData:
            return L10n.tr("Selected media file could not be read.")
        }
    }
}

public enum MediaImportService {
    @MainActor
    public static func importPhotosPickerItems(
        _ pickerItems: [PhotosPickerItem],
        album: VaultAlbum?,
        scope: VaultScope,
        key: SymmetricKey,
        isPro: Bool,
        existingPrimaryNonDemoCount: Int,
        modelContext: ModelContext,
        locale: Locale = L10n.activeLocale,
        cryptoService: VaultCryptoService = .shared
    ) async -> BatchImportSummary {
        var importedCount = 0
        var skippedLimit = 0
        var skippedVideo = 0
        var assetIdentifiers: [String] = []

        var runningNonDemoCount = existingPrimaryNonDemoCount

        for pickerItem in pickerItems {
            if scope == .primary && !isPro && runningNonDemoCount >= AppConstants.freeItemLimit {
                skippedLimit += 1
                continue
            }

            let isVideo = pickerItem.supportedContentTypes.contains { $0.conforms(to: .movie) }

            if isVideo {
                if scope == .primary && !isPro {
                    skippedVideo += 1
                    continue
                }

                do {
                    if let movie = try await pickerItem.loadTransferable(type: VaultMovieTransferable.self) {
                        defer { try? FileManager.default.removeItem(at: movie.tempURL) }
                        let videoData = try Data(contentsOf: movie.tempURL)
                        guard !videoData.isEmpty else { continue }
                        let metadata = await extractVideoMetadata(from: movie.tempURL)
                        let ext = movie.tempURL.pathExtension.isEmpty ? "mov" : movie.tempURL.pathExtension

                        let itemID = UUID()
                        let files = try cryptoService.saveEncryptedMedia(
                            blobData: videoData,
                            thumbnailData: metadata.thumbnailData,
                            itemID: itemID,
                            scope: scope,
                            key: key
                        )

                        let title = L10n.tr("Encrypted Video %lld", locale: locale, arguments: [importedCount + 1])
                        let item = VaultItem(
                            id: itemID,
                            title: title,
                            mediaKind: .video,
                            vaultScope: scope,
                            encryptedBlobFileName: files.blobFileName,
                            encryptedThumbnailFileName: files.thumbnailFileName,
                            originalExtension: ext,
                            byteSize: Int64(videoData.count),
                            durationSeconds: metadata.durationSeconds,
                            pixelWidth: metadata.width,
                            pixelHeight: metadata.height,
                            isDemo: false,
                            album: album
                        )
                        modelContext.insert(item)
                        importedCount += 1
                        runningNonDemoCount += 1
                        if let assetID = pickerItem.itemIdentifier {
                            assetIdentifiers.append(assetID)
                        }
                    }
                } catch {
                    continue
                }
            } else {
                do {
                    guard let imageData = try await pickerItem.loadTransferable(type: Data.self),
                          !imageData.isEmpty,
                          let uiImage = UIImage(data: imageData) else {
                        continue
                    }

                    let normalized = normalizedUpImage(uiImage)
                    guard let jpegData = normalized.jpegData(compressionQuality: 0.90) else { continue }
                    let thumbData = makeImageThumbnailData(from: normalized)

                    let itemID = UUID()
                    let files = try cryptoService.saveEncryptedMedia(
                        blobData: jpegData,
                        thumbnailData: thumbData,
                        itemID: itemID,
                        scope: scope,
                        key: key
                    )

                    let item = VaultItem(
                        id: itemID,
                        title: L10n.tr("Encrypted Photo %lld", locale: locale, arguments: [importedCount + 1]),
                        mediaKind: .photo,
                        vaultScope: scope,
                        encryptedBlobFileName: files.blobFileName,
                        encryptedThumbnailFileName: files.thumbnailFileName,
                        originalExtension: "jpg",
                        byteSize: Int64(jpegData.count),
                        pixelWidth: Int(normalized.size.width * normalized.scale),
                        pixelHeight: Int(normalized.size.height * normalized.scale),
                        isDemo: false,
                        album: album
                    )
                    modelContext.insert(item)
                    importedCount += 1
                    runningNonDemoCount += 1
                    if let assetID = pickerItem.itemIdentifier {
                        assetIdentifiers.append(assetID)
                    }
                } catch {
                    continue
                }
            }
        }

        if importedCount > 0 {
            try? modelContext.save()
        }

        return BatchImportSummary(
            importedCount: importedCount,
            skippedForFreeLimit: skippedLimit,
            skippedForProVideo: skippedVideo,
            importedAssetIdentifiers: assetIdentifiers
        )
    }

    @MainActor
    public static func importDocumentOrMediaURLs(
        _ urls: [URL],
        album: VaultAlbum?,
        scope: VaultScope,
        key: SymmetricKey,
        isPro: Bool,
        existingPrimaryNonDemoCount: Int,
        modelContext: ModelContext,
        locale: Locale = L10n.activeLocale,
        cryptoService: VaultCryptoService = .shared
    ) async -> BatchImportSummary {
        var importedCount = 0
        var skippedLimit = 0
        var skippedVideo = 0
        var runningNonDemoCount = existingPrimaryNonDemoCount

        for url in urls {
            if scope == .primary && !isPro && runningNonDemoCount >= AppConstants.freeItemLimit {
                skippedLimit += 1
                continue
            }

            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }

            let ext = url.pathExtension.lowercased()
            let contentType = UTType(filenameExtension: ext)
            let baseName = url.deletingPathExtension().lastPathComponent

            do {
                let rawData = try Data(contentsOf: url)
                guard !rawData.isEmpty else { continue }

                if contentType?.conforms(to: .pdf) == true || ext == "pdf" {
                    guard let pdfDoc = PDFDocument(data: rawData), pdfDoc.pageCount > 0 else { continue }
                    let thumbData = makePDFThumbnailData(from: pdfDoc)
                    let itemID = UUID()
                    let files = try cryptoService.saveEncryptedMedia(
                        blobData: rawData,
                        thumbnailData: thumbData,
                        itemID: itemID,
                        scope: scope,
                        key: key
                    )
                    let item = VaultItem(
                        id: itemID,
                        title: baseName.isEmpty ? L10n.tr("Encrypted Document", locale: locale) : baseName,
                        mediaKind: .pdf,
                        vaultScope: scope,
                        encryptedBlobFileName: files.blobFileName,
                        encryptedThumbnailFileName: files.thumbnailFileName,
                        originalExtension: "pdf",
                        byteSize: Int64(rawData.count),
                        pixelWidth: pdfDoc.pageCount,
                        pixelHeight: 0,
                        isDemo: false,
                        album: album
                    )
                    modelContext.insert(item)
                    importedCount += 1
                    runningNonDemoCount += 1
                } else if contentType?.conforms(to: .movie) == true || ["mov", "mp4", "m4v"].contains(ext) {
                    if scope == .primary && !isPro {
                        skippedVideo += 1
                        continue
                    }
                    let metadata = await extractVideoMetadata(from: url)
                    let itemID = UUID()
                    let files = try cryptoService.saveEncryptedMedia(
                        blobData: rawData,
                        thumbnailData: metadata.thumbnailData,
                        itemID: itemID,
                        scope: scope,
                        key: key
                    )
                    let item = VaultItem(
                        id: itemID,
                        title: baseName.isEmpty ? L10n.tr("Encrypted Video", locale: locale) : baseName,
                        mediaKind: .video,
                        vaultScope: scope,
                        encryptedBlobFileName: files.blobFileName,
                        encryptedThumbnailFileName: files.thumbnailFileName,
                        originalExtension: ext.isEmpty ? "mov" : ext,
                        byteSize: Int64(rawData.count),
                        durationSeconds: metadata.durationSeconds,
                        pixelWidth: metadata.width,
                        pixelHeight: metadata.height,
                        isDemo: false,
                        album: album
                    )
                    modelContext.insert(item)
                    importedCount += 1
                    runningNonDemoCount += 1
                } else if let image = UIImage(data: rawData) {
                    let normalized = normalizedUpImage(image)
                    guard let jpegData = normalized.jpegData(compressionQuality: 0.90) else { continue }
                    let thumbData = makeImageThumbnailData(from: normalized)
                    let itemID = UUID()
                    let files = try cryptoService.saveEncryptedMedia(
                        blobData: jpegData,
                        thumbnailData: thumbData,
                        itemID: itemID,
                        scope: scope,
                        key: key
                    )
                    let item = VaultItem(
                        id: itemID,
                        title: baseName.isEmpty ? L10n.tr("Encrypted Photo", locale: locale) : baseName,
                        mediaKind: .photo,
                        vaultScope: scope,
                        encryptedBlobFileName: files.blobFileName,
                        encryptedThumbnailFileName: files.thumbnailFileName,
                        originalExtension: "jpg",
                        byteSize: Int64(jpegData.count),
                        pixelWidth: Int(normalized.size.width * normalized.scale),
                        pixelHeight: Int(normalized.size.height * normalized.scale),
                        isDemo: false,
                        album: album
                    )
                    modelContext.insert(item)
                    importedCount += 1
                    runningNonDemoCount += 1
                }
            } catch {
                continue
            }
        }

        if importedCount > 0 {
            try? modelContext.save()
        }

        return BatchImportSummary(
            importedCount: importedCount,
            skippedForFreeLimit: skippedLimit,
            skippedForProVideo: skippedVideo,
            importedAssetIdentifiers: []
        )
    }

    public static func deleteAssetsFromPhotoLibrary(identifiers: [String]) async -> Bool {
        guard !identifiers.isEmpty else { return false }
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        guard status == .authorized || status == .limited else {
            return false
        }

        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: identifiers, options: nil)
        var assets: [PHAsset] = []
        fetchResult.enumerateObjects { asset, _, _ in
            assets.append(asset)
        }
        guard !assets.isEmpty else { return false }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets as NSFastEnumeration)
            }
            return true
        } catch {
            return false
        }
    }

    // MARK: - Thumbnail & Image Helpers

    public static func normalizedUpImage(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    public static func makeImageThumbnailData(from image: UIImage, maxDimension: CGFloat = 420) -> Data {
        let size = image.size
        guard size.width > 0, size.height > 0 else {
            return image.jpegData(compressionQuality: 0.75) ?? Data()
        }
        let scale = min(1.0, maxDimension / max(size.width, size.height))
        let targetSize = CGSize(
            width: max(1, (size.width * scale).rounded()),
            height: max(1, (size.height * scale).rounded())
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let thumb = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return thumb.jpegData(compressionQuality: 0.78) ?? (image.jpegData(compressionQuality: 0.75) ?? Data())
    }

    public static func makePDFThumbnailData(from pdfDocument: PDFDocument) -> Data {
        guard let page = pdfDocument.page(at: 0) else {
            return fallbackSymbolThumbnailData(symbolName: "doc.text.fill", bgColor: UIColor(red: 0.08, green: 0.16, blue: 0.28, alpha: 1))
        }
        let thumbImage = page.thumbnail(of: CGSize(width: 420, height: 540), for: .mediaBox)
        return thumbImage.jpegData(compressionQuality: 0.80)
            ?? fallbackSymbolThumbnailData(symbolName: "doc.text.fill", bgColor: UIColor(red: 0.08, green: 0.16, blue: 0.28, alpha: 1))
    }

    public static func fallbackSymbolThumbnailData(symbolName: String, bgColor: UIColor) -> Data {
        let size = CGSize(width: 420, height: 420)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let img = renderer.image { ctx in
            bgColor.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let config = UIImage.SymbolConfiguration(pointSize: 120, weight: .semibold)
            if let symbol = UIImage(systemName: symbolName, withConfiguration: config)?
                .withTintColor(.white, renderingMode: .alwaysOriginal) {
                let sSize = symbol.size
                let origin = CGPoint(
                    x: (size.width - sSize.width) * 0.5,
                    y: (size.height - sSize.height) * 0.5
                )
                symbol.draw(at: origin)
            }
        }
        return img.jpegData(compressionQuality: 0.82) ?? Data()
    }

    private static func extractVideoMetadata(from url: URL) async -> (durationSeconds: Double, width: Int, height: Int, thumbnailData: Data) {
        let asset = AVURLAsset(url: url)
        var durationSeconds = 0.0
        var width = 0
        var height = 0

        if let duration = try? await asset.load(.duration) {
            let secs = CMTimeGetSeconds(duration)
            if secs.isFinite && secs > 0 {
                durationSeconds = secs
            }
        }

        if let tracks = try? await asset.loadTracks(withMediaType: .video),
           let firstTrack = tracks.first,
           let naturalSize = try? await firstTrack.load(.naturalSize),
           let transform = try? await firstTrack.load(.preferredTransform) {
            let transformed = naturalSize.applying(transform)
            width = Int(abs(transformed.width).rounded())
            height = Int(abs(transformed.height).rounded())
        }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 480, height: 480)

        var thumbData: Data?
        if let cgResult = try? await generator.image(at: .zero) {
            let uiThumb = UIImage(cgImage: cgResult.image)
            thumbData = uiThumb.jpegData(compressionQuality: 0.78)
        }

        let finalThumb = thumbData ?? fallbackSymbolThumbnailData(
            symbolName: "video.fill",
            bgColor: UIColor(red: 0.06, green: 0.14, blue: 0.24, alpha: 1)
        )
        return (durationSeconds, width, height, finalThumb)
    }
}

@MainActor
public enum VaultDeletionHelper {
    public static func deleteItem(
        _ item: VaultItem,
        in context: ModelContext,
        cryptoService: VaultCryptoService = .shared
    ) {
        cryptoService.deleteFiles(for: item)
        context.delete(item)
        try? context.save()
    }

    public static func deleteItems(
        _ items: [VaultItem],
        in context: ModelContext,
        cryptoService: VaultCryptoService = .shared
    ) {
        for item in items {
            cryptoService.deleteFiles(for: item)
            context.delete(item)
        }
        try? context.save()
    }

    public static func deleteAlbum(
        _ album: VaultAlbum,
        deleteContainedItems: Bool,
        in context: ModelContext,
        cryptoService: VaultCryptoService = .shared
    ) {
        if deleteContainedItems {
            let contained = album.items
            for item in contained {
                cryptoService.deleteFiles(for: item)
                context.delete(item)
            }
        } else {
            for item in album.items {
                item.album = nil
            }
        }
        context.delete(album)
        try? context.save()
    }

    public static func deleteAllInScope(
        _ scope: VaultScope,
        in context: ModelContext,
        cryptoService: VaultCryptoService = .shared
    ) {
        cryptoService.deleteAllFiles(in: scope)
        let scopeRaw = scope.rawValue
        let items = (try? context.fetch(FetchDescriptor<VaultItem>())) ?? []
        for item in items where item.vaultScopeRaw == scopeRaw {
            context.delete(item)
        }
        let albums = (try? context.fetch(FetchDescriptor<VaultAlbum>())) ?? []
        for album in albums where album.vaultScopeRaw == scopeRaw {
            context.delete(album)
        }
        if scope == .primary {
            let logs = (try? context.fetch(FetchDescriptor<FailedAccessAttempt>())) ?? []
            for log in logs {
                context.delete(log)
            }
        }
        try? context.save()
    }
}
