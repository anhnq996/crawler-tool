import AVFoundation
import Foundation
import Photos
import SwiftUI
import UniformTypeIdentifiers

public enum PhotoLibraryVideoError: LocalizedError, Sendable {
    case permissionDenied
    case missingOutputFile
    case saveFailed(String)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return L10n.tr("Photo Library permission is required to save the compressed video.")
        case .missingOutputFile:
            return L10n.tr("The compressed video file is no longer available.")
        case .saveFailed(let reason):
            return L10n.tr("Could not save video to Photos: %@", reason)
        }
    }
}

public struct ImportedMovieFile: Transferable, Sendable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent("ClipSlim-Import-\(UUID().uuidString)")
                .appendingPathExtension(ext)
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: received.file, to: destination)
            return Self(url: destination)
        }
    }
}

public enum PhotoLibraryVideoService {
    public static func currentAuthorizationStatus() -> PHAuthorizationStatus {
        PHPhotoLibrary.authorizationStatus(for: .addOnly)
    }

    public static func saveVideoToPhotoLibrary(at fileURL: URL) async throws {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw PhotoLibraryVideoError.missingOutputFile
        }

        var status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if status == .notDetermined {
            status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        }

        guard status == .authorized || status == .limited else {
            throw PhotoLibraryVideoError.permissionDenied
        }

        let asset = AVURLAsset(url: fileURL)
        var extractedCreationDate: Date?
        if let commonMetadata = try? await asset.load(.commonMetadata) {
            for item in commonMetadata where item.commonKey == .commonKeyCreationDate {
                extractedCreationDate = try? await item.load(.dateValue)
                if extractedCreationDate != nil { break }
            }
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                if let request = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: fileURL) {
                    if let extractedCreationDate {
                        request.creationDate = extractedCreationDate
                    }
                }
            }
        } catch {
            throw PhotoLibraryVideoError.saveFailed(error.localizedDescription)
        }
    }

    public static func cleanupTemporaryFiles(urls: [URL]) {
        for url in urls {
            if FileManager.default.fileExists(atPath: url.path) {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }
}
