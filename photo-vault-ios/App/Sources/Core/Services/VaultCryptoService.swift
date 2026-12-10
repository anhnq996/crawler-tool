import CryptoKit
import Foundation
import UIKit

public enum VaultCryptoError: LocalizedError {
    case encryptionFailed
    case decryptionFailed
    case invalidFileName
    case missingEncryptionKey
    case fileNotFound

    public var errorDescription: String? {
        switch self {
        case .encryptionFailed:
            return L10n.tr("Could not encrypt media file.")
        case .decryptionFailed:
            return L10n.tr("Could not decrypt media file with the active vault key.")
        case .invalidFileName:
            return L10n.tr("Invalid vault file reference.")
        case .missingEncryptionKey:
            return L10n.tr("Vault is locked. Unlock before accessing encrypted media.")
        case .fileNotFound:
            return L10n.tr("Encrypted media file could not be found.")
        }
    }
}

/// AES-GCM 256-bit file encryption service with `FileProtectionType.complete`,
/// path-traversal filename sanitization, scope-isolated directories, cascade deletion,
/// and tracked temporary video playback files deleted on dismiss or backgrounding.
public final class VaultCryptoService: @unchecked Sendable {
    public static let shared = VaultCryptoService()

    public let rootDirectory: URL
    public let playbackDirectory: URL
    public let exportDirectory: URL

    private let fileManager: FileManager
    private let tempFileLock = NSLock()
    private var activePlaybackURLs = Set<URL>()
    private var activeExportURLs = Set<URL>()

    public init(
        baseDirectory: URL? = nil,
        playbackDirectory: URL? = nil,
        exportDirectory: URL? = nil,
        fileManager: FileManager = .default
    ) {
        self.fileManager = fileManager
        if let baseDirectory {
            self.rootDirectory = baseDirectory
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            self.rootDirectory = appSupport.appendingPathComponent("AegisVaultBlobs", isDirectory: true)
        }

        if let playbackDirectory {
            self.playbackDirectory = playbackDirectory
        } else {
            self.playbackDirectory = fileManager.temporaryDirectory
                .appendingPathComponent("AegisPlayback", isDirectory: true)
        }

        if let exportDirectory {
            self.exportDirectory = exportDirectory
        } else {
            self.exportDirectory = fileManager.temporaryDirectory
                .appendingPathComponent("AegisExports", isDirectory: true)
        }

        ensureDirectoryExists(rootDirectory)
        ensureDirectoryExists(scopeDirectory(for: .primary))
        ensureDirectoryExists(scopeDirectory(for: .decoy))
    }

    public func scopeDirectory(for scope: VaultScope) -> URL {
        rootDirectory.appendingPathComponent(scope.rawValue, isDirectory: true)
    }

    private func ensureDirectoryExists(_ url: URL) {
        if !fileManager.fileExists(atPath: url.path) {
            try? fileManager.createDirectory(
                at: url,
                withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.complete]
            )
        }
        try? fileManager.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: url.path
        )
    }

    public func sanitizedFileName(_ raw: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.contains("/"),
              !trimmed.contains("\\"),
              !trimmed.contains("..") else {
            throw VaultCryptoError.invalidFileName
        }

        let base = URL(fileURLWithPath: trimmed).lastPathComponent
        guard !base.isEmpty, base != ".", base != ".." else {
            throw VaultCryptoError.invalidFileName
        }

        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-")
        guard base.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            throw VaultCryptoError.invalidFileName
        }
        return base
    }

    public func encryptedFileURL(fileName: String, scope: VaultScope) throws -> URL {
        let safe = try sanitizedFileName(fileName)
        let dir = scopeDirectory(for: scope)
        ensureDirectoryExists(dir)
        return dir.appendingPathComponent(safe, isDirectory: false)
    }

    public func encryptData(_ plaintext: Data, using key: SymmetricKey) throws -> Data {
        do {
            let sealed = try AES.GCM.seal(plaintext, using: key)
            guard let combined = sealed.combined else {
                throw VaultCryptoError.encryptionFailed
            }
            return combined
        } catch {
            throw VaultCryptoError.encryptionFailed
        }
    }

    public func decryptData(_ encryptedData: Data, using key: SymmetricKey) throws -> Data {
        do {
            let box = try AES.GCM.SealedBox(combined: encryptedData)
            return try AES.GCM.open(box, using: key)
        } catch {
            throw VaultCryptoError.decryptionFailed
        }
    }

    public func saveEncryptedMedia(
        blobData: Data,
        thumbnailData: Data,
        itemID: UUID = UUID(),
        scope: VaultScope,
        key: SymmetricKey
    ) throws -> (blobFileName: String, thumbnailFileName: String) {
        let blobName = "\(itemID.uuidString).enc"
        let thumbName = "\(itemID.uuidString)-thumb.enc"

        let blobURL = try encryptedFileURL(fileName: blobName, scope: scope)
        let thumbURL = try encryptedFileURL(fileName: thumbName, scope: scope)

        let encryptedBlob = try encryptData(blobData, using: key)
        let encryptedThumb = try encryptData(thumbnailData, using: key)

        try encryptedBlob.write(to: blobURL, options: [.atomic, .completeFileProtection])
        do {
            try encryptedThumb.write(to: thumbURL, options: [.atomic, .completeFileProtection])
        } catch {
            try? fileManager.removeItem(at: blobURL)
            throw error
        }

        return (blobName, thumbName)
    }

    public func loadDecryptedData(
        fileName: String,
        scope: VaultScope,
        key: SymmetricKey
    ) throws -> Data {
        let url = try encryptedFileURL(fileName: fileName, scope: scope)
        guard fileManager.fileExists(atPath: url.path) else {
            throw VaultCryptoError.fileNotFound
        }
        let ciphertext = try Data(contentsOf: url)
        return try decryptData(ciphertext, using: key)
    }

    public func loadDecryptedImage(
        fileName: String,
        scope: VaultScope,
        key: SymmetricKey
    ) -> UIImage? {
        guard let data = try? loadDecryptedData(fileName: fileName, scope: scope, key: key) else {
            return nil
        }
        return UIImage(data: data)
    }

    public func fileExists(fileName: String, scope: VaultScope) -> Bool {
        guard let url = try? encryptedFileURL(fileName: fileName, scope: scope) else {
            return false
        }
        return fileManager.fileExists(atPath: url.path)
    }

    public func deleteFiles(
        blobFileName: String,
        thumbnailFileName: String,
        scope: VaultScope
    ) {
        if let blobURL = try? encryptedFileURL(fileName: blobFileName, scope: scope),
           fileManager.fileExists(atPath: blobURL.path) {
            try? fileManager.removeItem(at: blobURL)
        }
        if let thumbURL = try? encryptedFileURL(fileName: thumbnailFileName, scope: scope),
           fileManager.fileExists(atPath: thumbURL.path) {
            try? fileManager.removeItem(at: thumbURL)
        }
    }

    public func deleteFiles(for item: VaultItem) {
        deleteFiles(
            blobFileName: item.encryptedBlobFileName,
            thumbnailFileName: item.encryptedThumbnailFileName,
            scope: item.vaultScope
        )
    }

    public func deleteAllFiles(in scope: VaultScope) {
        let dir = scopeDirectory(for: scope)
        guard let urls = try? fileManager.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: nil
        ) else {
            return
        }
        for url in urls {
            try? fileManager.removeItem(at: url)
        }
    }

    public func totalEncryptedBytes(in scope: VaultScope) -> Int64 {
        let dir = scopeDirectory(for: scope)
        guard let urls = try? fileManager.contentsOfDirectory(
            at: dir,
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

    // MARK: - Temporary Decrypted Video Playback Files (Always Cleaned on Dismiss / Background)

    public func createTemporaryPlaybackFile(
        for item: VaultItem,
        key: SymmetricKey
    ) throws -> URL {
        let decrypted = try loadDecryptedData(
            fileName: item.encryptedBlobFileName,
            scope: item.vaultScope,
            key: key
        )
        return try createTemporaryPlaybackFile(
            decryptedData: decrypted,
            fileExtension: item.originalExtension
        )
    }

    public func createTemporaryPlaybackFile(
        decryptedData: Data,
        fileExtension: String
    ) throws -> URL {
        ensureDirectoryExists(playbackDirectory)
        let safeExt = VaultItem.sanitizeExtension(fileExtension, fallback: .video)
        let fileName = "play-\(UUID().uuidString).\(safeExt)"
        let safeName = try sanitizedFileName(fileName)
        let tempURL = playbackDirectory.appendingPathComponent(safeName, isDirectory: false)
        try decryptedData.write(to: tempURL, options: [.atomic, .completeFileProtection])

        tempFileLock.lock()
        activePlaybackURLs.insert(tempURL)
        tempFileLock.unlock()

        return tempURL
    }

    public func deleteTemporaryFile(at url: URL) {
        tempFileLock.lock()
        activePlaybackURLs.remove(url)
        tempFileLock.unlock()

        if fileManager.fileExists(atPath: url.path) {
            try? fileManager.removeItem(at: url)
        }
    }

    public func deleteAllTemporaryPlaybackFiles() {
        tempFileLock.lock()
        let tracked = Array(activePlaybackURLs)
        activePlaybackURLs.removeAll()
        tempFileLock.unlock()

        for url in tracked {
            if fileManager.fileExists(atPath: url.path) {
                try? fileManager.removeItem(at: url)
            }
        }

        if let remaining = try? fileManager.contentsOfDirectory(
            at: playbackDirectory,
            includingPropertiesForKeys: nil
        ) {
            for url in remaining {
                try? fileManager.removeItem(at: url)
            }
        }
    }

    // MARK: - Temporary Decrypted ShareSheet Export Files (Purged on Dismiss, Lock, & Launch)

    public func createTemporaryExportFile(
        for item: VaultItem,
        key: SymmetricKey,
        includeShortIDSuffix: Bool = false
    ) throws -> URL {
        let decrypted = try loadDecryptedData(
            fileName: item.encryptedBlobFileName,
            scope: item.vaultScope,
            key: key
        )
        ensureDirectoryExists(exportDirectory)

        let rawTitle = item.title
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: "\\", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let sanitizedStem = String(
            rawTitle
                .map { ch -> Character in
                    ch.isLetter || ch.isNumber || ch == "-" || ch == "_" ? ch : "-"
                }
        )
        let stem = sanitizedStem.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let baseName = stem.isEmpty ? "AegisItem" : String(stem.prefix(48))
        let safeExt = VaultItem.sanitizeExtension(item.originalExtension, fallback: item.mediaKind)
        let suffix = includeShortIDSuffix ? "-\(item.id.uuidString.prefix(6))" : ""
        let candidateName = try sanitizedFileName("\(baseName)\(suffix).\(safeExt)")
        let exportURL = exportDirectory.appendingPathComponent(candidateName, isDirectory: false)

        try decrypted.write(to: exportURL, options: [.atomic, .completeFileProtection])

        tempFileLock.lock()
        activeExportURLs.insert(exportURL)
        tempFileLock.unlock()

        return exportURL
    }

    public func writeProtectedTemporaryArchive(
        _ data: Data,
        fileName: String
    ) throws -> URL {
        ensureDirectoryExists(exportDirectory)
        let safeName = try sanitizedFileName(fileName)
        let archiveURL = exportDirectory.appendingPathComponent(safeName, isDirectory: false)
        try data.write(to: archiveURL, options: [.atomic, .completeFileProtection])

        tempFileLock.lock()
        activeExportURLs.insert(archiveURL)
        tempFileLock.unlock()

        return archiveURL
    }

    public func deleteTemporaryExportFile(at url: URL) {
        tempFileLock.lock()
        activeExportURLs.remove(url)
        tempFileLock.unlock()

        if fileManager.fileExists(atPath: url.path) {
            try? fileManager.removeItem(at: url)
        }
    }

    public func deleteAllTemporaryExportFiles() {
        tempFileLock.lock()
        let tracked = Array(activeExportURLs)
        activeExportURLs.removeAll()
        tempFileLock.unlock()

        for url in tracked {
            if fileManager.fileExists(atPath: url.path) {
                try? fileManager.removeItem(at: url)
            }
        }

        if let remaining = try? fileManager.contentsOfDirectory(
            at: exportDirectory,
            includingPropertiesForKeys: nil
        ) {
            for url in remaining {
                try? fileManager.removeItem(at: url)
            }
        }
    }
}
