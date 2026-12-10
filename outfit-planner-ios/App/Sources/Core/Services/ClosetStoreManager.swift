import Foundation
import Observation
import StoreKit

public struct PaywallPackage: Identifiable, Hashable, Sendable {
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

/// Native StoreKit 2 purchase manager for ClosetCraft (zero external SDK dependencies).
/// Features honest Pay-Once Lifetime (`pro_lifetime_v1`, $19.99) + optional Annual (`pro_annual_v1`, $9.99/yr),
/// strict `AppStore.sync()` + `transaction.revocationDate == nil` restore verification,
/// and deterministic fallback packages when run outside an active StoreKit session.
@MainActor
@Observable
public final class ClosetStoreManager {
    public static let shared = ClosetStoreManager()

    public var isPro: Bool = false
    public var isLoading: Bool = false
    public private(set) var hasLoadedProducts: Bool = false
    public var errorMessage: String? = nil
    public var packages: [PaywallPackage] = []

    private let defaults: UserDefaults
    private var productsByID: [String: Product] = [:]
    private var transactionListenerTask: Task<Void, Never>?
    private var uiTestOverride: Bool? = nil

    private enum Keys {
        static let cachedProStatus = "closetcraft.iap.cachedProStatus"
    }

    public var lifetimePriceDisplay: String {
        packages.first(where: \.isLifetime)?.localizedPriceString ?? "$19.99"
    }

    public var annualPriceDisplay: String {
        packages.first(where: { !$0.isLifetime })?.localizedPriceString ?? "$9.99"
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store
        self.isPro = store.bool(forKey: Keys.cachedProStatus)
        self.packages = Self.deterministicFallbackPackages()
    }

    // MARK: - Free Tier Gate Helpers

    public func canAddClothingItem(currentCount: Int) -> Bool {
        isPro || currentCount < AppConstants.freeClothingItemLimit
    }

    public func canAddOutfit(currentCount: Int) -> Bool {
        isPro || currentCount < AppConstants.freeOutfitLimit
    }

    public func remainingFreeItems(currentCount: Int) -> Int {
        max(0, AppConstants.freeClothingItemLimit - currentCount)
    }

    public func remainingFreeOutfits(currentCount: Int) -> Int {
        max(0, AppConstants.freeOutfitLimit - currentCount)
    }

    // MARK: - StoreKit 2 Lifecycle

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

    public func loadProducts(forceReload: Bool = false) async {
        startListeningForTransactions()
        if hasLoadedProducts && !forceReload && !productsByID.isEmpty {
            await refreshEntitlements()
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let storeProducts = try await Product.products(for: AppConstants.allProProductIDs)
            if !storeProducts.isEmpty {
                productsByID = Dictionary(storeProducts.map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
                packages = buildPackages(from: storeProducts, locale: L10n.activeLocale)
                hasLoadedProducts = true
            } else if !hasLoadedProducts || packages.isEmpty {
                packages = Self.deterministicFallbackPackages()
            }
        } catch {
            errorMessage = error.localizedDescription
            if !hasLoadedProducts && packages.isEmpty {
                packages = Self.deterministicFallbackPackages()
            }
        }

        await refreshEntitlements()
    }

    public func purchase(_ package: PaywallPackage) async -> Bool {
        startListeningForTransactions()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        // Reload products lazily if not yet fetched
        if productsByID[package.productID] == nil {
            if let fetched = try? await Product.products(for: AppConstants.allProProductIDs), !fetched.isEmpty {
                productsByID = Dictionary(fetched.map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
                packages = buildPackages(from: fetched, locale: L10n.activeLocale)
                hasLoadedProducts = true
            }
        }

        guard let product = productsByID[package.productID] else {
            errorMessage = L10n.tr("App Store products are currently unavailable. Please try again in a moment.")
            return false
        }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    let active = transaction.revocationDate == nil
                    await transaction.finish()
                    if active {
                        setProStatus(true)
                        return true
                    } else {
                        errorMessage = L10n.tr("This purchase was revoked and could not be activated.")
                        return false
                    }
                case .unverified:
                    errorMessage = L10n.tr("Apple could not verify this purchase transaction.")
                    return false
                }
            case .userCancelled:
                return false
            case .pending:
                errorMessage = L10n.tr("Your purchase is pending approval and will unlock automatically once approved.")
                return false
            @unknown default:
                return false
            }
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    /// Synchronizes with Apple App Store and verifies active, non-revoked Pro entitlements.
    public func restorePurchases() async -> Bool {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            try await AppStore.sync()
        } catch {
            errorMessage = error.localizedDescription
        }

        let unlocked = await refreshEntitlements()
        if !unlocked && errorMessage == nil {
            errorMessage = L10n.tr("No previous Pro purchases were found for this Apple Account.")
        }
        return unlocked
    }

    @discardableResult
    public func refreshEntitlements() async -> Bool {
        if let override = uiTestOverride {
            setProStatus(override)
            return override
        }

        var hasActiveEntitlement = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            guard AppConstants.allProProductIDs.contains(transaction.productID) else { continue }
            guard transaction.revocationDate == nil else { continue }
            if let expirationDate = transaction.expirationDate, expirationDate < Date() {
                continue
            }
            hasActiveEntitlement = true
            break
        }

        setProStatus(hasActiveEntitlement)
        return hasActiveEntitlement
    }

    /// Rebuilds localized package titles/subtitles immediately after in-app language changes.
    public func refreshLocalizedCopy(locale: Locale = L10n.activeLocale) {
        if !productsByID.isEmpty {
            packages = buildPackages(from: Array(productsByID.values), locale: locale)
        } else {
            packages = Self.deterministicFallbackPackages(locale: locale)
        }
    }

    public func applyUITestProOverride(_ enabled: Bool) {
        uiTestOverride = enabled
        setProStatus(enabled)
    }

    // MARK: - Helpers

    private func setProStatus(_ unlocked: Bool) {
        isPro = unlocked
        defaults.set(unlocked, forKey: Keys.cachedProStatus)
    }

    private func buildPackages(from products: [Product], locale: Locale = L10n.activeLocale) -> [PaywallPackage] {
        var mapped: [PaywallPackage] = []
        for product in products {
            let isLifetime = product.id == AppConstants.lifetimeProductID
            mapped.append(
                PaywallPackage(
                    id: product.id,
                    productID: product.id,
                    isLifetime: isLifetime,
                    localizedTitle: isLifetime
                        ? L10n.tr("Lifetime Pro", locale: locale)
                        : L10n.tr("Annual Pro", locale: locale),
                    localizedPriceString: product.displayPrice,
                    localizedSubtitle: isLifetime
                        ? L10n.tr("Pay once · Own forever · Family Sharing included", locale: locale)
                        : L10n.tr("1 Year · Auto-renewable · Cancel anytime", locale: locale),
                    badgeText: isLifetime ? L10n.tr("Best Value · Pay Once", locale: locale) : nil
                )
            )
        }
        mapped.sort { $0.isLifetime && !$1.isLifetime }
        return mapped
    }

    public static func deterministicFallbackPackages(locale: Locale = L10n.activeLocale) -> [PaywallPackage] {
        [
            PaywallPackage(
                id: AppConstants.lifetimeProductID,
                productID: AppConstants.lifetimeProductID,
                isLifetime: true,
                localizedTitle: L10n.tr("Lifetime Pro", locale: locale),
                localizedPriceString: "$19.99",
                localizedSubtitle: L10n.tr("Pay once · Own forever · Family Sharing included", locale: locale),
                badgeText: L10n.tr("Best Value · Pay Once", locale: locale)
            ),
            PaywallPackage(
                id: AppConstants.annualProductID,
                productID: AppConstants.annualProductID,
                isLifetime: false,
                localizedTitle: L10n.tr("Annual Pro", locale: locale),
                localizedPriceString: "$9.99",
                localizedSubtitle: L10n.tr("1 Year · Auto-renewable · Cancel anytime", locale: locale),
                badgeText: nil
            )
        ]
    }
}
