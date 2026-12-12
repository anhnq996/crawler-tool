import Foundation
import Observation
import os
import RevenueCat
import StoreKit

public struct HDPaywallPackage: Identifiable, Hashable, Sendable {
    public let id: String
    public let productID: String
    public let isLifetime: Bool
    public let hasFreeTrial: Bool
    public let localizedTitle: String
    public let localizedPriceString: String
    public let billingPeriodLabel: String
    public let localizedSubtitle: String
    public let badgeText: String?
    public let isFallbackPrice: Bool

    public init(
        id: String,
        productID: String,
        isLifetime: Bool,
        hasFreeTrial: Bool = false,
        localizedTitle: String,
        localizedPriceString: String,
        billingPeriodLabel: String = "",
        localizedSubtitle: String,
        badgeText: String? = nil,
        isFallbackPrice: Bool = false
    ) {
        self.id = id
        self.productID = productID
        self.isLifetime = isLifetime
        self.hasFreeTrial = hasFreeTrial
        self.localizedTitle = localizedTitle
        self.localizedPriceString = localizedPriceString
        self.billingPeriodLabel = billingPeriodLabel
        self.localizedSubtitle = localizedSubtitle
        self.badgeText = badgeText
        self.isFallbackPrice = isFallbackPrice
    }
}

/// Hybrid RevenueCat + native StoreKit 2 purchase & entitlement manager.
/// Uses RevenueCat when a live `REVENUECAT_API_KEY` is configured via `Config/Secrets.xcconfig`,
/// and falls back cleanly to StoreKit 2 (`App/Configuration.storekit` / local tests) when in placeholder mode.
@MainActor
@Observable
public final class HDStoreManager {
    public static let shared = HDStoreManager()

    public var isPro: Bool = false
    public var isPlaceholderMode: Bool = true
    public var isLoading: Bool = false
    public private(set) var hasLoadedStoreProducts: Bool = false
    public var errorMessage: String? = nil
    public var packages: [HDPaywallPackage] = []

    private let defaults: UserDefaults
    private var isConfigured = false
    private var rcPackagesByID: [String: Package] = [:]
    private var productsByID: [String: Product] = [:]
    private let backgroundTasksLock = OSAllocatedUnfairLock<(transactionTask: Task<Void, Never>?, customerInfoTask: Task<Void, Never>?)>(initialState: (nil, nil))
    private var uiTestOverrideState: Bool? = nil

    deinit {
        backgroundTasksLock.withLock { state in
            state.transactionTask?.cancel()
            state.transactionTask = nil
            state.customerInfoTask?.cancel()
            state.customerInfoTask = nil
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

    public func configureIfNeeded() {
        guard !isConfigured else { return }
        isConfigured = true

        let apiKey = AppConstants.revenueCatAPIKey
        if AppConstants.isPlaceholderRevenueCatKey(apiKey) {
            isPlaceholderMode = true
            startListeningForTransactions()
            if packages.isEmpty {
                packages = Self.deterministicFallbackPackages()
            }
            return
        }

        isPlaceholderMode = false
        Purchases.logLevel = .warn
        Purchases.configure(withAPIKey: apiKey)

        let existingCustomerInfoTask = backgroundTasksLock.withLock { $0.customerInfoTask }
        existingCustomerInfoTask?.cancel()

        let task = Task { [weak self] in
            for await info in Purchases.shared.customerInfoStream {
                await MainActor.run {
                    self?.applyCustomerInfo(info)
                }
            }
        }
        backgroundTasksLock.withLock { $0.customerInfoTask = task }
    }

    public func startListeningForTransactions() {
        let alreadyListening = backgroundTasksLock.withLock { $0.transactionTask != nil }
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
        backgroundTasksLock.withLock { $0.transactionTask = task }
    }

    public func loadProducts() async {
        configureIfNeeded()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        if isPlaceholderMode {
            await loadLocalStoreKitOrFallbackPackages()
            await refreshEntitlements()
            return
        }

        let locale = L10n.activeLocale
        do {
            let offerings = try await Purchases.shared.offerings()
            let offering = offerings.offering(identifier: AppConstants.defaultOfferingID) ?? offerings.current
            if let offering, !offering.availablePackages.isEmpty {
                var mapped: [HDPaywallPackage] = []
                rcPackagesByID = [:]

                for pkg in offering.availablePackages {
                    let productID = pkg.storeProduct.productIdentifier
                    let isLifetime = pkg.packageType == .lifetime || productID == AppConstants.lifetimeProductID
                    rcPackagesByID[pkg.identifier] = pkg

                    var hasFreeTrial = false
                    if !isLifetime, let sk2 = pkg.storeProduct.sk2Product,
                       let subscription = sk2.subscription,
                       let introOffer = subscription.introductoryOffer,
                       introOffer.paymentMode == .freeTrial {
                        hasFreeTrial = await subscription.isEligibleForIntroOffer
                    } else if !isLifetime, let discount = pkg.storeProduct.introductoryDiscount,
                              discount.paymentMode == .freeTrial {
                        hasFreeTrial = true
                    }

                    mapped.append(
                        Self.makePackage(
                            id: pkg.identifier,
                            productID: productID,
                            isLifetime: isLifetime,
                            hasFreeTrial: hasFreeTrial,
                            priceString: pkg.localizedPriceString,
                            locale: locale,
                            isFallbackPrice: false
                        )
                    )
                }

                // Default Annual Pro (7-Day Free Trial) first, followed by Lifetime Pro
                mapped.sort { !$0.isLifetime && $1.isLifetime }
                packages = mapped
                hasLoadedStoreProducts = true
            } else {
                await loadLocalStoreKitOrFallbackPackages()
            }

            if let info = try? await Purchases.shared.customerInfo() {
                applyCustomerInfo(info)
            }
        } catch {
            errorMessage = error.localizedDescription
            await loadLocalStoreKitOrFallbackPackages()
        }
    }

    public func purchase(_ package: HDPaywallPackage) async -> Bool {
        configureIfNeeded()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        if !isPlaceholderMode, let rcPackage = rcPackagesByID[package.id] {
            do {
                let result = try await Purchases.shared.purchase(package: rcPackage)
                if result.userCancelled {
                    return false
                }
                applyCustomerInfo(result.customerInfo)
                return isPro
            } catch {
                errorMessage = error.localizedDescription
                return false
            }
        }

        guard isPlaceholderMode || rcPackagesByID.isEmpty else {
            errorMessage = L10n.tr("Selected plan is temporarily unavailable. Please check your connection and try again.")
            return false
        }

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
        configureIfNeeded()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        if isPlaceholderMode {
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

        do {
            let info = try await Purchases.shared.restorePurchases()
            applyCustomerInfo(info)
            if isPro {
                errorMessage = nil
            }
            return isPro
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    public func refreshEntitlements() async {
        if let override = uiTestOverrideState {
            setProStatus(override)
            return
        }

        if !isPlaceholderMode {
            if let info = try? await Purchases.shared.customerInfo() {
                applyCustomerInfo(info)
                return
            }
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
                id: pkg.id,
                productID: pkg.productID,
                isLifetime: pkg.isLifetime,
                hasFreeTrial: pkg.hasFreeTrial,
                priceString: pkg.localizedPriceString,
                locale: locale,
                isFallbackPrice: pkg.isFallbackPrice
            )
        }
    }

    private func loadLocalStoreKitOrFallbackPackages() async {
        productsByID = [:]
        let locale = L10n.activeLocale
        do {
            let storeProducts = try await Product.products(for: AppConstants.allProductIDs)
            if !storeProducts.isEmpty {
                var mapped: [HDPaywallPackage] = []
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
                            id: product.id,
                            productID: product.id,
                            isLifetime: isLifetime,
                            hasFreeTrial: hasFreeTrial,
                            priceString: product.displayPrice,
                            locale: locale,
                            isFallbackPrice: false
                        )
                    )
                }
                mapped.sort { !$0.isLifetime && $1.isLifetime }
                packages = mapped
                hasLoadedStoreProducts = true
                return
            }
        } catch {
            errorMessage = error.localizedDescription
        }

        if packages.isEmpty {
            packages = Self.deterministicFallbackPackages(locale: locale)
        }
    }

    public static func deterministicFallbackPackages(locale: Locale = L10n.activeLocale) -> [HDPaywallPackage] {
        [
            makePackage(
                id: AppConstants.annualProductID,
                productID: AppConstants.annualProductID,
                isLifetime: false,
                hasFreeTrial: true,
                priceString: AppConstants.defaultAnnualPriceDisplay,
                locale: locale,
                isFallbackPrice: true
            ),
            makePackage(
                id: AppConstants.lifetimeProductID,
                productID: AppConstants.lifetimeProductID,
                isLifetime: true,
                hasFreeTrial: false,
                priceString: AppConstants.defaultLifetimePriceDisplay,
                locale: locale,
                isFallbackPrice: true
            )
        ]
    }

    private static func makePackage(
        id: String,
        productID: String,
        isLifetime: Bool,
        hasFreeTrial: Bool,
        priceString: String,
        locale: Locale,
        isFallbackPrice: Bool
    ) -> HDPaywallPackage {
        let title = isLifetime
            ? L10n.tr("Lifetime Pro", locale: locale)
            : L10n.tr("Annual Pro", locale: locale)
        let billingPeriodLabel = isLifetime
            ? L10n.tr("One-time", locale: locale)
            : L10n.tr("/ year", locale: locale)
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
            id: id,
            productID: productID,
            isLifetime: isLifetime,
            hasFreeTrial: hasFreeTrial,
            localizedTitle: title,
            localizedPriceString: priceString,
            billingPeriodLabel: billingPeriodLabel,
            localizedSubtitle: subtitle,
            badgeText: badge,
            isFallbackPrice: isFallbackPrice
        )
    }

    private func applyCustomerInfo(_ info: CustomerInfo) {
        if let override = uiTestOverrideState {
            setProStatus(override)
            return
        }
        let active = info.entitlements[AppConstants.proEntitlementID]?.isActive == true
        setProStatus(active)
    }

    private func setProStatus(_ enabled: Bool) {
        isPro = enabled
        defaults.set(enabled, forKey: Keys.cachedProStatus)
    }
}
