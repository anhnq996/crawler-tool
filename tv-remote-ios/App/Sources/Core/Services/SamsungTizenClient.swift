import Foundation

public struct SamsungDeviceMetadata: Equatable, Sendable {
    public let name: String
    public let modelName: String
    public let macAddress: String
    public let supportsTokenAuth: Bool
}

@MainActor
public final class SamsungTizenClient: TVProtocolDriver {
    public let brand: TVBrand = .samsungTizen
    public var stateHandler: ((TVConnectionState) -> Void)?
    public var tokenHandler: ((String) -> Void)?

    private var session: URLSession?
    private var webSocketTask: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var currentToken: String = ""
    private var isConnected = false

    public init() {}

    public func connect(
        ipAddress: String,
        port: Int,
        pairingToken: String
    ) async throws {
        disconnect()

        let cleanIP = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard LANHostValidator.isValidLANTargetHost(cleanIP) else {
            throw TVDriverError.invalidHost
        }

        currentToken = pairingToken
        stateHandler?(.connecting)

        let preferredPort = port > 0 ? port : 8002
        let useTLS = preferredPort == 8002
        guard let url = Self.makeWebSocketURL(
            ipAddress: cleanIP,
            port: preferredPort,
            useTLS: useTLS,
            appName: AppConstants.appName,
            token: pairingToken
        ) else {
            throw TVDriverError.invalidHost
        }

        let urlSession = URLSession(
            configuration: .default,
            delegate: LocalNetworkTLSDelegate.shared,
            delegateQueue: nil
        )
        self.session = urlSession

        let task = urlSession.webSocketTask(with: url)
        self.webSocketTask = task
        task.resume()

        do {
            try await awaitHandshake(on: task)
        } catch {
            // Fallback from wss:8002 to ws:8001 for older 2016-2017 Tizen TVs
            if useTLS,
               let fallbackURL = Self.makeWebSocketURL(
                   ipAddress: cleanIP,
                   port: 8001,
                   useTLS: false,
                   appName: AppConstants.appName,
                   token: pairingToken
               ) {
                task.cancel(with: .goingAway, reason: nil)
                let fallbackTask = urlSession.webSocketTask(with: fallbackURL)
                self.webSocketTask = fallbackTask
                fallbackTask.resume()
                do {
                    try await awaitHandshake(on: fallbackTask)
                    startReceiveLoop(on: fallbackTask)
                    return
                } catch let fallbackError {
                    disconnect()
                    stateHandler?(.failed(fallbackError.localizedDescription))
                    throw fallbackError
                }
            }
            disconnect()
            stateHandler?(.failed(error.localizedDescription))
            throw error
        }

        startReceiveLoop(on: task)
    }

    public func disconnect() {
        receiveTask?.cancel()
        receiveTask = nil
        webSocketTask?.cancel(with: .normalClosure, reason: nil)
        webSocketTask = nil
        session?.invalidateAndCancel()
        session = nil
        isConnected = false
        stateHandler?(.disconnected)
    }

    public func send(_ command: TVCommand) async throws {
        guard isConnected, let task = webSocketTask else {
            throw TVDriverError.notConnected
        }

        if case .powerOn = command {
            // Power on uses Wake-on-LAN at the connection manager layer.
            return
        }

        guard let payloadString = Self.commandPayloadString(for: command) else {
            throw TVDriverError.unsupportedCommand(command, .samsungTizen)
        }

        try await task.send(.string(payloadString))
    }

    private func awaitHandshake(on task: URLSessionWebSocketTask) async throws {
        stateHandler?(.awaitingTVApproval)
        let startedAt = Date()
        let timeoutTask = Task {
            try? await Task.sleep(for: .seconds(12))
            guard !Task.isCancelled else { return }
            task.cancel(with: .goingAway, reason: nil)
        }
        defer { timeoutTask.cancel() }

        let message: URLSessionWebSocketTask.Message
        do {
            message = try await task.receive()
        } catch {
            if Date().timeIntervalSince(startedAt) >= 11.8 {
                throw TVDriverError.connectionFailed(L10n.tr("Connection timed out."))
            }
            throw error
        }
        switch message {
        case .string(let text):
            handleIncomingMessage(text)
        case .data(let data):
            if let text = String(data: data, encoding: .utf8) {
                handleIncomingMessage(text)
            }
        @unknown default:
            break
        }
        isConnected = true
        stateHandler?(.connected)
    }

    private func startReceiveLoop(on task: URLSessionWebSocketTask) {
        receiveTask?.cancel()
        receiveTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let message = try await task.receive()
                    guard let self else { return }
                    switch message {
                    case .string(let text):
                        self.handleIncomingMessage(text)
                    case .data(let data):
                        if let text = String(data: data, encoding: .utf8) {
                            self.handleIncomingMessage(text)
                        }
                    @unknown default:
                        break
                    }
                } catch {
                    guard let self, !Task.isCancelled else { return }
                    self.isConnected = false
                    self.stateHandler?(.disconnected)
                    return
                }
            }
        }
    }

    private func handleIncomingMessage(_ text: String) {
        if let extractedToken = Self.extractPairingToken(from: text),
           extractedToken != currentToken {
            currentToken = extractedToken
            tokenHandler?(extractedToken)
        }
    }

    // MARK: - Pure Static Protocol Builders & Parsers (Unit-Testable)

    nonisolated public static func makeWebSocketURL(
        ipAddress: String,
        port: Int = 8002,
        useTLS: Bool = true,
        appName: String = AppConstants.appName,
        token: String = ""
    ) -> URL? {
        let cleanIP = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanIP.isEmpty else { return nil }

        let encodedName = Data(appName.utf8).base64EncodedString()
        let scheme = useTLS ? "wss" : "ws"
        var components = URLComponents()
        components.scheme = scheme
        components.host = cleanIP
        components.port = port
        components.path = "/api/v2/channels/samsung.remote.control"

        var items = [URLQueryItem(name: "name", value: encodedName)]
        let cleanToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanToken.isEmpty {
            items.append(URLQueryItem(name: "token", value: cleanToken))
        }
        components.queryItems = items
        return components.url
    }

    nonisolated public static func keyCode(for command: TVCommand) -> String? {
        switch command {
        case .power: return "KEY_POWER"
        case .powerOff: return "KEY_POWEROFF"
        case .powerOn: return nil
        case .volumeUp: return "KEY_VOLUP"
        case .volumeDown: return "KEY_VOLDOWN"
        case .mute: return "KEY_MUTE"
        case .channelUp: return "KEY_CHUP"
        case .channelDown: return "KEY_CHDOWN"
        case .up: return "KEY_UP"
        case .down: return "KEY_DOWN"
        case .left: return "KEY_LEFT"
        case .right: return "KEY_RIGHT"
        case .select: return "KEY_ENTER"
        case .back: return "KEY_RETURN"
        case .home: return "KEY_HOME"
        case .menu: return "KEY_MENU"
        case .source: return "KEY_SOURCE"
        case .playPause: return "KEY_PLAY"
        case .rewind: return "KEY_REWIND"
        case .fastForward: return "KEY_FF"
        case .settings: return "KEY_TOOLS"
        case .info: return "KEY_INFO"
        case .number(let digit) where (0...9).contains(digit):
            return "KEY_\(digit)"
        case .deleteText:
            return "KEY_RETURN"
        default:
            return nil
        }
    }

    nonisolated public static func commandPayloadString(for command: TVCommand) -> String? {
        let payloadObject: [String: Any]

        switch command {
        case .sendText(let text):
            let encodedText = Data(text.utf8).base64EncodedString()
            payloadObject = [
                "method": "ms.remote.control",
                "params": [
                    "Cmd": encodedText,
                    "DataOfCmd": "base64",
                    "TypeOfRemote": "SendInputString"
                ]
            ]
        case .launchApp(let app):
            payloadObject = [
                "method": "ms.channel.emit",
                "params": [
                    "event": "ed.apps.launch",
                    "to": "host",
                    "data": [
                        "appId": app.samsungAppID,
                        "action_type": "DEEP_LINK"
                    ]
                ]
            ]
        default:
            guard let key = keyCode(for: command) else { return nil }
            payloadObject = [
                "method": "ms.remote.control",
                "params": [
                    "Cmd": "Click",
                    "DataOfCmd": key,
                    "Option": "false",
                    "TypeOfRemote": "SendRemoteKey"
                ]
            ]
        }

        guard let data = try? JSONSerialization.data(withJSONObject: payloadObject, options: []),
              let jsonString = String(data: data, encoding: .utf8) else {
            return nil
        }
        return jsonString
    }

    nonisolated public static func extractPairingToken(from jsonText: String) -> String? {
        guard let data = jsonText.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let event = object["event"] as? String,
              event == "ms.channel.connect",
              let payloadData = object["data"] as? [String: Any],
              let token = payloadData["token"] as? String else {
            return nil
        }
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? nil : clean
    }

    nonisolated public static func parseDeviceInfo(_ data: Data) -> SamsungDeviceMetadata? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let device = root["device"] as? [String: Any] else {
            return nil
        }
        let name = (device["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Samsung Smart TV"
        let model = (device["modelName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let mac = (device["wifiMac"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
        let tokenSupport = (device["TokenAuthSupport"] as? String)?.lowercased() == "true"
        return SamsungDeviceMetadata(
            name: name.isEmpty ? "Samsung Smart TV" : name,
            modelName: model,
            macAddress: mac,
            supportsTokenAuth: tokenSupport
        )
    }
}
