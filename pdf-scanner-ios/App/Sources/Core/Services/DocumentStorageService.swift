import Foundation
import UIKit

public enum DocumentStorageError: LocalizedError {
    case imageEncodingFailed
    case invalidFileName

    public var errorDescription: String? {
        switch self {
        case .imageEncodingFailed:
            return L10n.tr("Could not encode scanned page image.")
        case .invalidFileName:
            return L10n.tr("Invalid local file reference.")
        }
    }
}

public final class DocumentStorageService: @unchecked Sendable {
    public static let shared = DocumentStorageService()

    public let pagesDirectory: URL
    private let fileManager: FileManager

    public init(baseDirectory: URL? = nil, fileManager: FileManager = .default) {
        self.fileManager = fileManager
        if let baseDirectory {
            self.pagesDirectory = baseDirectory
        } else {
            let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            self.pagesDirectory = docs.appendingPathComponent("VaultScanPages", isDirectory: true)
        }
        ensureDirectoryExists()
    }

    private func ensureDirectoryExists() {
        if !fileManager.fileExists(atPath: pagesDirectory.path) {
            try? fileManager.createDirectory(
                at: pagesDirectory,
                withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.complete]
            )
        }
        try? fileManager.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: pagesDirectory.path
        )
    }

    private func sanitizedFileURL(for fileName: String) throws -> URL {
        let clean = URL(fileURLWithPath: fileName).lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, clean != ".", clean != ".." else {
            throw DocumentStorageError.invalidFileName
        }
        return pagesDirectory.appendingPathComponent(clean, isDirectory: false)
    }

    public func fileURL(for fileName: String) -> URL? {
        try? sanitizedFileURL(for: fileName)
    }

    public func savePageImage(
        _ image: UIImage,
        pageID: UUID = UUID(),
        jpegQuality: CGFloat = 0.90
    ) throws -> (imageFileName: String, thumbnailFileName: String) {
        ensureDirectoryExists()
        let normalized = DocumentImageProcessor.normalizedUpImage(image)
        guard let fullData = normalized.jpegData(compressionQuality: jpegQuality) else {
            throw DocumentStorageError.imageEncodingFailed
        }

        let imageFileName = "\(pageID.uuidString).jpg"
        let fullURL = try sanitizedFileURL(for: imageFileName)
        try fullData.write(to: fullURL, options: [.atomic, .completeFileProtection])

        let thumbImage = DocumentImageProcessor.downsample(normalized, maxDimension: 420)
        let thumbFileName = "\(pageID.uuidString)-thumb.jpg"
        let thumbURL = try sanitizedFileURL(for: thumbFileName)
        if let thumbData = thumbImage.jpegData(compressionQuality: 0.80) {
            try thumbData.write(to: thumbURL, options: [.atomic, .completeFileProtection])
        } else {
            try fullData.write(to: thumbURL, options: [.atomic, .completeFileProtection])
        }

        return (imageFileName, thumbFileName)
    }

    public func saveSignatureImage(_ image: UIImage, signatureID: UUID = UUID()) throws -> String {
        ensureDirectoryExists()
        guard let pngData = image.pngData() else {
            throw DocumentStorageError.imageEncodingFailed
        }
        let fileName = "sig-\(signatureID.uuidString).png"
        let url = try sanitizedFileURL(for: fileName)
        try pngData.write(to: url, options: [.atomic, .completeFileProtection])
        return fileName
    }

    public func loadImage(fileName: String?) -> UIImage? {
        guard let fileName, !fileName.isEmpty,
              let url = try? sanitizedFileURL(for: fileName),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return UIImage(data: data)
    }

    public func fileExists(fileName: String?) -> Bool {
        guard let fileName, !fileName.isEmpty,
              let url = try? sanitizedFileURL(for: fileName) else {
            return false
        }
        return fileManager.fileExists(atPath: url.path)
    }

    public func deleteFile(fileName: String?) {
        guard let fileName, !fileName.isEmpty,
              let url = try? sanitizedFileURL(for: fileName),
              fileManager.fileExists(atPath: url.path) else {
            return
        }
        try? fileManager.removeItem(at: url)
    }

    public func deleteFiles(for page: ScannedPage, protectedSignatureFileName: String? = nil) {
        deleteFile(fileName: page.imageFileName)
        deleteFile(fileName: page.thumbnailFileName)
        if let sig = page.signatureImageFileName, sig != protectedSignatureFileName {
            deleteFile(fileName: sig)
        }
    }

    public func deleteFiles(for document: ScannedDocument, protectedSignatureFileName: String? = nil) {
        for page in document.pages {
            deleteFiles(for: page, protectedSignatureFileName: protectedSignatureFileName)
        }
    }

    public func deleteAllStoredFiles() {
        guard let urls = try? fileManager.contentsOfDirectory(
            at: pagesDirectory,
            includingPropertiesForKeys: nil
        ) else {
            return
        }
        for url in urls {
            try? fileManager.removeItem(at: url)
        }
    }

    public func totalStorageBytes() -> Int64 {
        guard let urls = try? fileManager.contentsOfDirectory(
            at: pagesDirectory,
            includingPropertiesForKeys: [.fileSizeKey]
        ) else {
            return 0
        }
        var total: Int64 = 0
        for url in urls {
            if let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
               let size = values.fileSize {
                total += Int64(size)
            }
        }
        return total
    }
}
