import Foundation

public struct WidgetScriptSummary: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let title: String
    public let category: ScriptCategory
    public let wordCount: Int
    public let targetWPM: Double
    public let estimatedDurationSeconds: TimeInterval
    public let updatedAt: Date

    public init(
        id: UUID,
        title: String,
        category: ScriptCategory,
        wordCount: Int,
        targetWPM: Double,
        estimatedDurationSeconds: TimeInterval,
        updatedAt: Date
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.wordCount = wordCount
        self.targetWPM = targetWPM
        self.estimatedDurationSeconds = estimatedDurationSeconds
        self.updatedAt = updatedAt
    }
}

public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public let activeScript: WidgetScriptSummary?
    public let totalScriptsCount: Int
    public let totalTakesCount: Int
    public let defaultWPM: Double
    public let preferredScrollMode: PrompterScrollMode
    public let isPro: Bool
    public let updatedAt: Date

    public init(
        activeScript: WidgetScriptSummary?,
        totalScriptsCount: Int,
        totalTakesCount: Int,
        defaultWPM: Double,
        preferredScrollMode: PrompterScrollMode,
        isPro: Bool,
        updatedAt: Date = Date()
    ) {
        self.activeScript = activeScript
        self.totalScriptsCount = totalScriptsCount
        self.totalTakesCount = totalTakesCount
        self.defaultWPM = defaultWPM
        self.preferredScrollMode = preferredScrollMode
        self.isPro = isPro
        self.updatedAt = updatedAt
    }

    public static func empty(isPro: Bool = false) -> WidgetSnapshot {
        WidgetSnapshot(
            activeScript: nil,
            totalScriptsCount: 0,
            totalTakesCount: 0,
            defaultWPM: AppConstants.defaultWPM,
            preferredScrollMode: .constantWPM,
            isPro: isPro,
            updatedAt: Date()
        )
    }

    public static func placeholder(locale: Locale = L10n.activeLocale) -> WidgetSnapshot {
        let summary = WidgetScriptSummary(
            id: UUID(),
            title: L10n.tr("YouTube Product Launch Intro", locale: locale),
            category: .youtubeVideo,
            wordCount: 185,
            targetWPM: 135,
            estimatedDurationSeconds: 82,
            updatedAt: Date().addingTimeInterval(-1200)
        )
        return WidgetSnapshot(
            activeScript: summary,
            totalScriptsCount: 4,
            totalTakesCount: 6,
            defaultWPM: 135,
            preferredScrollMode: .voiceSync,
            isPro: true,
            updatedAt: Date()
        )
    }
}

public enum WidgetSnapshotStore {
    private static let snapshotKey = "cuelens.widget.snapshot.v1"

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
