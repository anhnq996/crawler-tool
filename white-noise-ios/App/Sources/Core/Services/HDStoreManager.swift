import Foundation
import Observation
import os
import StoreKit

public struct HDPaywallPackage: Identifiable, Hashable, Sendable {
    public let id: String
    public let productID: String
    public let isLifetime: Bool
    public let hasFreeTrial: Bool
    public let localizedTitle: String
    public let localizedPriceString: String
    public let localizedSubtitle: String
    public let badgeText: String?

    public init(
        id: String,
        productID: String,
        isLifetime: Bool,
        hasFreeTrial: Bool = false,
        localizedTitle: String,
        localizedPriceString: String,
        localizedSubtitle: String,
        badgeText: String? = nil
    ) {
        self.id = id
        self.productID = productID
        self.isLifetime = isLifetime
        self.hasFreeTrial = hasFreeTrial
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
public final class HDStoreManager {
    public static let shared = HDStoreManager()

    public var isPro: Bool = false
    public var isLoading: Bool = false
    public private(set) var hasLoadedStoreProducts: Bool = false
    public var errorMessage: String? = nil
    public var packages: [HDPaywallPackage] = []

    private let defaults: UserDefaults
    private var productsByID: [String: Product] = [:]
    private let transactionListenerLock = OSAllocatedUnfairLock<Task<Void, Never>?>(initialState: nil)
    private var uiTestOverrideState: Bool? = nil

    deinit {
        transactionListenerLock.withLock { task in
            task?.cancel()
            task = nil
        }
    }

    private enum Keys {
        static let cachedProStatus = "stillhum.iap.cachedProStatus"
    }

    public var maxActiveLayers: Int {
        isPro ? AppConstants.proMaxActiveLayers : AppConstants.freeMaxActiveLayers
    }

    public var lifetimePriceDisplay: String {
        packages.first(where: \.isLifetime)?.localizedPriceString ?? AppConstants.defaultLifetimePriceDisplay
    }

    public var annualPriceDisplay: String {
        packages.first(where: { !$0.isLifetime })?.localizedPriceString ?? AppConstants.defaultAnnualPriceDisplay
    }

    public var hasEligibleAnnualFreeTrial: Bool {
        packages.first(where: { !$0.isLifetime })?.hasFreeTrial ?? true
    }

    public func canUseSound(_ soundType: ProceduralSoundType) -> Bool {
        isPro || !soundType.isProOnly
    }

    public func canAddLayer(currentActiveCount: Int) -> Bool {
        currentActiveCount < maxActiveLayers
    }

    public func canUseToneEQ() -> Bool {
        isPro
    }

    public func canUsePreset(
        category: PresetCategory,
        layerCount: Int,
        isProOnly: Bool,
        sounds: [ProceduralSoundType] = []
    ) -> Bool {
        if isPro { return true }
        if isProOnly || category.isProCategory { return false }
        if sounds.contains(where: \.isProOnly) { return false }
        return layerCount <= AppConstants.freeMaxActiveLayers
    }

    public func canSaveCustomMix(currentCustomCount: Int = 0) -> Bool {
        isPro
    }

    public func canExportBackup() -> Bool {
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
        let alreadyListening = transactionListenerLock.withLock { $0 != nil }
        guard !alreadyListening else { return }
        let task = Task { [weak self] in
            for await verificationResult in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = verificationResult {
                    await transaction.finish()
                    await self.refreshEntitlements()
                }
            }
        }
        transactionListenerLock.withLock { $0 = task }
    }

    public func loadProducts() async {
        startListeningForTransactions()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let storeProducts = try await Product.products(for: AppConstants.allProductIDs)
            if !storeProducts.isEmpty {
                var mapped: [HDPaywallPackage] = []
                productsByID = [:]
                let locale = L10n.activeLocale

                for product in storeProducts {
                    productsByID[product.id] = product
                    let isLifetime = product.id == AppConstants.lifetimeProductID
                    var hasFreeTrial = false
                    if !isLifetime,
                       let subscription = product.subscription,
                       let introOffer = subscription.introductoryOffer,
                       introOffer.paymentMode == .freeTrial {
                        hasFreeTrial = await subscription.isEligibleForIntroOffer
                    }

                    mapped.append(
                        Self.makePackage(
                            productID: product.id,
                            isLifetime: isLifetime,
                            hasFreeTrial: hasFreeTrial,
                            priceString: product.displayPrice,
                            locale: locale
                        )
                    )
                }

                // Default Annual Pro (7-Day Free Trial) first, followed by Lifetime Pro
                mapped.sort { !$0.isLifetime && $1.isLifetime }
                packages = mapped
                hasLoadedStoreProducts = true
            } else if packages.isEmpty {
                packages = Self.deterministicFallbackPackages()
            }
        } catch {
            errorMessage = error.localizedDescription
            if packages.isEmpty {
                packages = Self.deterministicFallbackPackages()
            }
        }

        await refreshEntitlements()
    }

    public func purchase(_ package: HDPaywallPackage) async -> Bool {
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
                    if let expirationDate = transaction.expirationDate, expirationDate < Date() {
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
        if isPro {
            errorMessage = nil
        }
        return isPro
    }

    public func refreshEntitlements() async {
        if let override = uiTestOverrideState {
            setProStatus(override)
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
        uiTestOverrideState = enabled
        setProStatus(enabled)
    }

    public func refreshLocalizedCopy(locale: Locale = L10n.activeLocale) {
        if packages.isEmpty {
            packages = Self.deterministicFallbackPackages(locale: locale)
            return
        }
        packages = packages.map { pkg in
            Self.makePackage(
                productID: pkg.productID,
                isLifetime: pkg.isLifetime,
                hasFreeTrial: pkg.hasFreeTrial,
                priceString: pkg.localizedPriceString,
                locale: locale
            )
        }
    }

    public static func deterministicFallbackPackages(locale: Locale = L10n.activeLocale) -> [HDPaywallPackage] {
        [
            makePackage(
                productID: AppConstants.annualProductID,
                isLifetime: false,
                hasFreeTrial: true,
                priceString: AppConstants.defaultAnnualPriceDisplay,
                locale: locale
            ),
            makePackage(
                productID: AppConstants.lifetimeProductID,
                isLifetime: true,
                hasFreeTrial: false,
                priceString: AppConstants.defaultLifetimePriceDisplay,
                locale: locale
            )
        ]
    }

    private static func makePackage(
        productID: String,
        isLifetime: Bool,
        hasFreeTrial: Bool,
        priceString: String,
        locale: Locale
    ) -> HDPaywallPackage {
        let title = isLifetime
            ? L10n.tr("Lifetime Pro", locale: locale)
            : L10n.tr("Annual Pro", locale: locale)
        let subtitle: String
        if isLifetime {
            subtitle = L10n.tr("One-time purchase · Keep forever · Family Sharing", locale: locale)
        } else if hasFreeTrial {
            subtitle = L10n.tr("7 days free, then %@/year · Cancel anytime", locale: locale, arguments: [priceString])
        } else {
            subtitle = L10n.tr("1 Year · Auto-renewable · Cancel anytime", locale: locale)
        }
        let badge: String? = isLifetime
            ? L10n.tr("Best Value · Pay Once", locale: locale)
            : (hasFreeTrial ? L10n.tr("7-Day Free Trial", locale: locale) : nil)

        return HDPaywallPackage(
            id: productID,
            productID: productID,
            isLifetime: isLifetime,
            hasFreeTrial: hasFreeTrial,
            localizedTitle: title,
            localizedPriceString: priceString,
            localizedSubtitle: subtitle,
            badgeText: badge
        )
    }

    private func setProStatus(_ enabled: Bool) {
        isPro = enabled
        defaults.set(enabled, forKey: Keys.cachedProStatus)
    }
}
