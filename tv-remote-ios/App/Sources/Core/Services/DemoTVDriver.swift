import Foundation
import Observation

@MainActor
@Observable
public final class DemoTVState {
    public var isPoweredOn: Bool = true
    public var volume: Int = 24
    public var isMuted: Bool = false
    public var channel: Int = 12
    public var activeInput: String = "HDMI 1"
    public var activeApp: TVStreamingApp? = nil
    public var lastTypedText: String = ""
    public var lastActionLabel: String = ""
    public var eventLog: [String] = []

    public init() {}

    public func apply(_ command: TVCommand) {
        switch command {
        case .power:
            isPoweredOn.toggle()
        case .powerOn:
            isPoweredOn = true
        case .powerOff:
            isPoweredOn = false
        case .volumeUp:
            isPoweredOn = true
            isMuted = false
            volume = min(100, volume + 2)
        case .volumeDown:
            isPoweredOn = true
            isMuted = false
            volume = max(0, volume - 2)
        case .mute:
            isPoweredOn = true
            isMuted.toggle()
        case .channelUp:
            isPoweredOn = true
            activeApp = nil
            channel = min(999, channel + 1)
        case .channelDown:
            isPoweredOn = true
            activeApp = nil
            channel = max(1, channel - 1)
        case .home:
            isPoweredOn = true
            activeApp = nil
        case .source:
            isPoweredOn = true
            let inputs = ["HDMI 1", "HDMI 2", "Apple TV", "TV"]
            if let idx = inputs.firstIndex(of: activeInput) {
                activeInput = inputs[(idx + 1) % inputs.count]
            } else {
                activeInput = "HDMI 1"
            }
        case .number(let digit):
            isPoweredOn = true
            activeApp = nil
            channel = max(1, min(999, (channel % 10) * 10 + max(0, min(9, digit))))
        case .launchApp(let app):
            isPoweredOn = true
            activeApp = app
        case .sendText(let text):
            isPoweredOn = true
            lastTypedText = text
        case .deleteText:
            isPoweredOn = true
            if !lastTypedText.isEmpty {
                lastTypedText.removeLast()
            }
        default:
            isPoweredOn = true
        }

        let label = command.localizedTitle
        lastActionLabel = label
        eventLog.insert(label, at: 0)
        if eventLog.count > 12 {
            eventLog = Array(eventLog.prefix(12))
        }
    }

    public func reset() {
        isPoweredOn = true
        volume = 24
        isMuted = false
        channel = 12
        activeInput = "HDMI 1"
        activeApp = nil
        lastTypedText = ""
        lastActionLabel = ""
        eventLog = []
    }
}

@MainActor
public final class DemoTVDriver: TVProtocolDriver {
    public let brand: TVBrand = .demoTV
    public var stateHandler: ((TVConnectionState) -> Void)?
    public var tokenHandler: ((String) -> Void)?

    public let demoState: DemoTVState
    private var isConnected = false

    public init(demoState: DemoTVState) {
        self.demoState = demoState
    }

    public func connect(
        ipAddress: String,
        port: Int,
        pairingToken: String
    ) async throws {
        stateHandler?(.connecting)
        try? await Task.sleep(for: .milliseconds(160))
        isConnected = true
        stateHandler?(.connected)
    }

    public func disconnect() {
        isConnected = false
        stateHandler?(.disconnected)
    }

    public func send(_ command: TVCommand) async throws {
        guard isConnected else {
            throw TVDriverError.notConnected
        }
        demoState.apply(command)
    }
}
