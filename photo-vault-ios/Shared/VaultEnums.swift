import Foundation

public enum VaultScope: String, Codable, CaseIterable, Sendable {
    case primary
    case decoy
}

public enum VaultMediaKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case photo
    case video
    case pdf

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .photo: return L10n.tr("Photo", locale: locale)
        case .video: return L10n.tr("Video", locale: locale)
        case .pdf: return L10n.tr("PDF", locale: locale)
        }
    }

    public var sfSymbol: String {
        switch self {
        case .photo: return "photo.fill"
        case .video: return "video.fill"
        case .pdf: return "doc.text.fill"
        }
    }
}

public enum VaultMediaFilter: String, Codable, CaseIterable, Identifiable, Sendable {
    case all
    case photos
    case videos
    case pdfs
    case favorites

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .all: return L10n.tr("All", locale: locale)
        case .photos: return L10n.tr("Photos", locale: locale)
        case .videos: return L10n.tr("Videos", locale: locale)
        case .pdfs: return L10n.tr("PDFs", locale: locale)
        case .favorites: return L10n.tr("Favorites", locale: locale)
        }
    }
}

public enum VaultSortOrder: String, Codable, CaseIterable, Identifiable, Sendable {
    case newestFirst
    case oldestFirst
    case titleAscending
    case largestFirst

    public var id: String { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .newestFirst: return L10n.tr("Newest First", locale: locale)
        case .oldestFirst: return L10n.tr("Oldest First", locale: locale)
        case .titleAscending: return L10n.tr("Title (A–Z)", locale: locale)
        case .largestFirst: return L10n.tr("Largest Size", locale: locale)
        }
    }
}

public enum VaultSecurityEventKind: String, Codable, CaseIterable, Sendable {
    case failedPin
    case failedBiometric
    case cooldownTriggered

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .failedPin: return L10n.tr("Incorrect PIN Attempt", locale: locale)
        case .failedBiometric: return L10n.tr("Failed Biometric Check", locale: locale)
        case .cooldownTriggered: return L10n.tr("Security Lockout Activated", locale: locale)
        }
    }

    public var sfSymbol: String {
        switch self {
        case .failedPin: return "exclamationmark.lock.fill"
        case .failedBiometric: return "faceid"
        case .cooldownTriggered: return "timer"
        }
    }
}

public enum AutoLockTimeout: Int, Codable, CaseIterable, Identifiable, Sendable {
    case immediate = 0
    case thirtySeconds = 30
    case oneMinute = 60
    case fiveMinutes = 300

    public var id: Int { rawValue }

    public func localizedTitle(locale: Locale = L10n.activeLocale) -> String {
        switch self {
        case .immediate: return L10n.tr("Immediately", locale: locale)
        case .thirtySeconds: return L10n.tr("After 30 Seconds", locale: locale)
        case .oneMinute: return L10n.tr("After 1 Minute", locale: locale)
        case .fiveMinutes: return L10n.tr("After 5 Minutes", locale: locale)
        }
    }
}
