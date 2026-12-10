import Foundation
import SwiftData

@Model
public final class VaultAlbum {
    public var id: UUID = UUID()
    public var name: String = ""
    public var iconName: String = "lock.rectangle.stack.fill"
    public var colorHex: String = "#0284C7"
    public var vaultScopeRaw: String = VaultScope.primary.rawValue
    public var sortOrder: Int = 0
    public var isDemo: Bool = false
    public var createdAt: Date = Date()

    @Relationship(deleteRule: .nullify, inverse: \VaultItem.album)
    public var items: [VaultItem] = []

    public init(
        id: UUID = UUID(),
        name: String,
        iconName: String = "lock.rectangle.stack.fill",
        colorHex: String = "#0284C7",
        vaultScope: VaultScope = .primary,
        sortOrder: Int = 0,
        isDemo: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = Self.sanitizeName(name)
        self.iconName = iconName.isEmpty ? "lock.rectangle.stack.fill" : iconName
        self.colorHex = colorHex.isEmpty ? "#0284C7" : colorHex
        self.vaultScopeRaw = vaultScope.rawValue
        self.sortOrder = sortOrder
        self.isDemo = isDemo
        self.createdAt = createdAt
    }

    public var vaultScope: VaultScope {
        get { VaultScope(rawValue: vaultScopeRaw) ?? .primary }
        set { vaultScopeRaw = newValue.rawValue }
    }

    public static func sanitizeName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? L10n.tr("Untitled Album") : trimmed
    }
}
