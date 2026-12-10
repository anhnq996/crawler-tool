import Foundation

public enum ScriptCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case youtubeVideo = "youtube_video"
    case shortReel = "short_reel"
    case keynotePitch = "keynote_pitch"
    case courseLesson = "course_lesson"
    case podcastIntro = "podcast_intro"
    case custom = "custom"

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .youtubeVideo: return "play.rectangle.fill"
        case .shortReel: return "iphone.gen3"
        case .keynotePitch: return "person.wave.2.fill"
        case .courseLesson: return "graduationcap.fill"
        case .podcastIntro: return "mic.fill"
        case .custom: return "doc.text.fill"
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .youtubeVideo: return L10n.tr("YouTube & Long Form", locale: locale)
        case .shortReel: return L10n.tr("Shorts & Reels", locale: locale)
        case .keynotePitch: return L10n.tr("Pitch & Keynote", locale: locale)
        case .courseLesson: return L10n.tr("Course & Tutorial", locale: locale)
        case .podcastIntro: return L10n.tr("Podcast & Voiceover", locale: locale)
        case .custom: return L10n.tr("General Script", locale: locale)
        }
    }
}

public enum PrompterScrollMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case constantWPM = "constant_wpm"
    case voiceSync = "voice_sync"

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .constantWPM: return "speedometer"
        case .voiceSync: return "waveform.badge.mic"
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .constantWPM: return L10n.tr("Constant WPM", locale: locale)
        case .voiceSync: return L10n.tr("Voice Sync", locale: locale)
        }
    }
}

public enum VideoResolutionPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case hd1080p = "1080p"
    case uhd4k = "4k"

    public var id: String { rawValue }

    public var requiresPro: Bool {
        self == .uhd4k
    }

    public var badgeLabel: String {
        switch self {
        case .hd1080p: return "1080p"
        case .uhd4k: return "4K"
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .hd1080p: return L10n.tr("1080p Full HD", locale: locale)
        case .uhd4k: return L10n.tr("4K Ultra HD", locale: locale)
        }
    }
}

public enum CameraLensPosition: String, Codable, CaseIterable, Identifiable, Sendable {
    case front = "front"
    case back = "back"

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .front: return "person.crop.rectangle"
        case .back: return "camera.aperture"
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .front: return L10n.tr("Front Camera", locale: locale)
        case .back: return L10n.tr("Back Camera", locale: locale)
        }
    }
}

public enum StudioOrientationLock: String, Codable, CaseIterable, Identifiable, Sendable {
    case unlocked = "unlocked"
    case portrait = "portrait"
    case landscape = "landscape"

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .unlocked: return "lock.open.rotation"
        case .portrait: return "rectangle.portrait"
        case .landscape: return "rectangle"
        }
    }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .unlocked: return L10n.tr("Auto Rotate", locale: locale)
        case .portrait: return L10n.tr("Lock Portrait", locale: locale)
        case .landscape: return L10n.tr("Lock Landscape", locale: locale)
        }
    }
}

public enum CountdownDurationOption: Int, Codable, CaseIterable, Identifiable, Sendable {
    case off = 0
    case three = 3
    case five = 5
    case ten = 10

    public var id: Int { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .off: return L10n.tr("Off", locale: locale)
        case .three: return L10n.tr("3s", locale: locale)
        case .five: return L10n.tr("5s", locale: locale)
        case .ten: return L10n.tr("10s", locale: locale)
        }
    }
}

public enum PrompterDockMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case lensDock = "lens_dock"
    case fullCanvas = "full_canvas"

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .lensDock: return L10n.tr("Eye-Contact Dock", locale: locale)
        case .fullCanvas: return L10n.tr("Full Frame", locale: locale)
        }
    }
}
