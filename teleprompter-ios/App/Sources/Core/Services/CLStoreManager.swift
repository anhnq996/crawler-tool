import Foundation
import Observation
import StoreKit

public struct CLPaywallPackage: Identifiable, Hashable, Sendable {
    public let id: String
    public let productID: String
    public let isLifetime: Bool
    public let localizedTitle: String
    public let localizedPriceString: String
    public let localizedSubtitle: String
    public let badgeText: String?

    public init(
        id: String,
        productID: String,
        isLifetime: Bool,
        localizedTitle: String,
        localizedPriceString: String,
        localizedSubtitle: String,
        badgeText: String? = nil
    ) {
        self.id = id
        self.productID = productID
        self.isLifetime = isLifetime
        self.localizedTitle = localizedTitle
        self.localizedPriceString = localizedPriceString
        self.localizedSubtitle = localizedSubtitle
        self.badgeText = badgeText
    }
}

/// Native StoreKit 2 purchase & entitlement manager — zero external SPM dependencies.
/// Verifies `Transaction.currentEntitlements` at launch and via `AppStore.sync()` restore
/// so Lifetime unlocks are never forgotten across app updates.
@MainActor
@Observable
public final class CLStoreManager {
    public static let shared = CLStoreManager()

    public var isPro: Bool = false
    public var isLoading: Bool = false
    public var hasLoadedStoreProducts: Bool = false
    public var errorMessage: String? = nil
    public var packages: [CLPaywallPackage] = []

    private let defaults: UserDefaults
    private var productsByID: [String: Product] = [:]
    private var transactionListenerTask: Task<Void, Never>?
    private var uiTestOverrideEnabled = false

    private enum Keys {
        static let cachedProStatus = "cuelens.iap.cachedProStatus"
    }

    public func canCreateScript(currentNonDemoCount: Int) -> Bool {
        isPro || currentNonDemoCount < AppConstants.freeScriptLimit
    }

    public func canUseVoiceSync() -> Bool {
        isPro
    }

    public func canRecord4K() -> Bool {
        isPro
    }

    public func canUseMirrorMode() -> Bool {
        isPro
    }

    public func canUseBluetoothRemote() -> Bool {
        isPro
    }

    public func canUseWidgets() -> Bool {
        isPro
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store
        self.isPro = store.bool(forKey: Keys.cachedProStatus)
        self.packages = Self.deterministicFallbackPackages()
    }

    public func startListeningForTransactions() {
        guard transactionListenerTask == nil else { return }
        transactionListenerTask = Task { [weak self] in
            for await verificationResult in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = verificationResult {
                    await transaction.finish()
                    await self.refreshEntitlements()
                }
            }
        }
    }

    public func loadProducts() async {
        startListeningForTransactions()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let activeLocale = L10n.activeLocale
        do {
            let storeProducts = try await Product.products(for: AppConstants.allProductIDs)
            if !storeProducts.isEmpty {
                var mapped: [CLPaywallPackage] = []
                productsByID = [:]

                for product in storeProducts {
                    productsByID[product.id] = product
                    let isLifetime = product.id == AppConstants.lifetimeProductID
                    mapped.append(
                        CLPaywallPackage(
                            id: product.id,
                            productID: product.id,
                            isLifetime: isLifetime,
                            localizedTitle: isLifetime
                                ? L10n.tr("Lifetime Pro", locale: activeLocale)
                                : L10n.tr("Annual Pro", locale: activeLocale),
                            localizedPriceString: product.displayPrice,
                            localizedSubtitle: isLifetime
                                ? L10n.tr("One-time purchase · Keep forever · Family Sharing", locale: activeLocale)
                                : L10n.tr("1 Year · Auto-renewable · Cancel anytime", locale: activeLocale),
                            badgeText: isLifetime ? L10n.tr("Best Value · Pay Once", locale: activeLocale) : nil
                        )
                    )
                }

                mapped.sort { $0.isLifetime && !$1.isLifetime }
                packages = mapped
                hasLoadedStoreProducts = true
            } else if packages.isEmpty {
                packages = Self.deterministicFallbackPackages(locale: activeLocale)
            }
        } catch {
            errorMessage = error.localizedDescription
            if packages.isEmpty {
                packages = Self.deterministicFallbackPackages(locale: activeLocale)
            }
        }

        await refreshEntitlements()
    }

    public func purchase(_ package: CLPaywallPackage) async -> Bool {
        startListeningForTransactions()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        if productsByID[package.productID] == nil {
            if let loaded = try? await Product.products(for: AppConstants.allProductIDs) {
                for product in loaded {
                    productsByID[product.id] = product
                }
            }
        }

        guard let product = productsByID[package.productID] else {
            errorMessage = L10n.tr("Selected plan is temporarily unavailable. Please check your connection and try again.")
            return false
        }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    guard transaction.revocationDate == nil else {
                        await transaction.finish()
                        errorMessage = L10n.tr("This purchase is no longer active.")
                        await refreshEntitlements()
                        return false
                    }
                    await transaction.finish()
                    setProStatus(true)
                    return true
                case .unverified:
                    errorMessage = L10n.tr("Purchase could not be verified by the App Store.")
                    return false
                }
            case .userCancelled:
                return false
            case .pending:
                errorMessage = L10n.tr("Purchase is pending approval.")
                return false
            @unknown default:
                return false
            }
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    public func restorePurchases() async -> Bool {
        startListeningForTransactions()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            try await AppStore.sync()
        } catch {
            errorMessage = error.localizedDescription
        }

        await refreshEntitlements()
        return isPro
    }

    public func refreshEntitlements() async {
        if uiTestOverrideEnabled {
            setProStatus(true)
            return
        }

        var hasActiveEntitlement = false
        for await verificationResult in Transaction.currentEntitlements {
            if case .verified(let transaction) = verificationResult,
               transaction.revocationDate == nil,
               AppConstants.allProductIDs.contains(transaction.productID) {
                if let expirationDate = transaction.expirationDate, expirationDate < Date() {
                    continue
                }
                hasActiveEntitlement = true
                break
            }
        }

        setProStatus(hasActiveEntitlement)
    }

    public func applyUITestProOverride(_ enabled: Bool) {
        uiTestOverrideEnabled = enabled
        setProStatus(enabled)
    }

    public func refreshLocalizedCopy(locale: Locale = L10n.activeLocale) {
        if packages.isEmpty {
            packages = Self.deterministicFallbackPackages(locale: locale)
            return
        }
        packages = packages.map { pkg in
            CLPaywallPackage(
                id: pkg.id,
                productID: pkg.productID,
                isLifetime: pkg.isLifetime,
                localizedTitle: pkg.isLifetime
                    ? L10n.tr("Lifetime Pro", locale: locale)
                    : L10n.tr("Annual Pro", locale: locale),
                localizedPriceString: pkg.localizedPriceString,
                localizedSubtitle: pkg.isLifetime
                    ? L10n.tr("One-time purchase · Keep forever · Family Sharing", locale: locale)
                    : L10n.tr("1 Year · Auto-renewable · Cancel anytime", locale: locale),
                badgeText: pkg.isLifetime ? L10n.tr("Best Value · Pay Once", locale: locale) : nil
            )
        }
    }

    public static func deterministicFallbackPackages(locale: Locale = L10n.activeLocale) -> [CLPaywallPackage] {
        [
            CLPaywallPackage(
                id: AppConstants.lifetimeProductID,
                productID: AppConstants.lifetimeProductID,
                isLifetime: true,
                localizedTitle: L10n.tr("Lifetime Pro", locale: locale),
                localizedPriceString: "$14.99",
                localizedSubtitle: L10n.tr("One-time purchase · Keep forever · Family Sharing", locale: locale),
                badgeText: L10n.tr("Best Value · Pay Once", locale: locale)
            ),
            CLPaywallPackage(
                id: AppConstants.annualProductID,
                productID: AppConstants.annualProductID,
                isLifetime: false,
                localizedTitle: L10n.tr("Annual Pro", locale: locale),
                localizedPriceString: "$6.99",
                localizedSubtitle: L10n.tr("1 Year · Auto-renewable · Cancel anytime", locale: locale),
                badgeText: nil
            )
        ]
    }

    private func setProStatus(_ enabled: Bool) {
        isPro = enabled
        defaults.set(enabled, forKey: Keys.cachedProStatus)
    }
}
