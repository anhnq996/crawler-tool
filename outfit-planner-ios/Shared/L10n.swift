import Foundation

public struct AppLanguageOption: Identifiable, Hashable, Sendable {
    public let id: String
    public let code: String
    public let nativeName: String
    public let englishName: String
    public let flag: String

    public var isSystemDefault: Bool {
        code == AppLanguages.systemCode
    }

    public init(
        code: String,
        nativeName: String,
        englishName: String,
        flag: String
    ) {
        self.id = code
        self.code = code
        self.nativeName = nativeName
        self.englishName = englishName
        self.flag = flag
    }
}

public enum AppLanguages {
    public static let systemCode = "system"
    public static let storageKey = "closetcraft.selectedLanguageCode"

    public static let all: [AppLanguageOption] = [
        AppLanguageOption(code: systemCode, nativeName: "System Default", englishName: "System Default", flag: "🌐"),
        AppLanguageOption(code: "en", nativeName: "English", englishName: "English", flag: "🇺🇸"),
        AppLanguageOption(code: "vi", nativeName: "Tiếng Việt", englishName: "Vietnamese", flag: "🇻🇳")
    ]

    public static let supportedCodes: [String] = all
        .map(\.code)
        .filter { $0 != systemCode }

    private static let validCodeSet: Set<String> = Set(all.map(\.code))

    public static func isValidCode(_ code: String) -> Bool {
        validCodeSet.contains(code)
    }

    public static func option(for code: String) -> AppLanguageOption {
        all.first { $0.code == code } ?? all[0]
    }
}

public enum L10n {
    public static let languageStorageKey = AppLanguages.storageKey

    private static let bundleCacheLock = NSLock()
    private static var bundleCache: [String: Bundle] = [:]

    public static var selectedLanguageCode: String {
        if let standardCode = UserDefaults.standard.string(forKey: languageStorageKey),
           AppLanguages.isValidCode(standardCode) {
            return standardCode
        }
        if let sharedCode = UserDefaults(suiteName: AppConstants.appGroupID)?.string(forKey: languageStorageKey),
           AppLanguages.isValidCode(sharedCode) {
            return sharedCode
        }
        return AppLanguages.systemCode
    }

    public static var activeLocale: Locale {
        let code = selectedLanguageCode
        if code == AppLanguages.systemCode {
            return .autoupdatingCurrent
        }
        return Locale(identifier: code)
    }

    public static func persistLanguageCode(_ code: String, defaults: UserDefaults? = nil) {
        let validCode = AppLanguages.isValidCode(code) ? code : AppLanguages.systemCode

        UserDefaults.standard.set(validCode, forKey: languageStorageKey)
        if let groupDefaults = UserDefaults(suiteName: AppConstants.appGroupID),
           groupDefaults !== UserDefaults.standard {
            groupDefaults.set(validCode, forKey: languageStorageKey)
        }
        if let defaults, defaults !== UserDefaults.standard {
            defaults.set(validCode, forKey: languageStorageKey)
        }

        if validCode == AppLanguages.systemCode {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([validCode], forKey: "AppleLanguages")
        }
    }

    public static func tr(_ key: String) -> String {
        tr(key, locale: activeLocale)
    }

    public static func tr(_ key: String, locale: Locale) -> String {
        let bundle = localizationBundle(for: locale)
        let localized = bundle.localizedString(forKey: key, value: nil, table: nil)
        if localized != key || bundle === Bundle.main {
            return localized
        }
        return String(
            localized: String.LocalizationValue(key),
            table: nil,
            bundle: bundle,
            locale: locale,
            comment: ""
        )
    }

    public static func tr(_ key: String, _ args: CVarArg...) -> String {
        tr(key, locale: activeLocale, arguments: args)
    }

    public static func tr(_ key: String, locale: Locale, arguments: [CVarArg]) -> String {
        let format = tr(key, locale: locale)
        guard !arguments.isEmpty else { return format }
        return String(format: format, locale: locale, arguments: arguments)
    }

    /// Resolves the exact compiled `.lproj` bundle inside `Bundle.main` for the given `locale`
    /// so in-app language switching takes effect immediately without restarting the app.
    public static func localizationBundle(for locale: Locale) -> Bundle {
        let rawIdentifier = locale.identifier.replacingOccurrences(of: "_", with: "-")

        bundleCacheLock.lock()
        if let cached = bundleCache[rawIdentifier] {
            bundleCacheLock.unlock()
            return cached
        }
        bundleCacheLock.unlock()

        var candidates: [String] = []
        if !rawIdentifier.isEmpty {
            candidates.append(rawIdentifier)
        }

        let langCode = locale.language.languageCode?.identifier
        let scriptCode = locale.language.script?.identifier
        let regionCode = locale.region?.identifier

        if let langCode, let scriptCode {
            candidates.append("\(langCode)-\(scriptCode)")
        }
        if let langCode, let regionCode {
            candidates.append("\(langCode)-\(regionCode)")
        }
        if let langCode {
            candidates.append(langCode)
        }

        let preferredMatches = Bundle.preferredLocalizations(
            from: Bundle.main.localizations,
            forPreferences: candidates
        )
        for match in preferredMatches where match != "Base" {
            candidates.append(match)
        }

        var resolved: Bundle = .main
        var seen = Set<String>()
        for candidate in candidates where !seen.contains(candidate) {
            seen.insert(candidate)
            if let path = Bundle.main.path(forResource: candidate, ofType: "lproj"),
               let lprojBundle = Bundle(path: path) {
                resolved = lprojBundle
                break
            }
        }

        bundleCacheLock.lock()
        bundleCache[rawIdentifier] = resolved
        bundleCacheLock.unlock()
        return resolved
    }
}
