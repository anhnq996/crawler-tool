import Foundation

public enum TVDriverError: LocalizedError, Sendable {
    case invalidHost
    case notConnected
    case unsupportedCommand(TVCommand, TVBrand)
    case connectionFailed(String)
    case encodingFailed

    public var errorDescription: String? {
        switch self {
        case .invalidHost:
            return L10n.tr("Invalid TV IP address or local hostname.")
        case .notConnected:
            return L10n.tr("Connect to a TV before sending commands.")
        case .unsupportedCommand(let command, let brand):
            return L10n.tr("%@ is not supported on %@.", command.localizedTitle, brand.displayName)
        case .connectionFailed(let detail):
            return detail
        case .encodingFailed:
            return L10n.tr("Failed to encode TV command payload.")
        }
    }
}

@MainActor
public protocol TVProtocolDriver: AnyObject {
    var brand: TVBrand { get }
    var stateHandler: ((TVConnectionState) -> Void)? { get set }
    var tokenHandler: ((String) -> Void)? { get set }

    func connect(
        ipAddress: String,
        port: Int,
        pairingToken: String
    ) async throws

    func disconnect()
    func send(_ command: TVCommand) async throws
}
