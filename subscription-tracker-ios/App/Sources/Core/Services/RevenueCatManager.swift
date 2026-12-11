import Foundation
import Observation
import RevenueCat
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

@MainActor
@Observable
public final class RevenueCatManager {
    public static let shared = RevenueCatManager()

    public var isPro: Bool = false
    public private(set) var activeProductID: String? = nil
    public var isPlaceholderMode: Bool = true
    public var isLoading: Bool = false
    public private(set) var hasLoadedStoreProducts: Bool = false
    public var errorMessage: String? = nil
    public var packages: [PaywallPackage] = []
    public var freeSmartScansUsed: Int = 0

    private let defaults: UserDefaults
    private var isConfigured = false
    private var rcPackagesByID: [String: Package] = [:]
    private var storeKitProductsByID: [String: Product] = [:]
    private var customerInfoTask: Task<Void, Never>?
    private var transactionListenerTask: Task<Void, Never>?
    #if DEBUG
    private var uiTestOverrideEnabled: Bool? = nil
    #endif

    private enum Keys {
        static let localProUnlocked = "subward.iap.localProUnlocked"
        static let localProProductID = "subward.iap.localProProductID"
        static let freeSmartScansUsed = "subward.iap.freeSmartScansUsed"
    }

    public var isLifetimePro: Bool {
        isPro && activeProductID == AppConstants.lifetimeProductID
    }

    public var isAnnualPro: Bool {
        isPro && activeProductID == AppConstants.annualProductID
    }

    public var activePlanType: String? {
        guard isPro else { return nil }
        if activeProductID == AppConstants.lifetimeProductID {
            return L10n.tr("Lifetime Pro")
        }
        if activeProductID == AppConstants.annualProductID {
            return L10n.tr("Annual Pro")
        }
        return nil
    }

    public var canUseSmartScan: Bool {
        isPro || freeSmartScansUsed < AppConstants.freeSmartScanLimit
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store
        self.freeSmartScansUsed = store.integer(forKey: Keys.freeSmartScansUsed)
        self.isPro = store.bool(forKey: Keys.localProUnlocked)
        self.activeProductID = self.isPro ? store.string(forKey: Keys.localProProductID) : nil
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

        customerInfoTask?.cancel()
        customerInfoTask = Task { [weak self] in
            for await info in Purchases.shared.customerInfoStream {
                await MainActor.run {
                    self?.applyCustomerInfo(info)
                }
            }
        }
    }

    public func startListeningForTransactions() {
        guard transactionListenerTask == nil else { return }
        transactionListenerTask = Task { @MainActor [weak self] in
            for await verificationResult in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = verificationResult {
                    await transaction.finish()
                    await self.refreshLocalStoreKitEntitlements()
                }
            }
        }
    }

    public func loadOfferings() async {
        configureIfNeeded()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        if isPlaceholderMode {
            await loadLocalStoreKitOrFallbackPackages()
            await refreshLocalStoreKitEntitlements()
            return
        }

        let locale = L10n.activeLocale
        do {
            let offerings = try await Purchases.shared.offerings()
            let offering = offerings.offering(identifier: AppConstants.defaultOfferingID) ?? offerings.current
            if let offering, !offering.availablePackages.isEmpty {
                var mapped: [PaywallPackage] = []
                rcPackagesByID = [:]

                for pkg in offering.availablePackages {
                    let productID = pkg.storeProduct.productIdentifier
                    let isLifetime = pkg.packageType == .lifetime || productID == AppConstants.lifetimeProductID
                    rcPackagesByID[pkg.identifier] = pkg
                    mapped.append(
                        PaywallPackage(
                            id: pkg.identifier,
                            productID: productID,
                            isLifetime: isLifetime,
                            localizedTitle: isLifetime
                                ? L10n.tr("Lifetime Pro", locale: locale)
                                : L10n.tr("Annual Pro", locale: locale),
                            localizedPriceString: pkg.localizedPriceString,
                            localizedSubtitle: isLifetime
                                ? L10n.tr("One-time purchase · Family Sharing included", locale: locale)
                                : L10n.tr("Billed yearly · Cancel anytime", locale: locale),
                            badgeText: isLifetime ? L10n.tr("Best Value · Pay Once", locale: locale) : nil
                        )
                    )
                }

                mapped.sort { $0.isLifetime && !$1.isLifetime }
                packages = mapped
                hasLoadedStoreProducts = !mapped.isEmpty
            } else {
                await loadLocalStoreKitOrFallbackPackages()
            }

            if let info = try? await Purchases.shared.customerInfo() {
                applyCustomerInfo(info)
            }
        } catch {
            errorMessage = error.localizedDescription
            if packages.isEmpty {
                await loadLocalStoreKitOrFallbackPackages()
            }
        }
    }

    public func purchase(_ package: PaywallPackage) async -> Bool {
        configureIfNeeded()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        if isPlaceholderMode {
            if storeKitProductsByID[package.productID] == nil {
                if let products = try? await Product.products(for: [
                    AppConstants.lifetimeProductID,
                    AppConstants.annualProductID
                ]) {
                    for product in products {
                        storeKitProductsByID[product.id] = product
                    }
                    if !products.isEmpty {
                        hasLoadedStoreProducts = true
                    }
                }
            }

            guard let product = storeKitProductsByID[package.productID] else {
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
                            await refreshLocalStoreKitEntitlements()
                            return false
                        }
                        await transaction.finish()
                        setLocalPro(true, productID: transaction.productID)
                        return true
                    case .unverified:
                        errorMessage = L10n.tr("Purchase could not be verified.")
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

        guard let rcPackage = rcPackagesByID[package.id] else {
            errorMessage = L10n.tr("Selected plan is currently unavailable. Please try again.")
            return false
        }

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
            await refreshLocalStoreKitEntitlements()
            if isPro {
                errorMessage = nil
            }
            return isPro
        }

        do {
            let info = try await Purchases.shared.restorePurchases()
            applyCustomerInfo(info)
            return isPro
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    public func refreshLocalStoreKitEntitlements() async {
        #if DEBUG
        if let uiTestOverrideEnabled {
            setLocalPro(uiTestOverrideEnabled, productID: uiTestOverrideEnabled ? activeProductID : nil)
            return
        }
        #endif

        var foundProductID: String?
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.revocationDate == nil,
               transaction.productID == AppConstants.lifetimeProductID || transaction.productID == AppConstants.annualProductID {
                if let expirationDate = transaction.expirationDate, expirationDate < Date() {
                    continue
                }
                if transaction.productID == AppConstants.lifetimeProductID {
                    foundProductID = AppConstants.lifetimeProductID
                    break
                } else {
                    foundProductID = AppConstants.annualProductID
                }
            }
        }
        setLocalPro(foundProductID != nil, productID: foundProductID)
    }

    public func canAddActiveSubscription(currentActiveCount: Int) -> Bool {
        isPro || currentActiveCount < AppConstants.freeActiveLimit
    }

    public func recordSmartScanUsage() {
        guard !isPro else { return }
        freeSmartScansUsed += 1
        defaults.set(freeSmartScansUsed, forKey: Keys.freeSmartScansUsed)
    }

    #if DEBUG
    public func applyUITestProOverride(_ enabled: Bool, productID: String? = AppConstants.lifetimeProductID) {
        uiTestOverrideEnabled = enabled
        setLocalPro(enabled, productID: enabled ? productID : nil)
    }
    #endif

    public func refreshLocalizedCopy(locale: Locale = L10n.activeLocale) {
        if packages.isEmpty {
            packages = Self.deterministicFallbackPackages(locale: locale)
            return
        }
        packages = packages.map { pkg in
            PaywallPackage(
                id: pkg.id,
                productID: pkg.productID,
                isLifetime: pkg.isLifetime,
                localizedTitle: pkg.isLifetime
                    ? L10n.tr("Lifetime Pro", locale: locale)
                    : L10n.tr("Annual Pro", locale: locale),
                localizedPriceString: pkg.localizedPriceString,
                localizedSubtitle: pkg.isLifetime
                    ? L10n.tr("One-time purchase · Family Sharing included", locale: locale)
                    : L10n.tr("Billed yearly · Cancel anytime", locale: locale),
                badgeText: pkg.isLifetime ? L10n.tr("Best Value · Pay Once", locale: locale) : nil
            )
        }
    }

    // MARK: - Private Helpers

    private func loadLocalStoreKitOrFallbackPackages() async {
        storeKitProductsByID = [:]
        let locale = L10n.activeLocale
        do {
            let products = try await Product.products(for: [
                AppConstants.lifetimeProductID,
                AppConstants.annualProductID
            ])
            if !products.isEmpty {
                var mapped: [PaywallPackage] = []
                for product in products {
                    storeKitProductsByID[product.id] = product
                    let isLifetime = product.id == AppConstants.lifetimeProductID
                    mapped.append(
                        PaywallPackage(
                            id: isLifetime ? "$rc_lifetime" : "$rc_annual",
                            productID: product.id,
                            isLifetime: isLifetime,
                            localizedTitle: isLifetime
                                ? L10n.tr("Lifetime Pro", locale: locale)
                                : L10n.tr("Annual Pro", locale: locale),
                            localizedPriceString: product.displayPrice,
                            localizedSubtitle: isLifetime
                                ? L10n.tr("One-time purchase · Family Sharing included", locale: locale)
                                : L10n.tr("Billed yearly · Cancel anytime", locale: locale),
                            badgeText: isLifetime ? L10n.tr("Best Value · Pay Once", locale: locale) : nil
                        )
                    )
                }
                mapped.sort { $0.isLifetime && !$1.isLifetime }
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

    public static func deterministicFallbackPackages(locale: Locale = L10n.activeLocale) -> [PaywallPackage] {
        [
            PaywallPackage(
                id: "$rc_lifetime",
                productID: AppConstants.lifetimeProductID,
                isLifetime: true,
                localizedTitle: L10n.tr("Lifetime Pro", locale: locale),
                localizedPriceString: "$14.99",
                localizedSubtitle: L10n.tr("One-time purchase · Family Sharing included", locale: locale),
                badgeText: L10n.tr("Best Value · Pay Once", locale: locale)
            ),
            PaywallPackage(
                id: "$rc_annual",
                productID: AppConstants.annualProductID,
                isLifetime: false,
                localizedTitle: L10n.tr("Annual Pro", locale: locale),
                localizedPriceString: "$10.00",
                localizedSubtitle: L10n.tr("Billed yearly · Cancel anytime", locale: locale),
                badgeText: nil
            )
        ]
    }

    private func applyCustomerInfo(_ info: CustomerInfo) {
        #if DEBUG
        if let uiTestOverrideEnabled {
            setLocalPro(uiTestOverrideEnabled, productID: uiTestOverrideEnabled ? activeProductID : nil)
            return
        }
        #endif
        let entitlement = info.entitlements[AppConstants.proEntitlementID]
        let active = entitlement?.isActive == true
        let productID: String?
        if active {
            if info.nonSubscriptions.contains(where: { $0.productIdentifier == AppConstants.lifetimeProductID })
                || entitlement?.productIdentifier == AppConstants.lifetimeProductID {
                productID = AppConstants.lifetimeProductID
            } else if let entitlementProductID = entitlement?.productIdentifier, !entitlementProductID.isEmpty {
                productID = entitlementProductID
            } else if info.activeSubscriptions.contains(AppConstants.annualProductID) {
                productID = AppConstants.annualProductID
            } else {
                productID = nil
            }
        } else {
            productID = nil
        }
        setLocalPro(active, productID: productID)
    }

    private func setLocalPro(_ enabled: Bool, productID: String? = nil) {
        isPro = enabled
        activeProductID = enabled ? productID : nil
        defaults.set(enabled, forKey: Keys.localProUnlocked)
        if let activeProductID {
            defaults.set(activeProductID, forKey: Keys.localProProductID)
        } else {
            defaults.removeObject(forKey: Keys.localProProductID)
        }
    }
}
