import Foundation

public enum VideoCodecChoice: String, Codable, CaseIterable, Identifiable, Sendable {
    case hevc
    case h264

    public var id: String { rawValue }

    public var shortName: String {
        switch self {
        case .hevc: return "HEVC"
        case .h264: return "H.264"
        }
    }

    public var displayName: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .hevc:
            return L10n.tr("HEVC (H.265)", locale: locale)
        case .h264:
            return L10n.tr("H.264 (Universal)", locale: locale)
        }
    }

    public var subtitle: String {
        localizedSubtitle(locale: L10n.activeLocale)
    }

    public func localizedSubtitle(locale: Locale) -> String {
        switch self {
        case .hevc:
            return L10n.tr("Smallest size at high quality", locale: locale)
        case .h264:
            return L10n.tr("Plays cleanly on all apps & older devices", locale: locale)
        }
    }

    /// Relative bitrate multiplier for comparable perceived visual quality.
    public var balancedBitrateRatio: Double {
        switch self {
        case .hevc: return 0.44
        case .h264: return 0.64
        }
    }
}

public enum ResolutionScaleOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case original
    case p1080
    case p720
    case p480

    public var id: String { rawValue }

    public var maxLongEdge: Int? {
        switch self {
        case .original: return nil
        case .p1080: return 1920
        case .p720: return 1280
        case .p480: return 854
        }
    }

    public var displayName: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .original:
            return L10n.tr("Original", locale: locale)
        case .p1080:
            return L10n.tr("1080p Max", locale: locale)
        case .p720:
            return L10n.tr("720p HD", locale: locale)
        case .p480:
            return L10n.tr("480p Compact", locale: locale)
        }
    }

    public var bitrateScaleFactor: Double {
        switch self {
        case .original: return 1.00
        case .p1080: return 0.85
        case .p720: return 0.65
        case .p480: return 0.45
        }
    }
}

public enum FrameRateCapOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case original
    case fps30
    case fps24

    public var id: String { rawValue }

    public var maxFPS: Int? {
        switch self {
        case .original: return nil
        case .fps30: return 30
        case .fps24: return 24
        }
    }

    public var displayName: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .original:
            return L10n.tr("Original FPS", locale: locale)
        case .fps30:
            return L10n.tr("30 fps", locale: locale)
        case .fps24:
            return L10n.tr("24 fps", locale: locale)
        }
    }

    public var bitrateScaleFactor: Double {
        switch self {
        case .original: return 1.00
        case .fps30: return 0.90
        case .fps24: return 0.82
        }
    }
}

public enum CompressionPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case balancedHEVC
    case discord10MB
    case whatsapp16MB
    case email25MB
    case customTargetMB

    public var id: String { rawValue }

    public var requiresPro: Bool {
        self == .customTargetMB
    }

    /// Nominal platform cap in decimal MB (nil for quality-first Balanced HEVC).
    public var nominalTargetMB: Double? {
        switch self {
        case .balancedHEVC: return nil
        case .discord10MB: return 10.0
        case .whatsapp16MB: return 16.0
        case .email25MB: return 25.0
        case .customTargetMB: return AppConstants.defaultCustomTargetMB
        }
    }

    /// Safety factor keeps muxed MP4 container overhead comfortably below platform upload caps.
    public var safetyFactor: Double {
        switch self {
        case .balancedHEVC: return 1.0
        case .discord10MB, .whatsapp16MB, .email25MB, .customTargetMB:
            return 0.93
        }
    }

    public func effectiveTargetMegabytes(customTargetMB: Double) -> Double? {
        switch self {
        case .balancedHEVC:
            return nil
        case .discord10MB, .whatsapp16MB, .email25MB:
            return (nominalTargetMB ?? 10.0) * safetyFactor
        case .customTargetMB:
            let clamped = max(AppConstants.customTargetMinMB, min(AppConstants.customTargetMaxMB, customTargetMB))
            return clamped * safetyFactor
        }
    }

    public var defaultCodec: VideoCodecChoice {
        switch self {
        case .balancedHEVC, .customTargetMB:
            return .hevc
        case .discord10MB, .whatsapp16MB, .email25MB:
            return .h264
        }
    }

    public var defaultResolutionScale: ResolutionScaleOption {
        switch self {
        case .balancedHEVC: return .original
        case .discord10MB: return .p720
        case .whatsapp16MB: return .p720
        case .email25MB: return .p1080
        case .customTargetMB: return .p1080
        }
    }

    public var defaultFrameRateCap: FrameRateCapOption {
        switch self {
        case .balancedHEVC: return .original
        case .discord10MB: return .fps30
        case .whatsapp16MB: return .fps30
        case .email25MB: return .fps30
        case .customTargetMB: return .original
        }
    }

    public var sfSymbol: String {
        switch self {
        case .balancedHEVC: return "sparkles"
        case .discord10MB: return "bubble.left.and.bubble.right.fill"
        case .whatsapp16MB: return "message.fill"
        case .email25MB: return "envelope.fill"
        case .customTargetMB: return "slider.horizontal.3"
        }
    }

    public var accentHex: String {
        switch self {
        case .balancedHEVC: return "#4F46E5"
        case .discord10MB: return "#5865F2"
        case .whatsapp16MB: return "#10B981"
        case .email25MB: return "#0EA5E9"
        case .customTargetMB: return "#F59E0B"
        }
    }

    public var displayName: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .balancedHEVC:
            return L10n.tr("Balanced HEVC", locale: locale)
        case .discord10MB:
            return L10n.tr("Discord < 10 MB", locale: locale)
        case .whatsapp16MB:
            return L10n.tr("WhatsApp < 16 MB", locale: locale)
        case .email25MB:
            return L10n.tr("Email < 25 MB", locale: locale)
        case .customTargetMB:
            return L10n.tr("Custom Target MB", locale: locale)
        }
    }

    public var shortName: String {
        localizedShortName(locale: L10n.activeLocale)
    }

    public func localizedShortName(locale: Locale) -> String {
        switch self {
        case .balancedHEVC:
            return L10n.tr("Balanced", locale: locale)
        case .discord10MB:
            return L10n.tr("Discord", locale: locale)
        case .whatsapp16MB:
            return L10n.tr("WhatsApp", locale: locale)
        case .email25MB:
            return L10n.tr("Email", locale: locale)
        case .customTargetMB:
            return L10n.tr("Custom", locale: locale)
        }
    }

    public var shortDescription: String {
        localizedSubtitle(locale: L10n.activeLocale)
    }

    public func localizedSubtitle(locale: Locale) -> String {
        switch self {
        case .balancedHEVC:
            return L10n.tr("Shrinks file size cleanly while keeping crisp detail", locale: locale)
        case .discord10MB:
            return L10n.tr("Targets under 10 MB for free Discord uploads", locale: locale)
        case .whatsapp16MB:
            return L10n.tr("Targets under 16 MB for fast WhatsApp sharing", locale: locale)
        case .email25MB:
            return L10n.tr("Fits cleanly under 25 MB email attachment caps", locale: locale)
        case .customTargetMB:
            return L10n.tr("Dial in an exact target size, codec & resolution", locale: locale)
        }
    }
}

public enum ByteFormatting {
    public static func formatBytes(_ bytes: Int64, locale: Locale = L10n.activeLocale) -> String {
        let clamped = max(0, bytes)
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false

        let value = Double(clamped)
        if value >= 1_000_000_000.0 {
            formatter.minimumFractionDigits = 2
            formatter.maximumFractionDigits = 2
            let number = NSNumber(value: value / 1_000_000_000.0)
            return "\(formatter.string(from: number) ?? "0.00") GB"
        } else if value >= 1_000_000.0 {
            let mb = value / 1_000_000.0
            let digits = mb >= 100 ? 0 : 1
            formatter.minimumFractionDigits = digits
            formatter.maximumFractionDigits = digits
            let number = NSNumber(value: mb)
            return "\(formatter.string(from: number) ?? "0") MB"
        } else if value >= 1_000.0 {
            formatter.minimumFractionDigits = 0
            formatter.maximumFractionDigits = 0
            let number = NSNumber(value: value / 1_000.0)
            return "\(formatter.string(from: number) ?? "0") KB"
        } else {
            return "\(clamped) B"
        }
    }

    public static func formatDuration(_ seconds: Double) -> String {
        let totalSeconds = max(0, Int(seconds.rounded()))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let secs = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    public static func savingsPercentage(sourceBytes: Int64, outputBytes: Int64) -> Double {
        guard sourceBytes > 0, outputBytes < sourceBytes else { return 0 }
        let saved = Double(sourceBytes - outputBytes)
        let pct = (saved / Double(sourceBytes)) * 100.0
        return min(99.9, max(0.0, pct))
    }

    public static func formatSavingsPercent(_ percent: Double, locale: Locale = L10n.activeLocale) -> String {
        let clamped = min(99.9, max(0.0, percent))
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = clamped > 0 && clamped < 10 ? 1 : 0
        formatter.maximumFractionDigits = clamped > 0 && clamped < 10 ? 1 : 0
        let num = formatter.string(from: NSNumber(value: clamped)) ?? "0"
        return "\(num)%"
    }
}
