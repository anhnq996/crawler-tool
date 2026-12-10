import Foundation
import SwiftData

@Model
public final class FailedAccessAttempt {
    public var id: UUID = UUID()
    public var timestamp: Date = Date()
    public var eventKindRaw: String = VaultSecurityEventKind.failedPin.rawValue
    public var enteredDigitCount: Int = 0
    public var maskedDetail: String = ""
    public var vaultScopeRaw: String = VaultScope.primary.rawValue

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        eventKind: VaultSecurityEventKind = .failedPin,
        enteredDigitCount: Int = 0,
        maskedDetail: String = "",
        vaultScope: VaultScope = .primary
    ) {
        self.id = id
        self.timestamp = timestamp
        self.eventKindRaw = eventKind.rawValue
        self.enteredDigitCount = max(0, enteredDigitCount)
        self.maskedDetail = maskedDetail
        self.vaultScopeRaw = vaultScope.rawValue
    }

    public var eventKind: VaultSecurityEventKind {
        get { VaultSecurityEventKind(rawValue: eventKindRaw) ?? .failedPin }
        set { eventKindRaw = newValue.rawValue }
    }

    public var vaultScope: VaultScope {
        get { VaultScope(rawValue: vaultScopeRaw) ?? .primary }
        set { vaultScopeRaw = newValue.rawValue }
    }
}
