import Foundation

/// Strictly discreet widget state snapshot shared with PhotoVaultWidget via App Group UserDefaults.
/// NEVER stores or exposes thumbnails, private media counts, album names, item titles, or decoy state.
public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let isPro: Bool
    public let isVaultLocked: Bool
    public let isPinConfigured: Bool
    public let privacyCurtainEnabled: Bool
    public let lastBackupDate: Date?
    public let updatedAt: Date

    public init(
        isPro: Bool,
        isVaultLocked: Bool,
        isPinConfigured: Bool,
        privacyCurtainEnabled: Bool,
        lastBackupDate: Date?,
        updatedAt: Date = Date()
    ) {
        self.isPro = isPro
        self.isVaultLocked = isVaultLocked
        self.isPinConfigured = isPinConfigured
        self.privacyCurtainEnabled = privacyCurtainEnabled
        self.lastBackupDate = lastBackupDate
        self.updatedAt = updatedAt
    }

    public static func empty(isPro: Bool = false) -> WidgetSnapshot {
        WidgetSnapshot(
            isPro: isPro,
            isVaultLocked: true,
            isPinConfigured: false,
            privacyCurtainEnabled: true,
            lastBackupDate: nil,
            updatedAt: Date()
        )
    }

    public static func placeholder() -> WidgetSnapshot {
        WidgetSnapshot(
            isPro: true,
            isVaultLocked: true,
            isPinConfigured: true,
            privacyCurtainEnabled: true,
            lastBackupDate: Date().addingTimeInterval(-86_400 * 3),
            updatedAt: Date()
        )
    }

    public var backupDaysAgo: Int? {
        guard let lastBackupDate else { return nil }
        let days = Calendar.current.dateComponents([.day], from: lastBackupDate, to: Date()).day ?? 0
        return max(0, days)
    }

    public var needsBackupReminder: Bool {
        guard let days = backupDaysAgo else { return true }
        return days >= 14
    }
}

public enum WidgetSnapshotStore {
    private static let snapshotKey = "aegisvault.widget.snapshot.v1"

    public static func save(_ snapshot: WidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = try? JSONEncoder().encode(snapshot) else {
            return
        }
        defaults.set(data, forKey: snapshotKey)
    }

    public static func load() -> WidgetSnapshot? {
        guard let defaults = UserDefaults(suiteName: AppConstants.appGroupID),
              let data = defaults.data(forKey: snapshotKey),
              let decoded = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return nil
        }
        return decoded
    }
}
