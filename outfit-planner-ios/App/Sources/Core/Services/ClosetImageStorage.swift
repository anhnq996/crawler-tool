import Foundation
#if canImport(UIKit)
import UIKit
#endif

public enum ClosetImageStorageError: Error, LocalizedError {
    case encodingFailed
    case writeFailed

    public var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return L10n.tr("Could not encode garment image as PNG.")
        case .writeFailed:
            return L10n.tr("Could not save garment image to local storage.")
        }
    }
}

/// Manages local file-backed PNG storage for garment cutouts, originals, and thumbnails.
/// Uses the shared App Group directory when available (so Home Screen widgets can render thumbnails),
/// falling back cleanly to Application Support on simulators or isolated test runners.
public final class ClosetImageStorage {
    public static let shared = ClosetImageStorage()

    private let fileManager: FileManager
    public let directoryURL: URL

    public init(directoryURL: URL? = nil, fileManager: FileManager = .default) {
        self.fileManager = fileManager
        if let customURL = directoryURL {
            self.directoryURL = customURL
        } else if let groupContainer = fileManager.containerURL(forSecurityApplicationGroupIdentifier: AppConstants.appGroupID) {
            self.directoryURL = groupContainer.appendingPathComponent(AppConstants.imagesDirectoryName, isDirectory: true)
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            self.directoryURL = appSupport.appendingPathComponent(AppConstants.imagesDirectoryName, isDirectory: true)
        }
        ensureDirectoryExists()
    }

    private func ensureDirectoryExists() {
        if !fileManager.fileExists(atPath: directoryURL.path) {
            try? fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }
    }

    public func fileURL(for filename: String) -> URL {
        let sanitized = (filename as NSString).lastPathComponent
        return directoryURL.appendingPathComponent(sanitized)
    }

    public func fileExists(named filename: String?) -> Bool {
        guard let filename, !filename.isEmpty else { return false }
        return fileManager.fileExists(atPath: fileURL(for: filename).path)
    }

    public func savePNGData(_ data: Data, prefix: String = "garment") throws -> String {
        ensureDirectoryExists()
        let filename = "\(prefix)_\(UUID().uuidString).png"
        let destination = fileURL(for: filename)
        do {
            try data.write(to: destination, options: [.atomic])
            return filename
        } catch {
            throw ClosetImageStorageError.writeFailed
        }
    }

    public func loadData(named filename: String?) -> Data? {
        guard let filename, !filename.isEmpty else { return nil }
        return try? Data(contentsOf: fileURL(for: filename))
    }

    public func deleteImage(named filename: String?) {
        guard let filename, !filename.isEmpty else { return }
        let url = fileURL(for: filename)
        if fileManager.fileExists(atPath: url.path) {
            try? fileManager.removeItem(at: url)
        }
    }

    public func deleteImages(for item: ClothingItem) {
        deleteImage(named: item.imageFilename)
        deleteImage(named: item.originalImageFilename)
        deleteImage(named: item.thumbnailFilename)
    }

    public func allStoredFilenames() -> [String] {
        guard let contents = try? fileManager.contentsOfDirectory(atPath: directoryURL.path) else {
            return []
        }
        return contents.filter { $0.lowercased().hasSuffix(".png") }
    }

    @discardableResult
    public func cleanupOrphanedImages(referencedFilenames: Set<String>) -> Int {
        var removedCount = 0
        for filename in allStoredFilenames() where !referencedFilenames.contains(filename) {
            deleteImage(named: filename)
            removedCount += 1
        }
        return removedCount
    }

    #if canImport(UIKit)
    public func saveImage(
        _ image: UIImage,
        prefix: String = "garment",
        maxDimension: CGFloat = 1200
    ) throws -> String {
        let resized = Self.downscaleIfNeeded(image, maxDimension: maxDimension)
        guard let pngData = resized.pngData() else {
            throw ClosetImageStorageError.encodingFailed
        }
        return try savePNGData(pngData, prefix: prefix)
    }

    public func saveThumbnail(
        from image: UIImage,
        prefix: String = "thumb",
        maxDimension: CGFloat = 360
    ) throws -> String {
        try saveImage(image, prefix: prefix, maxDimension: maxDimension)
    }

    public func loadImage(named filename: String?) -> UIImage? {
        guard let data = loadData(named: filename) else { return nil }
        return UIImage(data: data)
    }

    private static func downscaleIfNeeded(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return image }
        let longest = max(size.width, size.height)
        guard longest > maxDimension else {
            // Re-render only if orientation is non-upright so PNGs are always upright on disk
            if image.imageOrientation == .up {
                return image
            }
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1.0
            format.opaque = false
            return UIGraphicsImageRenderer(size: size, format: format).image { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }
        }

        let scaleRatio = maxDimension / longest
        let targetSize = CGSize(
            width: max(1, floor(size.width * scaleRatio)),
            height: max(1, floor(size.height * scaleRatio))
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = false
        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
    #endif
}
