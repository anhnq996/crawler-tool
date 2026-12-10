import Foundation
import SwiftData

@Model
public final class TVMacro {
    public var id: UUID = UUID()
    public var name: String = ""
    public var symbolName: String = "sparkles"
    public var accentHex: String = "#6366F1"
    public var deviceID: UUID? = nil
    public var stepsJSON: String = "[]"
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    public init(
        id: UUID = UUID(),
        name: String,
        symbolName: String = "sparkles",
        accentHex: String = "#6366F1",
        deviceID: UUID? = nil,
        steps: [TVMacroStep] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = Self.sanitizeName(name)
        let cleanSymbol = symbolName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.symbolName = cleanSymbol.isEmpty ? "sparkles" : cleanSymbol
        let cleanHex = accentHex.trimmingCharacters(in: .whitespacesAndNewlines)
        self.accentHex = cleanHex.isEmpty ? "#6366F1" : cleanHex
        self.deviceID = deviceID
        self.stepsJSON = Self.encodeSteps(steps)
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var steps: [TVMacroStep] {
        get { Self.decodeSteps(stepsJSON) }
        set {
            stepsJSON = Self.encodeSteps(newValue)
            updatedAt = Date()
        }
    }

    public var estimatedDurationSeconds: Double {
        let totalMs = steps.reduce(0) { $0 + max(0, $1.delayMilliseconds) }
        return Double(totalMs) / 1000.0
    }

    public static func sanitizeName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "TV Macro" : trimmed
    }

    public static func encodeSteps(_ steps: [TVMacroStep]) -> String {
        guard let data = try? JSONEncoder().encode(steps),
              let string = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return string
    }

    public static func decodeSteps(_ json: String) -> [TVMacroStep] {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([TVMacroStep].self, from: data) else {
            return []
        }
        return decoded
    }
}
