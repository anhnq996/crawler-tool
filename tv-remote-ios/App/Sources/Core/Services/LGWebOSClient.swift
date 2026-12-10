import Foundation

@MainActor
public final class LGWebOSClient: TVProtocolDriver {
    public let brand: TVBrand = .lgWebOS
    public var stateHandler: ((TVConnectionState) -> Void)?
    public var tokenHandler: ((String) -> Void)?

    private var session: URLSession?
    private var webSocketTask: URLSessionWebSocketTask?
    private var pointerSocketTask: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var currentClientKey: String = ""
    private var requestCounter = 1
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

        currentClientKey = pairingToken
        stateHandler?(.connecting)

        let resolvedPort = port > 0 ? port : 3000
        let useTLS = resolvedPort == 3001
        guard let url = Self.makeWebSocketURL(ipAddress: cleanIP, port: resolvedPort, useTLS: useTLS) else {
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

        guard let registerJSON = Self.registrationPayloadString(clientKey: pairingToken) else {
            throw TVDriverError.encodingFailed
        }

        stateHandler?(.awaitingTVApproval)
        try await task.send(.string(registerJSON))

        // Wait for explicit "registered" confirmation within 15 seconds (handles intermediate "prompt" frames).
        let deadline = Date().addingTimeInterval(15.0)
        let timeoutTask = Task {
            try? await Task.sleep(for: .seconds(15.0))
            guard !Task.isCancelled else { return }
            task.cancel(with: .goingAway, reason: nil)
        }
        defer { timeoutTask.cancel() }

        var didRegister = false
        while Date() < deadline && !Task.isCancelled {
            let message: URLSessionWebSocketTask.Message
            do {
                message = try await task.receive()
            } catch {
                let reason = Date() >= deadline
                    ? L10n.tr("Connection timed out.")
                    : error.localizedDescription
                disconnect()
                stateHandler?(.failed(reason))
                throw TVDriverError.connectionFailed(reason)
            }

            if case .string(let text) = message {
                let outcome = Self.parseRegistrationOutcome(from: text)
                switch outcome {
                case .registered(let key):
                    if let key, !key.isEmpty, key != currentClientKey {
                        currentClientKey = key
                        tokenHandler?(key)
                    }
                    didRegister = true
                case .promptDisplayed:
                    stateHandler?(.awaitingTVApproval)
                case .error(let reason):
                    disconnect()
                    stateHandler?(.failed(reason))
                    throw TVDriverError.connectionFailed(reason)
                case .unknown:
                    break
                }
            }

            if didRegister {
                break
            }
        }

        guard didRegister else {
            let timeoutMessage = L10n.tr("Connection timed out.")
            disconnect()
            stateHandler?(.failed(timeoutMessage))
            throw TVDriverError.connectionFailed(timeoutMessage)
        }

        isConnected = true
        stateHandler?(.connected)
        startReceiveLoop(on: task)
        requestPointerInputSocket(on: task)
    }

    public func disconnect() {
        receiveTask?.cancel()
        receiveTask = nil
        pointerSocketTask?.cancel(with: .normalClosure, reason: nil)
        pointerSocketTask = nil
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
            return
        }

        if let pointerPayload = Self.pointerButtonPayload(for: command),
           let ptrTask = pointerSocketTask {
            try await ptrTask.send(.string(pointerPayload))
            return
        }

        requestCounter += 1
        guard let payload = Self.commandPayloadString(for: command, requestID: "req_\(requestCounter)") else {
            throw TVDriverError.unsupportedCommand(command, .lgWebOS)
        }

        try await task.send(.string(payload))
    }

    private func requestPointerInputSocket(on task: URLSessionWebSocketTask) {
        let envelope: [String: Any] = [
            "id": "ptr_init",
            "type": "request",
            "uri": "ssap://com.webos.service.networkinput/getPointerInputSocket"
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: envelope, options: []),
              let jsonText = String(data: data, encoding: .utf8) else {
            return
        }
        Task {
            try? await task.send(.string(jsonText))
        }
    }

    private func openPointerSocket(at socketPath: String) {
        guard let session,
              let url = URL(string: socketPath),
              let scheme = url.scheme?.lowercased(),
              (scheme == "ws" || scheme == "wss"),
              let host = url.host,
              LANHostValidator.isPrivateLANHost(host) else {
            return
        }
        pointerSocketTask?.cancel(with: .normalClosure, reason: nil)
        let ptrTask = session.webSocketTask(with: url)
        pointerSocketTask = ptrTask
        ptrTask.resume()
    }

    private func startReceiveLoop(on task: URLSessionWebSocketTask) {
        receiveTask?.cancel()
        receiveTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let message = try await task.receive()
                    guard let self else { return }
                    if case .string(let text) = message {
                        if case .registered(let key) = Self.parseRegistrationOutcome(from: text),
                           let key, !key.isEmpty, key != self.currentClientKey {
                            self.currentClientKey = key
                            self.tokenHandler?(key)
                        }
                        if let socketPath = Self.extractPointerSocketPath(from: text) {
                            self.openPointerSocket(at: socketPath)
                        }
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

    // MARK: - Pure Static Protocol Builders & Parsers (Unit-Testable)

    public enum RegistrationOutcome: Equatable, Sendable {
        case promptDisplayed
        case registered(String?)
        case error(String)
        case unknown
    }

    nonisolated public static func makeWebSocketURL(
        ipAddress: String,
        port: Int = 3000,
        useTLS: Bool = false
    ) -> URL? {
        let cleanIP = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanIP.isEmpty else { return nil }
        var components = URLComponents()
        components.scheme = useTLS ? "wss" : "ws"
        components.host = cleanIP
        components.port = port
        return components.url
    }

    nonisolated public static func registrationPayloadString(clientKey: String = "") -> String? {
        var payload: [String: Any] = [
            "forcePairing": false,
            "pairingType": "PROMPT",
            "manifest": [
                "manifestVersion": 1,
                "appVersion": "1.0.0",
                "permissions": [
                    "LAUNCH",
                    "LAUNCH_WEBAPP",
                    "CONTROL_AUDIO",
                    "CONTROL_POWER",
                    "CONTROL_DISPLAY",
                    "CONTROL_INPUT_TEXT",
                    "CONTROL_INPUT_TV",
                    "CONTROL_MOUSE_AND_KEYBOARD",
                    "READ_INSTALLED_APPS"
                ]
            ]
        ]

        let cleanKey = clientKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanKey.isEmpty {
            payload["client-key"] = cleanKey
        }

        let envelope: [String: Any] = [
            "id": "register_0",
            "type": "register",
            "payload": payload
        ]

        guard let data = try? JSONSerialization.data(withJSONObject: envelope, options: []),
              let string = String(data: data, encoding: .utf8) else {
            return nil
        }
        return string
    }

    nonisolated public static func parseRegistrationOutcome(from jsonText: String) -> RegistrationOutcome {
        guard let data = jsonText.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = object["type"] as? String else {
            return .unknown
        }

        if type == "registered" {
            let payload = object["payload"] as? [String: Any]
            let key = (payload?["client-key"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return .registered(key)
        }
        if type == "response",
           let payload = object["payload"] as? [String: Any],
           (payload["pairingType"] as? String) == "PROMPT" {
            return .promptDisplayed
        }
        if type == "error" {
            let errorMsg = (object["error"] as? String) ?? "LG pairing failed"
            return .error(errorMsg)
        }
        return .unknown
    }

    nonisolated public static func ssapCommandDescriptor(for command: TVCommand) -> (uri: String, payload: [String: Any]?)? {
        switch command {
        case .power, .powerOff:
            return ("ssap://system/turnOff", nil)
        case .volumeUp:
            return ("ssap://audio/volumeUp", nil)
        case .volumeDown:
            return ("ssap://audio/volumeDown", nil)
        case .mute:
            return ("ssap://audio/setMute", ["mute": true])
        case .channelUp:
            return ("ssap://tv/channelUp", nil)
        case .channelDown:
            return ("ssap://tv/channelDown", nil)
        case .playPause:
            return ("ssap://media.controls/play", nil)
        case .rewind:
            return ("ssap://media.controls/rewind", nil)
        case .fastForward:
            return ("ssap://media.controls/fastForward", nil)
        case .home:
            return ("ssap://system.launcher/launch", ["id": "com.webos.app.home"])
        case .source:
            return ("ssap://system.launcher/launch", ["id": "com.webos.app.connection"])
        case .settings:
            return ("ssap://system.launcher/launch", ["id": "com.palm.app.settings"])
        case .launchApp(let app):
            return ("ssap://system.launcher/launch", ["id": app.lgAppID])
        case .sendText(let text):
            return ("ssap://com.webos.service.ime/insertText", ["text": text, "replace": 0])
        case .deleteText:
            return ("ssap://com.webos.service.ime/deleteCharacters", ["count": 1])
        case .up:
            return ("ssap://com.webos.service.networkinput/getPointerInputSocket", ["button": "UP"])
        case .down:
            return ("ssap://com.webos.service.networkinput/getPointerInputSocket", ["button": "DOWN"])
        case .left:
            return ("ssap://com.webos.service.networkinput/getPointerInputSocket", ["button": "LEFT"])
        case .right:
            return ("ssap://com.webos.service.networkinput/getPointerInputSocket", ["button": "RIGHT"])
        case .select:
            return ("ssap://com.webos.service.ime/sendEnterKey", nil)
        case .back:
            return ("ssap://com.webos.service.networkinput/getPointerInputSocket", ["button": "BACK"])
        case .menu, .info, .number, .powerOn:
            return nil
        }
    }

    nonisolated public static func commandPayloadString(for command: TVCommand, requestID: String = "req_1") -> String? {
        guard let descriptor = ssapCommandDescriptor(for: command) else {
            return nil
        }

        var envelope: [String: Any] = [
            "id": requestID,
            "type": "request",
            "uri": descriptor.uri
        ]
        if let payload = descriptor.payload {
            envelope["payload"] = payload
        }

        guard let data = try? JSONSerialization.data(withJSONObject: envelope, options: []),
              let string = String(data: data, encoding: .utf8) else {
            return nil
        }
        return string
    }

    nonisolated public static func extractPointerSocketPath(from jsonText: String) -> String? {
        guard let data = jsonText.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let payload = object["payload"] as? [String: Any],
              let socketPath = payload["socketPath"] as? String else {
            return nil
        }
        let clean = socketPath.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? nil : clean
    }

    nonisolated public static func pointerButtonPayload(for command: TVCommand) -> String? {
        let keyName: String?
        switch command {
        case .up: keyName = "UP"
        case .down: keyName = "DOWN"
        case .left: keyName = "LEFT"
        case .right: keyName = "RIGHT"
        case .select: keyName = "ENTER"
        case .back: keyName = "BACK"
        case .menu: keyName = "MENU"
        case .info: keyName = "INFO"
        case .number(let digit) where (0...9).contains(digit):
            keyName = "\(digit)"
        default:
            keyName = nil
        }
        guard let keyName else { return nil }
        return "type:button\nname:\(keyName)\n\n"
    }
}
