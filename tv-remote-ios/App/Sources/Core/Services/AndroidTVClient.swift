import Foundation
import Network

@MainActor
public final class AndroidTVClient: TVProtocolDriver {
    public let brand: TVBrand = .androidTV
    public var stateHandler: ((TVConnectionState) -> Void)?
    public var tokenHandler: ((String) -> Void)?

    private var connection: NWConnection?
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

        let targetPort = NWEndpoint.Port(integerLiteral: UInt16(max(1, min(65_535, port > 0 ? port : 6466))))
        stateHandler?(.connecting)

        let queue = DispatchQueue(label: "com.helpfulbench.tvremote.androidtv.\(UUID().uuidString)")
        let nwConnection = NWConnection(host: NWEndpoint.Host(cleanIP), port: targetPort, using: .tcp)
        self.connection = nwConnection

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            var resumed = false
            let timeoutItem = DispatchWorkItem {
                guard !resumed else { return }
                resumed = true
                nwConnection.cancel()
                continuation.resume(throwing: TVDriverError.connectionFailed(L10n.tr("Connection timed out.")))
            }
            queue.asyncAfter(deadline: .now() + 4.0, execute: timeoutItem)

            nwConnection.stateUpdateHandler = { state in
                guard !resumed else { return }
                switch state {
                case .ready:
                    resumed = true
                    timeoutItem.cancel()
                    continuation.resume()
                case .failed(let error):
                    resumed = true
                    timeoutItem.cancel()
                    continuation.resume(throwing: TVDriverError.connectionFailed(error.localizedDescription))
                case .cancelled:
                    resumed = true
                    timeoutItem.cancel()
                    continuation.resume(throwing: TVDriverError.connectionFailed(L10n.tr("Connection cancelled.")))
                default:
                    break
                }
            }
            nwConnection.start(queue: queue)
        }

        isConnected = true
        stateHandler?(.connected)
    }

    public func disconnect() {
        connection?.cancel()
        connection = nil
        isConnected = false
        stateHandler?(.disconnected)
    }

    public func send(_ command: TVCommand) async throws {
        guard isConnected else {
            throw TVDriverError.notConnected
        }
        if case .powerOn = command {
            return
        }
        // Full Android TV Remote v2 requires mutual TLS certificate pairing.
        // We surface an honest explanatory error rather than silently pretending keys succeeded.
        throw TVDriverError.unsupportedCommand(command, .androidTV)
    }
}
