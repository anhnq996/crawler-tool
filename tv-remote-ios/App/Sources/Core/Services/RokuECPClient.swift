import Foundation

public struct RokuDeviceMetadata: Equatable, Sendable {
    public let friendlyName: String
    public let modelName: String
    public let serialNumber: String
    public let macAddress: String
}

@MainActor
public final class RokuECPClient: TVProtocolDriver {
    public let brand: TVBrand = .roku
    public var stateHandler: ((TVConnectionState) -> Void)?
    public var tokenHandler: ((String) -> Void)?

    private var baseIP: String = ""
    private var basePort: Int = 8060
    private var session: URLSession = .shared
    private var isConnected = false

    public init() {}

    public func connect(
        ipAddress: String,
        port: Int,
        pairingToken: String
    ) async throws {
        let cleanIP = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard LANHostValidator.isValidLANTargetHost(cleanIP) else {
            throw TVDriverError.invalidHost
        }

        baseIP = cleanIP
        basePort = port > 0 ? port : 8060
        stateHandler?(.connecting)

        guard let infoURL = Self.deviceInfoURL(ipAddress: cleanIP, port: basePort) else {
            throw TVDriverError.invalidHost
        }

        var request = URLRequest(url: infoURL)
        request.timeoutInterval = 3.5

        do {
            let (_, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw TVDriverError.connectionFailed("Roku returned HTTP \(http.statusCode)")
            }
            isConnected = true
            stateHandler?(.connected)
        } catch {
            isConnected = false
            stateHandler?(.failed(error.localizedDescription))
            throw error
        }
    }

    public func disconnect() {
        isConnected = false
        stateHandler?(.disconnected)
    }

    public func send(_ command: TVCommand) async throws {
        guard isConnected, !baseIP.isEmpty else {
            throw TVDriverError.notConnected
        }

        let urls = Self.requestURLs(for: command, ipAddress: baseIP, port: basePort)
        guard !urls.isEmpty else {
            throw TVDriverError.unsupportedCommand(command, .roku)
        }

        for url in urls {
            guard isConnected, !Task.isCancelled else {
                throw TVDriverError.notConnected
            }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.timeoutInterval = 3.0
            let (_, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw TVDriverError.connectionFailed("Roku ECP HTTP \(http.statusCode)")
            }
        }
    }

    // MARK: - Pure Static ECP Builders & Parsers (Unit-Testable)

    nonisolated public static func deviceInfoURL(ipAddress: String, port: Int = 8060) -> URL? {
        var components = URLComponents()
        components.scheme = "http"
        components.host = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        components.port = port
        components.path = "/query/device-info"
        return components.url
    }

    nonisolated public static func keyName(for command: TVCommand) -> String? {
        switch command {
        case .power, .powerOff: return "PowerOff"
        case .powerOn: return "PowerOn"
        case .volumeUp: return "VolumeUp"
        case .volumeDown: return "VolumeDown"
        case .mute: return "VolumeMute"
        case .channelUp: return "ChannelUp"
        case .channelDown: return "ChannelDown"
        case .up: return "Up"
        case .down: return "Down"
        case .left: return "Left"
        case .right: return "Right"
        case .select: return "Select"
        case .back: return "Back"
        case .home: return "Home"
        case .menu, .settings: return "Info"
        case .info: return "Info"
        case .source: return "InputHDMI1"
        case .playPause: return "Play"
        case .rewind: return "Rev"
        case .fastForward: return "Fwd"
        case .deleteText: return "Backspace"
        default:
            return nil
        }
    }

    nonisolated public static func requestURLs(
        for command: TVCommand,
        ipAddress: String,
        port: Int = 8060
    ) -> [URL] {
        let cleanIP = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanIP.isEmpty else { return [] }

        switch command {
        case .launchApp(let app):
            guard let url = buildURL(ipAddress: cleanIP, port: port, path: "/launch/\(app.rokuAppID)") else {
                return []
            }
            return [url]

        case .sendText(let text):
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
            var urls: [URL] = []
            for scalar in text.unicodeScalars {
                let charStr = String(scalar)
                if let encoded = charStr.addingPercentEncoding(withAllowedCharacters: allowed),
                   let url = buildURL(ipAddress: cleanIP, port: port, path: "/keypress/Lit_\(encoded)") {
                    urls.append(url)
                }
            }
            return urls

        default:
            guard let key = keyName(for: command),
                  let url = buildURL(ipAddress: cleanIP, port: port, path: "/keypress/\(key)") else {
                return []
            }
            return [url]
        }
    }

    nonisolated private static func buildURL(ipAddress: String, port: Int, path: String) -> URL? {
        var components = URLComponents()
        components.scheme = "http"
        components.host = ipAddress
        components.port = port
        components.percentEncodedPath = path
        return components.url
    }

    nonisolated public static func parseDeviceInfoXML(_ xml: String) -> RokuDeviceMetadata? {
        func extractTag(_ tag: String) -> String? {
            let open = "<\(tag)>"
            let close = "</\(tag)>"
            guard let start = xml.range(of: open)?.upperBound,
                  let end = xml[start...].range(of: close)?.lowerBound else {
                return nil
            }
            return String(xml[start..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let name = extractTag("friendly-device-name")
            ?? extractTag("user-device-name")
            ?? extractTag("model-name")
        guard let resolvedName = name, !resolvedName.isEmpty else { return nil }

        let model = extractTag("model-name") ?? ""
        let serial = extractTag("serial-number") ?? ""
        let mac = (extractTag("wifi-mac") ?? extractTag("ethernet-mac") ?? "").uppercased()

        return RokuDeviceMetadata(
            friendlyName: resolvedName,
            modelName: model,
            serialNumber: serial,
            macAddress: mac
        )
    }
}
