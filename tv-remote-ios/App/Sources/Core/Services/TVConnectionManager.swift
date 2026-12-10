import Foundation
import Observation
import SwiftData

@MainActor
@Observable
public final class TVConnectionManager {
    public static let shared = TVConnectionManager()

    public var activeDeviceID: UUID? = nil
    public var activeDeviceName: String = ""
    public var activeBrand: TVBrand = .demoTV
    public var activeIPAddress: String = ""
    public var activeMACAddress: String = ""
    public var connectionState: TVConnectionState = .disconnected
    public var lastErrorMessage: String? = nil
    public var isRunningMacro: Bool = false

    public let demoState = DemoTVState()

    private var activeDriver: TVProtocolDriver?
    private var macroTask: Task<Void, Never>?

    public init() {}

    public func connect(to device: TVDevice, modelContext: ModelContext? = nil) async {
        macroTask?.cancel()
        activeDriver?.stateHandler = nil
        activeDriver?.tokenHandler = nil
        activeDriver?.disconnect()
        activeDriver = nil
        lastErrorMessage = nil

        activeDeviceID = device.id
        activeDeviceName = device.name
        activeBrand = device.brand
        activeIPAddress = device.ipAddress
        activeMACAddress = device.macAddress
        connectionState = .connecting

        let driver: TVProtocolDriver
        switch device.brand {
        case .samsungTizen:
            driver = SamsungTizenClient()
        case .lgWebOS:
            driver = LGWebOSClient()
        case .roku:
            driver = RokuECPClient()
        case .androidTV:
            driver = AndroidTVClient()
        case .appleTV:
            activeDriver = nil
            connectionState = .failed(L10n.tr(TVBrand.appleTV.pairingInstructionsKey))
            lastErrorMessage = L10n.tr(TVBrand.appleTV.pairingInstructionsKey)
            return
        case .demoTV:
            driver = DemoTVDriver(demoState: demoState)
        }

        driver.stateHandler = { [weak self, weak driver] newState in
            Task { @MainActor [weak self, weak driver] in
                guard let self, let driver, self.activeDriver === driver else { return }
                self.connectionState = newState
            }
        }

        let deviceID = device.id
        driver.tokenHandler = { [weak self, weak driver] newToken in
            Task { @MainActor [weak self, weak driver] in
                guard let self,
                      let driver,
                      self.activeDriver === driver,
                      self.activeDeviceID == deviceID,
                      let modelContext else { return }
                let descriptor = FetchDescriptor<TVDevice>(
                    predicate: #Predicate { $0.id == deviceID }
                )
                if let persisted = try? modelContext.fetch(descriptor).first {
                    persisted.pairingToken = newToken
                    persisted.updatedAt = Date()
                    try? modelContext.save()
                }
            }
        }

        activeDriver = driver

        do {
            try await driver.connect(
                ipAddress: device.ipAddress,
                port: device.port,
                pairingToken: device.pairingToken
            )
            device.lastConnectedAt = Date()
            device.updatedAt = Date()
            try? modelContext?.save()
        } catch {
            lastErrorMessage = error.localizedDescription
            connectionState = .failed(error.localizedDescription)
        }
    }

    public func syncActiveDeviceMetadata(_ device: TVDevice) {
        activeDeviceID = device.id
        activeDeviceName = device.name
        activeBrand = device.brand
        activeIPAddress = device.ipAddress
        activeMACAddress = device.macAddress
    }

    public func disconnect() {
        macroTask?.cancel()
        activeDriver?.stateHandler = nil
        activeDriver?.tokenHandler = nil
        activeDriver?.disconnect()
        activeDriver = nil
        connectionState = .disconnected
        lastErrorMessage = nil
    }

    @discardableResult
    public func send(_ command: TVCommand) async -> Bool {
        lastErrorMessage = nil

        if case .powerOn = command {
            return await sendWakeOnLANOrPowerOn()
        }

        guard let driver = activeDriver else {
            lastErrorMessage = TVDriverError.notConnected.localizedDescription
            return false
        }

        do {
            try await driver.send(command)
            return true
        } catch {
            lastErrorMessage = error.localizedDescription
            return false
        }
    }

    @discardableResult
    public func sendWakeOnLANOrPowerOn() async -> Bool {
        if activeBrand == .demoTV {
            return await sendDirectToDriver(.powerOn)
        }

        if activeBrand == .roku {
            return await sendDirectToDriver(.powerOn)
        }

        if WakeOnLANService.isValidMACAddress(activeMACAddress) {
            do {
                try await WakeOnLANService.sendMagicPacket(
                    macAddress: activeMACAddress,
                    targetIPAddress: activeIPAddress
                )
                return true
            } catch {
                lastErrorMessage = error.localizedDescription
                return false
            }
        }

        lastErrorMessage = L10n.tr("Add your TV's MAC address in Device Settings to use Wake-on-LAN.")
        return false
    }

    private func sendDirectToDriver(_ command: TVCommand) async -> Bool {
        guard let driver = activeDriver else {
            lastErrorMessage = TVDriverError.notConnected.localizedDescription
            return false
        }
        do {
            try await driver.send(command)
            return true
        } catch {
            lastErrorMessage = error.localizedDescription
            return false
        }
    }

    public func runMacro(_ macro: TVMacro) {
        macroTask?.cancel()
        let steps = macro.steps
        guard !steps.isEmpty else { return }

        isRunningMacro = true
        macroTask = Task { [weak self] in
            defer { self?.isRunningMacro = false }
            for step in steps {
                if Task.isCancelled { return }
                _ = await self?.send(step.command)
                if step.delayMilliseconds > 0 {
                    try? await Task.sleep(for: .milliseconds(step.delayMilliseconds))
                }
            }
        }
    }
}
