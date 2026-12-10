import Foundation
import SwiftData

@Model
public final class SleepTimerSession {
    public var id: UUID = UUID()
    public var mixID: UUID? = nil
    public var mixTitle: String = ""
    public var categoryRaw: String = PresetCategory.sleep.rawValue
    public var layerCount: Int = 1
    public var layerSummary: String = ""
    public var startedAt: Date = Date()
    public var endedAt: Date = Date()
    public var plannedDurationSeconds: Double = Double(AppConstants.defaultTimerMinutes * 60)
    public var actualDurationSeconds: Double = 0
    public var fadeOutSeconds: Double = AppConstants.defaultFadeOutSeconds
    public var completedNaturally: Bool = true
    public var isDemo: Bool = false
    public var notes: String = ""

    public init(
        id: UUID = UUID(),
        mixID: UUID? = nil,
        mixTitle: String,
        category: PresetCategory = .sleep,
        layerCount: Int = 1,
        layerSummary: String = "",
        startedAt: Date = Date(),
        endedAt: Date = Date(),
        plannedDurationSeconds: Double = Double(AppConstants.defaultTimerMinutes * 60),
        actualDurationSeconds: Double = 0,
        fadeOutSeconds: Double = AppConstants.defaultFadeOutSeconds,
        completedNaturally: Bool = true,
        isDemo: Bool = false,
        notes: String = ""
    ) {
        self.id = id
        self.mixID = mixID
        let cleanTitle = mixTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        self.mixTitle = cleanTitle.isEmpty ? category.localizedTitle() : cleanTitle
        self.categoryRaw = category.rawValue
        self.layerCount = max(1, min(AppConstants.proMaxActiveLayers, layerCount))
        self.layerSummary = layerSummary.trimmingCharacters(in: .whitespacesAndNewlines)
        self.startedAt = startedAt
        self.endedAt = endedAt >= startedAt ? endedAt : startedAt
        self.plannedDurationSeconds = max(0, plannedDurationSeconds)
        self.actualDurationSeconds = max(0, actualDurationSeconds)
        self.fadeOutSeconds = min(AppConstants.maxFadeOutSeconds, max(0, fadeOutSeconds))
        self.completedNaturally = completedNaturally
        self.isDemo = isDemo
        self.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var category: PresetCategory {
        get { PresetCategory(rawValue: categoryRaw) ?? .sleep }
        set { categoryRaw = newValue.rawValue }
    }

    public var formattedActualDuration: String {
        formattedActualDuration(locale: L10n.activeLocale)
    }

    public func formattedActualDuration(locale: Locale) -> String {
        Self.formatDuration(actualDurationSeconds, locale: locale)
    }

    public var formattedPlannedDuration: String {
        if plannedDurationSeconds <= 0 {
            return L10n.tr("All Night")
        }
        return Self.formatDuration(plannedDurationSeconds, locale: L10n.activeLocale)
    }

    public static func formatDuration(_ seconds: TimeInterval, locale: Locale = L10n.activeLocale) -> String {
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return L10n.tr("%lldh %02lldm", locale: locale, arguments: [Int64(hours), Int64(minutes)])
        }
        if minutes > 0 {
            return L10n.tr("%lldm %02llds", locale: locale, arguments: [Int64(minutes), Int64(secs)])
        }
        return L10n.tr("%llds", locale: locale, arguments: [Int64(secs)])
    }
}
