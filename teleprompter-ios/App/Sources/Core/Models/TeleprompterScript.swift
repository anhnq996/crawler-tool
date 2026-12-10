import Foundation
import SwiftData

@Model
public final class TeleprompterScript {
    public var id: UUID = UUID()
    public var title: String = ""
    public var bodyText: String = ""
    public var categoryRaw: String = ScriptCategory.youtubeVideo.rawValue
    public var targetWPM: Double = AppConstants.defaultWPM
    public var fontSize: Double = AppConstants.defaultFontSize
    public var textOpacity: Double = AppConstants.defaultTextOpacity
    public var backgroundOpacity: Double = AppConstants.defaultBackgroundOpacity
    public var horizontalMargin: Double = AppConstants.defaultHorizontalMargin
    public var focalGuideRatio: Double = AppConstants.defaultFocalGuideRatio
    public var showFocalGuide: Bool = true
    public var mirrorHorizontal: Bool = false
    public var mirrorVertical: Bool = false
    public var voiceScrollPreferred: Bool = false
    public var countdownSeconds: Int = CountdownDurationOption.three.rawValue
    public var isPinned: Bool = false
    public var isDemo: Bool = false
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \RecordingTake.script)
    public var takes: [RecordingTake] = []

    public init(
        id: UUID = UUID(),
        title: String,
        bodyText: String,
        category: ScriptCategory = .youtubeVideo,
        targetWPM: Double = AppConstants.defaultWPM,
        fontSize: Double = AppConstants.defaultFontSize,
        textOpacity: Double = AppConstants.defaultTextOpacity,
        backgroundOpacity: Double = AppConstants.defaultBackgroundOpacity,
        horizontalMargin: Double = AppConstants.defaultHorizontalMargin,
        focalGuideRatio: Double = AppConstants.defaultFocalGuideRatio,
        showFocalGuide: Bool = true,
        mirrorHorizontal: Bool = false,
        mirrorVertical: Bool = false,
        voiceScrollPreferred: Bool = false,
        countdownSeconds: Int = CountdownDurationOption.three.rawValue,
        isPinned: Bool = false,
        isDemo: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        takes: [RecordingTake] = []
    ) {
        self.id = id
        self.title = Self.sanitizeTitle(title, fallbackCategory: category)
        self.bodyText = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
        self.categoryRaw = category.rawValue
        self.targetWPM = Self.clampWPM(targetWPM)
        self.fontSize = Self.clampFontSize(fontSize)
        self.textOpacity = Self.clampTextOpacity(textOpacity)
        self.backgroundOpacity = Self.clampBackgroundOpacity(backgroundOpacity)
        self.horizontalMargin = Self.clampHorizontalMargin(horizontalMargin)
        self.focalGuideRatio = Self.clampFocalGuideRatio(focalGuideRatio)
        self.showFocalGuide = showFocalGuide
        self.mirrorHorizontal = mirrorHorizontal
        self.mirrorVertical = mirrorVertical
        self.voiceScrollPreferred = voiceScrollPreferred
        self.countdownSeconds = CountdownDurationOption(rawValue: countdownSeconds)?.rawValue ?? CountdownDurationOption.three.rawValue
        self.isPinned = isPinned
        self.isDemo = isDemo
        self.createdAt = createdAt
        self.updatedAt = updatedAt >= createdAt ? updatedAt : createdAt
        self.takes = takes
    }

    public var category: ScriptCategory {
        get { ScriptCategory(rawValue: categoryRaw) ?? .custom }
        set { categoryRaw = newValue.rawValue }
    }

    public var countdownOption: CountdownDurationOption {
        get { CountdownDurationOption(rawValue: countdownSeconds) ?? .three }
        set { countdownSeconds = newValue.rawValue }
    }

    public var wordCount: Int {
        VoiceSyncMatcher.tokenize(bodyText).count
    }

    public var estimatedDurationSeconds: TimeInterval {
        let words = Double(max(1, wordCount))
        let wpm = max(AppConstants.minWPM, targetWPM)
        return (words / wpm) * 60.0
    }

    public var formattedEstimatedDuration: String {
        Self.formatDuration(estimatedDurationSeconds)
    }

    public var sortedTakes: [RecordingTake] {
        takes.sorted { $0.recordedAt > $1.recordedAt }
    }

    public func toWidgetSummary() -> WidgetScriptSummary {
        WidgetScriptSummary(
            id: id,
            title: title,
            category: category,
            wordCount: wordCount,
            targetWPM: targetWPM,
            estimatedDurationSeconds: estimatedDurationSeconds,
            updatedAt: updatedAt
        )
    }

    public static func sanitizeTitle(
        _ raw: String,
        fallbackCategory: ScriptCategory = .custom,
        locale: Locale = L10n.activeLocale
    ) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallbackCategory.localizedTitle(locale: locale) : trimmed
    }

    public static func clampWPM(_ value: Double) -> Double {
        let clamped = min(AppConstants.maxWPM, max(AppConstants.minWPM, value))
        return clamped.rounded()
    }

    public static func clampFontSize(_ value: Double) -> Double {
        min(AppConstants.maxFontSize, max(AppConstants.minFontSize, value)).rounded()
    }

    public static func clampTextOpacity(_ value: Double) -> Double {
        min(AppConstants.maxTextOpacity, max(AppConstants.minTextOpacity, value))
    }

    public static func clampBackgroundOpacity(_ value: Double) -> Double {
        min(AppConstants.maxBackgroundOpacity, max(AppConstants.minBackgroundOpacity, value))
    }

    public static func clampHorizontalMargin(_ value: Double) -> Double {
        min(AppConstants.maxHorizontalMargin, max(AppConstants.minHorizontalMargin, value)).rounded()
    }

    public static func clampFocalGuideRatio(_ value: Double) -> Double {
        min(AppConstants.maxFocalGuideRatio, max(AppConstants.minFocalGuideRatio, value))
    }

    public static func formatDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let mins = total / 60
        let secs = total % 60
        if mins >= 60 {
            let hrs = mins / 60
            let remMins = mins % 60
            return String(format: "%dh %02dm", hrs, remMins)
        }
        if mins > 0 {
            return String(format: "%dm %02ds", mins, secs)
        }
        return "\(secs)s"
    }
}
