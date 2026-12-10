import Foundation
import SwiftData

@Model
public final class VaultItem {
    public var id: UUID = UUID()
    public var title: String = ""
    public var notes: String = ""
    public var mediaKindRaw: String = VaultMediaKind.photo.rawValue
    public var vaultScopeRaw: String = VaultScope.primary.rawValue
    public var encryptedBlobFileName: String = ""
    public var encryptedThumbnailFileName: String = ""
    public var originalExtension: String = "jpg"
    public var byteSize: Int64 = 0
    public var durationSeconds: Double = 0
    public var pixelWidth: Int = 0
    public var pixelHeight: Int = 0
    public var isFavorite: Bool = false
    public var isDemo: Bool = false
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    public var album: VaultAlbum?

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        mediaKind: VaultMediaKind = .photo,
        vaultScope: VaultScope = .primary,
        encryptedBlobFileName: String,
        encryptedThumbnailFileName: String,
        originalExtension: String = "jpg",
        byteSize: Int64 = 0,
        durationSeconds: Double = 0,
        pixelWidth: Int = 0,
        pixelHeight: Int = 0,
        isFavorite: Bool = false,
        isDemo: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        album: VaultAlbum? = nil
    ) {
        self.id = id
        self.title = Self.sanitizeTitle(title)
        self.notes = notes
        self.mediaKindRaw = mediaKind.rawValue
        self.vaultScopeRaw = vaultScope.rawValue
        self.encryptedBlobFileName = encryptedBlobFileName
        self.encryptedThumbnailFileName = encryptedThumbnailFileName
        self.originalExtension = Self.sanitizeExtension(originalExtension, fallback: mediaKind)
        self.byteSize = max(0, byteSize)
        self.durationSeconds = max(0, durationSeconds)
        self.pixelWidth = max(0, pixelWidth)
        self.pixelHeight = max(0, pixelHeight)
        self.isFavorite = isFavorite
        self.isDemo = isDemo
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.album = album
    }

    public var mediaKind: VaultMediaKind {
        get { VaultMediaKind(rawValue: mediaKindRaw) ?? .photo }
        set { mediaKindRaw = newValue.rawValue }
    }

    public var vaultScope: VaultScope {
        get { VaultScope(rawValue: vaultScopeRaw) ?? .primary }
        set { vaultScopeRaw = newValue.rawValue }
    }

    public static func sanitizeTitle(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? L10n.tr("Encrypted Item") : trimmed
    }

    public static func sanitizeExtension(_ raw: String, fallback: VaultMediaKind) -> String {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
        if !cleaned.isEmpty {
            return String(cleaned.prefix(8))
        }
        switch fallback {
        case .photo: return "jpg"
        case .video: return "mov"
        case .pdf: return "pdf"
        }
    }
}
