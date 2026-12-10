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
    public static let storageKey = "shiftledger.selectedLanguageCode"

    public static let all: [AppLanguageOption] = [
        AppLanguageOption(code: systemCode, nativeName: "System Default", englishName: "System Default", flag: "🌐"),
        AppLanguageOption(code: "en", nativeName: "English (US)", englishName: "English (US)", flag: "🇺🇸"),
        AppLanguageOption(code: "en-GB", nativeName: "English (UK)", englishName: "English (UK)", flag: "🇬🇧"),
        AppLanguageOption(code: "vi", nativeName: "Tiếng Việt", englishName: "Vietnamese", flag: "🇻🇳"),
        AppLanguageOption(code: "ja", nativeName: "日本語", englishName: "Japanese", flag: "🇯🇵"),
        AppLanguageOption(code: "ko", nativeName: "한국어", englishName: "Korean", flag: "🇰🇷"),
        AppLanguageOption(code: "de", nativeName: "Deutsch", englishName: "German", flag: "🇩🇪"),
        AppLanguageOption(code: "fr", nativeName: "Français", englishName: "French", flag: "🇫🇷"),
        AppLanguageOption(code: "es", nativeName: "Español", englishName: "Spanish", flag: "🇪🇸"),
        AppLanguageOption(code: "it", nativeName: "Italiano", englishName: "Italian", flag: "🇮🇹"),
        AppLanguageOption(code: "pt-BR", nativeName: "Português (Brasil)", englishName: "Portuguese (Brazil)", flag: "🇧🇷"),
        AppLanguageOption(code: "pt-PT", nativeName: "Português (Portugal)", englishName: "Portuguese (Portugal)", flag: "🇵🇹"),
        AppLanguageOption(code: "nl", nativeName: "Nederlands", englishName: "Dutch", flag: "🇳🇱"),
        AppLanguageOption(code: "pl", nativeName: "Polski", englishName: "Polish", flag: "🇵🇱"),
        AppLanguageOption(code: "sv", nativeName: "Svenska", englishName: "Swedish", flag: "🇸🇪"),
        AppLanguageOption(code: "da", nativeName: "Dansk", englishName: "Danish", flag: "🇩🇰"),
        AppLanguageOption(code: "nb", nativeName: "Norsk Bokmål", englishName: "Norwegian Bokmål", flag: "🇳🇴"),
        AppLanguageOption(code: "fi", nativeName: "Suomi", englishName: "Finnish", flag: "🇫🇮"),
        AppLanguageOption(code: "cs", nativeName: "Čeština", englishName: "Czech", flag: "🇨🇿"),
        AppLanguageOption(code: "tr", nativeName: "Türkçe", englishName: "Turkish", flag: "🇹🇷"),
        AppLanguageOption(code: "zh-Hans", nativeName: "简体中文", englishName: "Chinese (Simplified)", flag: "🇨🇳"),
        AppLanguageOption(code: "zh-Hant", nativeName: "繁體中文", englishName: "Chinese (Traditional)", flag: "🇹🇼"),
        AppLanguageOption(code: "th", nativeName: "ไทย", englishName: "Thai", flag: "🇹🇭"),
        AppLanguageOption(code: "id", nativeName: "Bahasa Indonesia", englishName: "Indonesian", flag: "🇮🇩")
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
    /// so in-app language changes take effect immediately across all 23 locales without restart.
    public static func localizationBundle(for locale: Locale) -> Bundle {
        let effective = locale.identifier.isEmpty ? Locale.current : locale
        let rawIdentifier = effective.identifier.replacingOccurrences(of: "_", with: "-")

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

        let langCode = effective.language.languageCode?.identifier
        let scriptCode = effective.language.script?.identifier
        let regionCode = effective.region?.identifier

        if let langCode, let scriptCode {
            candidates.append("\(langCode)-\(scriptCode)")
        }
        if let langCode, let regionCode {
            candidates.append("\(langCode)-\(regionCode)")
        }
        if let langCode {
            // Map Norwegian macro-code "no" to bundled "nb"
            if langCode == "no" {
                candidates.append("nb")
            }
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
