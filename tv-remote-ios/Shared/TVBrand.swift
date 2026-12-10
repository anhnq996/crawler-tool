import Foundation

public enum TVBrand: String, Codable, CaseIterable, Identifiable, Sendable {
    case samsungTizen
    case lgWebOS
    case roku
    case androidTV
    case appleTV
    case demoTV

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .samsungTizen:
            return "Samsung Smart TV"
        case .lgWebOS:
            return "LG webOS TV"
        case .roku:
            return "Roku / Roku TV"
        case .androidTV:
            return "Android TV / Google TV"
        case .appleTV:
            return "Apple TV"
        case .demoTV:
            return "Interactive Demo TV"
        }
    }

    public var shortName: String {
        switch self {
        case .samsungTizen: return "Samsung"
        case .lgWebOS: return "LG"
        case .roku: return "Roku"
        case .androidTV: return "Android TV"
        case .appleTV: return "Apple TV"
        case .demoTV: return "Demo TV"
        }
    }

    public var defaultPort: Int {
        switch self {
        case .samsungTizen: return 8002
        case .lgWebOS: return 3000
        case .roku: return 8060
        case .androidTV: return 6466
        case .appleTV: return 7000
        case .demoTV: return 0
        }
    }

    public var sfSymbol: String {
        switch self {
        case .samsungTizen: return "tv.fill"
        case .lgWebOS: return "display"
        case .roku: return "tv.and.mediabox"
        case .androidTV: return "play.tv"
        case .appleTV: return "appletv.fill"
        case .demoTV: return "sparkles.tv"
        }
    }

    public var accentColorHex: String {
        switch self {
        case .samsungTizen: return "#2563EB"
        case .lgWebOS: return "#DB2777"
        case .roku: return "#7C3AED"
        case .androidTV: return "#059669"
        case .appleTV: return "#475569"
        case .demoTV: return "#0EA5E9"
        }
    }

    public var supportsWakeOnLAN: Bool {
        switch self {
        case .samsungTizen, .lgWebOS, .androidTV:
            return true
        case .roku, .appleTV, .demoTV:
            return false
        }
    }

    public var supportsAppLaunch: Bool {
        switch self {
        case .samsungTizen, .lgWebOS, .roku, .demoTV:
            return true
        case .androidTV, .appleTV:
            return false
        }
    }

    public var supportsKeyboardText: Bool {
        switch self {
        case .samsungTizen, .lgWebOS, .roku, .demoTV:
            return true
        case .androidTV, .appleTV:
            return false
        }
    }

    public var supportsTouchpadPointer: Bool {
        switch self {
        case .samsungTizen, .lgWebOS, .roku, .demoTV:
            return true
        case .androidTV, .appleTV:
            return false
        }
    }

    public var protocolLabel: String {
        switch self {
        case .samsungTizen: return "Tizen WebSocket (8002 / 8001)"
        case .lgWebOS: return "webOS SSAP (3000)"
        case .roku: return "Roku ECP HTTP (8060)"
        case .androidTV: return "Android TV Remote v2 (6466)"
        case .appleTV: return "Control Center Companion"
        case .demoTV: return "On-Device Virtual Simulator"
        }
    }

    public var pairingInstructionsKey: String {
        switch self {
        case .samsungTizen:
            return "Keep your iPhone and Samsung TV on the same Wi-Fi. When connecting for the first time, select Allow on your TV screen."
        case .lgWebOS:
            return "Enable LG Connect Apps in TV Network settings, connect to the same Wi-Fi, and accept the pairing prompt on your TV."
        case .roku:
            return "Go to Settings → System → Advanced system settings → Control by mobile apps and set Network access to Enabled."
        case .androidTV:
            return "BeamRemote probes Android TV availability on ports 6466/6467 and supports Wake-on-LAN. Full remote key injection requires Google TV TLS pairing."
        case .appleTV:
            return "Apple reserves encrypted Apple TV remote control for the built-in iOS Control Center Remote. Keep this TV saved here as a room bookmark."
        case .demoTV:
            return "Built-in virtual TV so you can test every button, touchpad gesture, keyboard paste, app launch, and macro without a physical TV."
        }
    }
}
