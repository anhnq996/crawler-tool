import Foundation
import Observation
import StoreKit

public struct CleanerPaywallPackage: Identifiable, Hashable, Sendable {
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

/// Native StoreKit 2 purchase, entitlement & honest daily free-quota manager.
/// Full library scanning and Review Bin Rescue/Undo are ALWAYS 100% free.
@MainActor
@Observable
public final class CleanerStoreManager {
    public static let shared = CleanerStoreManager()

    public var isPro: Bool = false
    public var isLoading: Bool = false
    public var hasLoadedProducts: Bool = false
    public var errorMessage: String? = nil
    public var packages: [CleanerPaywallPackage] = []
    public private(set) var deletedTodayCount: Int = 0

    private let defaults: UserDefaults
    private var productsByID: [String: Product] = [:]
    private var transactionListenerTask: Task<Void, Never>?
    private var uiTestOverrideEnabled = false

    private enum Keys {
        static let cachedProStatus = "cleanroll.iap.cachedProStatus"
        static let quotaDayKey = "cleanroll.quota.dayKey"
        static let quotaDeletedCount = "cleanroll.quota.deletedCount"
    }

    public init(defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: AppConstants.appGroupID) ?? .standard
        self.defaults = store
        self.isPro = store.bool(forKey: Keys.cachedProStatus)
        self.packages = Self.deterministicFallbackPackages()
        syncDailyQuotaBucket()
    }

    // MARK: - Honest Free Tier Capabilities

    public var remainingFreeDeletionsToday: Int {
        syncDailyQuotaBucket()
        if isPro {
            return Int.max
        }
        return max(0, AppConstants.freeDailyDeleteLimit - deletedTodayCount)
    }

    public func canDelete(itemCount: Int) -> Bool {
        syncDailyQuotaBucket()
        if isPro { return true }
        return (deletedTodayCount + max(0, itemCount)) <= AppConstants.freeDailyDeleteLimit
    }

    /// Rescuing or unstaging items from the Safe Review Bin is ALWAYS 100% free.
    public func canRescueFromBin() -> Bool {
        true
    }

    public func canAutoMarkAllClusters() -> Bool {
        isPro
    }

    public func canCompressVideos() -> Bool {
        isPro
    }

    public func canUseFullResLoupe() -> Bool {
        isPro
    }

    public func canUseStorageWidgets() -> Bool {
        isPro
    }

    public func recordConfirmedDeletions(count: Int, date: Date = Date()) {
        guard count > 0 else { return }
        let today = Self.dayKey(for: date)
        if defaults.string(forKey: Keys.quotaDayKey) != today {
            defaults.set(today, forKey: Keys.quotaDayKey)
            deletedTodayCount = 0
        }
        deletedTodayCount += count
        defaults.set(deletedTodayCount, forKey: Keys.quotaDeletedCount)
    }

    public func resetDailyQuotaForTesting() {
        defaults.removeObject(forKey: Keys.quotaDayKey)
        defaults.removeObject(forKey: Keys.quotaDeletedCount)
        deletedTodayCount = 0
    }

    @discardableResult
    public func syncDailyQuotaBucket(date: Date = Date()) -> Int {
        let today = Self.dayKey(for: date)
        let storedDay = defaults.string(forKey: Keys.quotaDayKey)
        if storedDay != today {
            defaults.set(today, forKey: Keys.quotaDayKey)
            defaults.set(0, forKey: Keys.quotaDeletedCount)
            deletedTodayCount = 0
        } else {
            deletedTodayCount = max(0, defaults.integer(forKey: Keys.quotaDeletedCount))
        }
        return deletedTodayCount
    }

    private static func dayKey(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let y = components.year ?? 2026
        let m = components.month ?? 1
        let d = components.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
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

    public var lifetimePriceDisplay: String {
        packages.first(where: { $0.productID == AppConstants.lifetimeProductID })?.localizedPriceString ?? "$12.99"
    }

    public var annualPriceDisplay: String {
        packages.first(where: { $0.productID == AppConstants.annualProductID })?.localizedPriceString ?? "$5.99"
    }

    public func loadProducts() async {
        startListeningForTransactions()
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let storeProducts = try await Product.products(for: AppConstants.allProductIDs)
            if !storeProducts.isEmpty {
                var mapped: [CleanerPaywallPackage] = []
                productsByID = [:]

                for product in storeProducts {
                    productsByID[product.id] = product
                    let isLifetime = product.id == AppConstants.lifetimeProductID
                    mapped.append(
                        CleanerPaywallPackage(
                            id: product.id,
                            productID: product.id,
                            isLifetime: isLifetime,
                            localizedTitle: isLifetime
                                ? L10n.tr("Lifetime Pro")
                                : L10n.tr("Annual Pro"),
                            localizedPriceString: product.displayPrice,
                            localizedSubtitle: isLifetime
                                ? L10n.tr("One-time purchase · Keep forever · Family Sharing")
                                : L10n.tr("Billed yearly · Cancel anytime"),
                            badgeText: isLifetime ? L10n.tr("Best Value · Pay Once") : nil
                        )
                    )
                }

                mapped.sort { $0.isLifetime && !$1.isLifetime }
                packages = mapped
                hasLoadedProducts = true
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

    public func purchase(_ package: CleanerPaywallPackage) async -> Bool {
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
        if isPro {
            errorMessage = nil
        }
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
            CleanerPaywallPackage(
                id: pkg.id,
                productID: pkg.productID,
                isLifetime: pkg.isLifetime,
                localizedTitle: pkg.isLifetime
                    ? L10n.tr("Lifetime Pro", locale: locale)
                    : L10n.tr("Annual Pro", locale: locale),
                localizedPriceString: pkg.localizedPriceString,
                localizedSubtitle: pkg.isLifetime
                    ? L10n.tr("One-time purchase · Keep forever · Family Sharing", locale: locale)
                    : L10n.tr("Billed yearly · Cancel anytime", locale: locale),
                badgeText: pkg.isLifetime ? L10n.tr("Best Value · Pay Once", locale: locale) : nil
            )
        }
    }

    public static func deterministicFallbackPackages(locale: Locale = L10n.activeLocale) -> [CleanerPaywallPackage] {
        [
            CleanerPaywallPackage(
                id: AppConstants.lifetimeProductID,
                productID: AppConstants.lifetimeProductID,
                isLifetime: true,
                localizedTitle: L10n.tr("Lifetime Pro", locale: locale),
                localizedPriceString: "$12.99",
                localizedSubtitle: L10n.tr("One-time purchase · Keep forever · Family Sharing", locale: locale),
                badgeText: L10n.tr("Best Value · Pay Once", locale: locale)
            ),
            CleanerPaywallPackage(
                id: AppConstants.annualProductID,
                productID: AppConstants.annualProductID,
                isLifetime: false,
                localizedTitle: L10n.tr("Annual Pro", locale: locale),
                localizedPriceString: "$5.99",
                localizedSubtitle: L10n.tr("Billed yearly · Cancel anytime", locale: locale),
                badgeText: nil
            )
        ]
    }

    private func setProStatus(_ enabled: Bool) {
        isPro = enabled
        defaults.set(enabled, forKey: Keys.cachedProStatus)
    }
}
