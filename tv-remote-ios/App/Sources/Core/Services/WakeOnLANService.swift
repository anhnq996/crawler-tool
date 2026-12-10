import Foundation
import Network

public enum WakeOnLANError: LocalizedError, Equatable, Sendable {
    case invalidMACAddress
    case sendFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidMACAddress:
            return L10n.tr("Enter a valid MAC address (e.g. AA:BB:CC:DD:EE:FF).")
        case .sendFailed(let reason):
            return reason
        }
    }
}

public enum WakeOnLANService {
    /// Parses `AA:BB:CC:DD:EE:FF`, `AA-BB-CC-DD-EE-FF`, or `AABBCCDDEEFF` into 6 raw bytes.
    public static func parseMACBytes(_ macAddress: String) -> [UInt8]? {
        let stripped = macAddress
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: ".", with: "")

        guard stripped.count == 12 else { return nil }

        var bytes: [UInt8] = []
        bytes.reserveCapacity(6)
        var index = stripped.startIndex
        for _ in 0..<6 {
            let nextIndex = stripped.index(index, offsetBy: 2)
            let hexPair = String(stripped[index..<nextIndex])
            guard let byte = UInt8(hexPair, radix: 16) else {
                return nil
            }
            bytes.append(byte)
            index = nextIndex
        }
        return bytes
    }

    public static func formatMACAddress(_ raw: String) -> String? {
        guard let bytes = parseMACBytes(raw) else { return nil }
        return bytes.map { String(format: "%02X", $0) }.joined(separator: ":")
    }

    public static func isValidMACAddress(_ raw: String) -> Bool {
        parseMACBytes(raw) != nil
    }

    /// Builds the standard 102-byte Wake-on-LAN magic packet (`6× 0xFF` + `16× MAC`).
    public static func buildMagicPacket(macAddress: String) throws -> Data {
        guard let macBytes = parseMACBytes(macAddress) else {
            throw WakeOnLANError.invalidMACAddress
        }
        var packet = Data(repeating: 0xFF, count: 6)
        for _ in 0..<16 {
            packet.append(contentsOf: macBytes)
        }
        return packet
    }

    /// Computes a subnet broadcast IP (e.g. `192.168.1.42` -> `192.168.1.255`) or falls back to `255.255.255.255`.
    public static func subnetBroadcastAddress(for ipAddress: String) -> String {
        guard let octets = LANHostValidator.parseIPv4Octets(ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return AppConstants.wolBroadcastHost
        }
        return "\(octets[0]).\(octets[1]).\(octets[2]).255"
    }

    public static func sendMagicPacket(
        macAddress: String,
        targetIPAddress: String? = nil,
        port: UInt16 = AppConstants.wolDefaultPort
    ) async throws {
        let packet = try buildMagicPacket(macAddress: macAddress)

        var hosts = [AppConstants.wolBroadcastHost]
        if let ip = targetIPAddress, !ip.isEmpty {
            let subnetBroadcast = subnetBroadcastAddress(for: ip)
            if subnetBroadcast != AppConstants.wolBroadcastHost {
                hosts.insert(subnetBroadcast, at: 0)
            }
        }

        var sentAtLeastOnce = false
        var lastError: Error?
        for host in hosts {
            do {
                try await sendUDP(packet: packet, host: host, port: port)
                sentAtLeastOnce = true
            } catch {
                lastError = error
            }
        }
        if !sentAtLeastOnce, let lastError {
            throw lastError
        }
    }

    private static func sendUDP(packet: Data, host: String, port: UInt16) async throws {
        let queue = DispatchQueue(label: "com.helpfulbench.tvremote.wol.\(UUID().uuidString)")
        let endpointPort = NWEndpoint.Port(rawValue: port) ?? .any
        let connection = NWConnection(host: NWEndpoint.Host(host), port: endpointPort, using: .udp)

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            var finished = false
            let timeoutWork = DispatchWorkItem {
                guard !finished else { return }
                finished = true
                connection.cancel()
                continuation.resume(throwing: WakeOnLANError.sendFailed(L10n.tr("Wake-on-LAN packet timed out.")))
            }
            queue.asyncAfter(deadline: .now() + 2.5, execute: timeoutWork)

            connection.stateUpdateHandler = { state in
                guard !finished else { return }
                switch state {
                case .ready:
                    connection.send(content: packet, completion: .contentProcessed { error in
                        guard !finished else { return }
                        finished = true
                        timeoutWork.cancel()
                        connection.cancel()
                        if let error {
                            continuation.resume(throwing: WakeOnLANError.sendFailed(error.localizedDescription))
                        } else {
                            continuation.resume()
                        }
                    })
                case .failed(let error):
                    finished = true
                    timeoutWork.cancel()
                    connection.cancel()
                    continuation.resume(throwing: WakeOnLANError.sendFailed(error.localizedDescription))
                case .cancelled:
                    finished = true
                    timeoutWork.cancel()
                    continuation.resume(throwing: WakeOnLANError.sendFailed(L10n.tr("Connection cancelled.")))
                default:
                    break
                }
            }
            connection.start(queue: queue)
        }
    }
}
