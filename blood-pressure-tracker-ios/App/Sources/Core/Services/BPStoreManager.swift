import Foundation
import Observation
import os
import RevenueCat
import StoreKit

public struct BPPaywallPackage: Identifiable, Hashable, Sendable {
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

/// Hybrid RevenueCat + native StoreKit 2 purchase & entitlement manager.
/// Uses RevenueCat when a live `REVENUECAT_API_KEY` is configured via `Config/Secrets.xcconfig`,
/// and falls back cleanly to StoreKit 2 (`App/Configuration.storekit` / local tests) when in placeholder mode.
@MainActor
@Observable
public final class BPStoreManager {
    public static let shared = BPStoreManager()

    public var isPro: Bool = false
    public var isPlaceholderMode: Bool = true
    public var isLoading: Bool = false
    public private(set) var hasLoadedProducts: Bool = false
    public var errorMessage: String? = nil
    public var packages: [BPPaywallPackage] = []
    public var freeOCRScansUsed: Int = 0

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
        static let cachedProStatus = "pulselog.iap.cachedProStatus"
        static let freeOCRScansUsed = "pulselog.iap.freeOCRScansUsed"
    }

    public var lifetimePriceDisplay: String {
        packages.first(where: \.isLifetime)?.localizedPriceString ?? "$12.99"
    }

    public var annualPriceDisplay: String {
        packages.first(where: { !$0.isLifetime })?.localizedPriceString ?? "$6.99"
    }

    public var canUseOCRScan: Bool {
        isPro || freeOCRScansUsed < AppConstants.freeOCRScanLimit
    }

    public func canAddProfile(currentCount: Int) -> Bool {
        isPro || currentCount < AppConstants.freeProfileLimit
    }

    public func canExportDoctorPDF() -> Bool {
        isPro
    }

    public func canUseHealthKitSync() -> Bool {
        isPro
    }

    public func canUseFullHistoryExport() -> Bool {
        isPro
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store
        self.freeOCRScansUsed = store.integer(forKey: Keys.freeOCRScansUsed)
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
                var mapped: [BPPaywallPackage] = []
                rcPackagesByID = [:]

                for pkg in offering.availablePackages {
                    let productID = pkg.storeProduct.productIdentifier
                    let isLifetime = pkg.packageType == .lifetime || productID == AppConstants.lifetimeProductID
                    rcPackagesByID[pkg.identifier] = pkg
                    mapped.append(
                        Self.makePackage(
                            id: pkg.identifier,
                            productID: productID,
                            isLifetime: isLifetime,
                            priceString: pkg.localizedPriceString,
                            locale: locale
                        )
                    )
                }

                mapped.sort { $0.isLifetime && !$1.isLifetime }
                packages = mapped
                hasLoadedProducts = true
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

    public func purchase(_ package: BPPaywallPackage) async -> Bool {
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

    public func recordOCRScanUsage() {
        guard !isPro else { return }
        freeOCRScansUsed += 1
        defaults.set(freeOCRScansUsed, forKey: Keys.freeOCRScansUsed)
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
                priceString: pkg.localizedPriceString,
                locale: locale
            )
        }
    }

    private func loadLocalStoreKitOrFallbackPackages() async {
        productsByID = [:]
        let locale = L10n.activeLocale
        do {
            let storeProducts = try await Product.products(for: AppConstants.allProductIDs)
            if !storeProducts.isEmpty {
                var mapped: [BPPaywallPackage] = []
                for product in storeProducts {
                    productsByID[product.id] = product
                    let isLifetime = product.id == AppConstants.lifetimeProductID
                    mapped.append(
                        Self.makePackage(
                            id: product.id,
                            productID: product.id,
                            isLifetime: isLifetime,
                            priceString: product.displayPrice,
                            locale: locale
                        )
                    )
                }
                mapped.sort { $0.isLifetime && !$1.isLifetime }
                packages = mapped
                hasLoadedProducts = true
                return
            }
        } catch {
            errorMessage = error.localizedDescription
        }

        if packages.isEmpty {
            packages = Self.deterministicFallbackPackages(locale: locale)
        }
    }

    public static func deterministicFallbackPackages(locale: Locale = L10n.activeLocale) -> [BPPaywallPackage] {
        [
            makePackage(
                id: AppConstants.lifetimeProductID,
                productID: AppConstants.lifetimeProductID,
                isLifetime: true,
                priceString: "$12.99",
                locale: locale
            ),
            makePackage(
                id: AppConstants.annualProductID,
                productID: AppConstants.annualProductID,
                isLifetime: false,
                priceString: "$6.99",
                locale: locale
            )
        ]
    }

    private static func makePackage(
        id: String,
        productID: String,
        isLifetime: Bool,
        priceString: String,
        locale: Locale
    ) -> BPPaywallPackage {
        BPPaywallPackage(
            id: id,
            productID: productID,
            isLifetime: isLifetime,
            localizedTitle: isLifetime
                ? L10n.tr("Lifetime Pro", locale: locale)
                : L10n.tr("Annual Pro", locale: locale),
            localizedPriceString: priceString,
            localizedSubtitle: isLifetime
                ? L10n.tr("One-time purchase · Family Sharing included", locale: locale)
                : L10n.tr("1 Year · Auto-renews · Cancel anytime", locale: locale),
            badgeText: isLifetime ? L10n.tr("Best Value · Pay Once", locale: locale) : nil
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
