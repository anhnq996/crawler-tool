import Foundation

public struct ServiceTemplate: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let name: String
    public let aliases: [String]
    public let category: ServiceCategory
    public let regions: [String]
    public let defaultCycle: BillingCycle
    public let defaultPlatform: BillingPlatform
    public let defaultCurrency: String?
    public let manageURLString: String?
    public let cancelStepKeys: [String]
    public let iconSymbol: String
    public let brandColorHex: String
    public let lastVerified: String

    public init(
        id: String,
        name: String,
        aliases: [String] = [],
        category: ServiceCategory,
        regions: [String] = ["GLOBAL"],
        defaultCycle: BillingCycle = .monthly,
        defaultPlatform: BillingPlatform = .directWeb,
        defaultCurrency: String? = nil,
        manageURLString: String? = nil,
        cancelStepKeys: [String] = [],
        iconSymbol: String,
        brandColorHex: String,
        lastVerified: String = "2026-12-09"
    ) {
        self.id = id
        self.name = name
        self.aliases = aliases
        self.category = category
        self.regions = regions
        self.defaultCycle = defaultCycle
        self.defaultPlatform = defaultPlatform
        self.defaultCurrency = defaultCurrency
        self.manageURLString = manageURLString
        self.cancelStepKeys = cancelStepKeys
        self.iconSymbol = iconSymbol
        self.brandColorHex = brandColorHex
        self.lastVerified = lastVerified
    }

    public var monogram: String {
        SubscriptionItem.makeMonogram(from: name)
    }

    public var manageURL: URL? {
        guard let manageURLString else { return nil }
        return URL(string: manageURLString)
    }

    public var localizedCancelSteps: [String] {
        cancelStepKeys.map { L10n.tr($0) }
    }
}
