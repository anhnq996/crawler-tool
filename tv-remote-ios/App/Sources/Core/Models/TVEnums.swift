import Foundation

public enum TVStreamingApp: String, Codable, CaseIterable, Identifiable, Sendable {
    case netflix
    case youtube
    case primeVideo
    case disneyPlus
    case spotify
    case appleTV
    case plex
    case hboMax

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .netflix: return "Netflix"
        case .youtube: return "YouTube"
        case .primeVideo: return "Prime Video"
        case .disneyPlus: return "Disney+"
        case .spotify: return "Spotify"
        case .appleTV: return "Apple TV"
        case .plex: return "Plex"
        case .hboMax: return "Max"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .netflix: return "film.stack.fill"
        case .youtube: return "play.rectangle.fill"
        case .primeVideo: return "play.square.fill"
        case .disneyPlus: return "sparkles.tv.fill"
        case .spotify: return "music.note.list"
        case .appleTV: return "appletv.fill"
        case .plex: return "play.circle.fill"
        case .hboMax: return "theatermasks.fill"
        }
    }

    public var brandColorHex: String {
        switch self {
        case .netflix: return "#E50914"
        case .youtube: return "#FF0033"
        case .primeVideo: return "#00A8E1"
        case .disneyPlus: return "#113CCF"
        case .spotify: return "#1DB954"
        case .appleTV: return "#334155"
        case .plex: return "#E5A00D"
        case .hboMax: return "#002BE7"
        }
    }

    public var samsungAppID: String {
        switch self {
        case .netflix: return "11101200001"
        case .youtube: return "111299001912"
        case .primeVideo: return "3201512006785"
        case .disneyPlus: return "3201901017640"
        case .spotify: return "3201606009684"
        case .appleTV: return "3201807016597"
        case .plex: return "3201512006963"
        case .hboMax: return "3202301029760"
        }
    }

    public var lgAppID: String {
        switch self {
        case .netflix: return "netflix"
        case .youtube: return "youtube.leanback.v4"
        case .primeVideo: return "amazon"
        case .disneyPlus: return "com.disney.disneyplus-prod"
        case .spotify: return "spotify-beehive"
        case .appleTV: return "com.apple.appletv"
        case .plex: return "cdp-30"
        case .hboMax: return "com.wbd.stream"
        }
    }

    public var rokuAppID: String {
        switch self {
        case .netflix: return "12"
        case .youtube: return "837"
        case .primeVideo: return "13"
        case .disneyPlus: return "291097"
        case .spotify: return "22297"
        case .appleTV: return "551012"
        case .plex: return "13535"
        case .hboMax: return "61322"
        }
    }
}

public enum TVCommand: Codable, Hashable, Sendable {
    case power
    case powerOn
    case powerOff
    case volumeUp
    case volumeDown
    case mute
    case channelUp
    case channelDown
    case up
    case down
    case left
    case right
    case select
    case back
    case home
    case menu
    case source
    case playPause
    case rewind
    case fastForward
    case settings
    case info
    case number(Int)
    case launchApp(TVStreamingApp)
    case sendText(String)
    case deleteText

    public var requiresPro: Bool {
        switch self {
        case .launchApp, .sendText, .deleteText, .powerOn:
            return true
        default:
            return false
        }
    }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .power: return L10n.tr("Power", locale: locale)
        case .powerOn: return L10n.tr("Wake TV", locale: locale)
        case .powerOff: return L10n.tr("Power Off", locale: locale)
        case .volumeUp: return L10n.tr("Volume Up", locale: locale)
        case .volumeDown: return L10n.tr("Volume Down", locale: locale)
        case .mute: return L10n.tr("Mute", locale: locale)
        case .channelUp: return L10n.tr("Channel Up", locale: locale)
        case .channelDown: return L10n.tr("Channel Down", locale: locale)
        case .up: return L10n.tr("Navigate Up", locale: locale)
        case .down: return L10n.tr("Navigate Down", locale: locale)
        case .left: return L10n.tr("Navigate Left", locale: locale)
        case .right: return L10n.tr("Navigate Right", locale: locale)
        case .select: return L10n.tr("OK / Select", locale: locale)
        case .back: return L10n.tr("Back", locale: locale)
        case .home: return L10n.tr("Home", locale: locale)
        case .menu: return L10n.tr("Menu", locale: locale)
        case .source: return L10n.tr("Input Source", locale: locale)
        case .playPause: return L10n.tr("Play / Pause", locale: locale)
        case .rewind: return L10n.tr("Rewind", locale: locale)
        case .fastForward: return L10n.tr("Fast Forward", locale: locale)
        case .settings: return L10n.tr("Settings", locale: locale)
        case .info: return L10n.tr("Info", locale: locale)
        case .number(let digit):
            return L10n.tr("Number %d", locale: locale, arguments: [digit])
        case .launchApp(let app):
            return L10n.tr("Launch %@", locale: locale, arguments: [app.displayName])
        case .sendText(let text):
            let preview = String(text.prefix(16))
            return L10n.tr("Type \"%@\"", locale: locale, arguments: [preview])
        case .deleteText:
            return L10n.tr("Backspace", locale: locale)
        }
    }

    public var sfSymbol: String {
        switch self {
        case .power, .powerOn, .powerOff: return "power"
        case .volumeUp: return "speaker.wave.3.fill"
        case .volumeDown: return "speaker.wave.1.fill"
        case .mute: return "speaker.slash.fill"
        case .channelUp: return "chevron.up"
        case .channelDown: return "chevron.down"
        case .up: return "chevron.up"
        case .down: return "chevron.down"
        case .left: return "chevron.left"
        case .right: return "chevron.right"
        case .select: return "circle.inset.filled"
        case .back: return "arrow.uturn.backward"
        case .home: return "house.fill"
        case .menu: return "line.3.horizontal"
        case .source: return "rectangle.connected.to.line.below"
        case .playPause: return "playpause.fill"
        case .rewind: return "backward.fill"
        case .fastForward: return "forward.fill"
        case .settings: return "gearshape.fill"
        case .info: return "info.circle"
        case .number(let digit): return "\(max(0, min(9, digit))).square"
        case .launchApp(let app): return app.sfSymbol
        case .sendText: return "keyboard.fill"
        case .deleteText: return "delete.left.fill"
        }
    }

    public static var macroPresetCommands: [TVCommand] {
        [
            .powerOn,
            .powerOff,
            .power,
            .home,
            .mute,
            .volumeUp,
            .volumeDown,
            .source,
            .up,
            .down,
            .left,
            .right,
            .select,
            .back,
            .playPause,
            .launchApp(.netflix),
            .launchApp(.youtube),
            .launchApp(.primeVideo),
            .launchApp(.disneyPlus),
            .launchApp(.spotify),
            .launchApp(.appleTV),
            .launchApp(.plex),
            .launchApp(.hboMax)
        ]
    }
}

public enum TVConnectionState: Equatable, Sendable {
    case disconnected
    case connecting
    case awaitingTVApproval
    case connected
    case failed(String)

    public var isConnected: Bool {
        if case .connected = self {
            return true
        }
        return false
    }

    public var localizedLabel: String {
        localizedLabel(locale: L10n.activeLocale)
    }

    public func localizedLabel(locale: Locale) -> String {
        switch self {
        case .disconnected:
            return L10n.tr("Disconnected", locale: locale)
        case .connecting:
            return L10n.tr("Connecting…", locale: locale)
        case .awaitingTVApproval:
            return L10n.tr("Accept on TV screen…", locale: locale)
        case .connected:
            return L10n.tr("Connected", locale: locale)
        case .failed(let message):
            return message
        }
    }
}

public enum TouchpadSensitivity: String, Codable, CaseIterable, Identifiable, Sendable {
    case low
    case medium
    case high

    public var id: String { rawValue }

    public var localizedTitle: String {
        localizedTitle(locale: L10n.activeLocale)
    }

    public func localizedTitle(locale: Locale) -> String {
        switch self {
        case .low: return L10n.tr("Low", locale: locale)
        case .medium: return L10n.tr("Medium", locale: locale)
        case .high: return L10n.tr("High", locale: locale)
        }
    }

    /// Distance in points required on the touchpad before triggering one directional step.
    public var swipeStepPoints: Double {
        switch self {
        case .low: return 44.0
        case .medium: return 30.0
        case .high: return 20.0
        }
    }
}

public struct TVMacroStep: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var command: TVCommand
    public var delayMilliseconds: Int

    public init(
        id: UUID = UUID(),
        command: TVCommand,
        delayMilliseconds: Int = 450
    ) {
        self.id = id
        self.command = command
        self.delayMilliseconds = max(0, min(15_000, delayMilliseconds))
    }
}

public struct DiscoveredTV: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let ipAddress: String
    public let port: Int
    public let brand: TVBrand
    public let modelName: String
    public let macAddress: String
    public let discoverySource: String

    public init(
        id: String? = nil,
        name: String,
        ipAddress: String,
        port: Int? = nil,
        brand: TVBrand,
        modelName: String = "",
        macAddress: String = "",
        discoverySource: String = "LAN"
    ) {
        self.ipAddress = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        self.brand = brand
        let resolvedPort = port ?? brand.defaultPort
        self.port = resolvedPort
        self.id = id ?? "\(brand.rawValue):\(self.ipAddress):\(resolvedPort)"
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.modelName = modelName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.macAddress = macAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        self.discoverySource = discoverySource
    }
}
