#if DEBUG
import Foundation
import SwiftData

public enum DemoDataSeeder {
    @MainActor
    @discardableResult
    public static func seedIfNeeded(
        into context: ModelContext,
        locale: Locale = L10n.activeLocale,
        forceReset: Bool = false
    ) -> Int {
        let existingDescriptor = FetchDescriptor<SubscriptionItem>()
        let existing = (try? context.fetch(existingDescriptor)) ?? []

        if !forceReset && !existing.isEmpty {
            return 0
        }

        if forceReset {
            for item in existing {
                context.delete(item)
            }
        }

        let now = Date()
        let calendar = Calendar.current
        let region = locale.region?.identifier.uppercased() ?? "US"

        func addDays(_ days: Int, hours: Int = 0) -> Date {
            let d = calendar.date(byAdding: .day, value: days, to: now) ?? now
            return calendar.date(byAdding: .hour, value: hours, to: d) ?? d
        }

        // 1. Critical Free Trial (< 18h until App Store 24h-early cancel deadline -> trialEnd = +40h, deadline = +16h)
        let criticalTrial = SubscriptionItem(
            name: "Perplexity Pro",
            templateID: "perplexity-pro",
            category: .aiProductivity,
            amount: Decimal(string: "20.00")!,
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .trial,
            billingPlatform: .appleAppStore,
            startDate: addDays(-6),
            nextRenewalDate: addDays(1, hours: 16),
            trialEndDate: addDays(1, hours: 16),
            reminderOffsetsMinutes: [4320, 1440, 120],
            iconSymbol: "magnifyingglass.circle.fill",
            brandColorHex: "#20808D",
            cancelURLString: "https://www.perplexity.ai/settings/account",
            paymentMethodLabel: "Apple Pay",
            notes: "7-day Pro search trial — evaluate before renewal."
        )

        // 2. Warning Free Trial (~2 days until cancel deadline -> trialEnd = +3d, App Store deadline = +2d)
        let warningTrial = SubscriptionItem(
            name: "Super Duolingo",
            templateID: "duolingo",
            category: .education,
            amount: Decimal(string: "83.99")!,
            currencyCode: "USD",
            billingCycle: .yearly,
            status: .trial,
            billingPlatform: .appleAppStore,
            startDate: addDays(-11),
            nextRenewalDate: addDays(3),
            trialEndDate: addDays(3),
            reminderOffsetsMinutes: [4320, 1440, 120],
            iconSymbol: "graduationcap.fill",
            brandColorHex: "#58CC02",
            cancelURLString: "https://apps.apple.com/account/subscriptions",
            paymentMethodLabel: "Apple Account",
            notes: "14-day family plan trial."
        )

        // 3. Active Subscriptions across categories & realistic billing days
        let chatgpt = SubscriptionItem(
            name: "ChatGPT Plus",
            templateID: "chatgpt-plus",
            category: .aiProductivity,
            amount: Decimal(string: "20.00")!,
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .active,
            billingPlatform: .directWeb,
            startDate: addDays(-120),
            nextRenewalDate: addDays(4),
            reminderOffsetsMinutes: [4320, 1440],
            iconSymbol: "sparkles",
            brandColorHex: "#10A37F",
            cancelURLString: "https://chatgpt.com/#settings/Subscription",
            paymentMethodLabel: "Visa •••• 4242"
        )

        let netflix = SubscriptionItem(
            name: "Netflix",
            templateID: "netflix",
            category: .streaming,
            amount: Decimal(string: "15.49")!,
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .active,
            billingPlatform: .directWeb,
            startDate: addDays(-240),
            nextRenewalDate: addDays(6),
            reminderOffsetsMinutes: [4320, 1440],
            iconSymbol: "play.tv.fill",
            brandColorHex: "#E50914",
            cancelURLString: "https://www.netflix.com/cancelplan",
            paymentMethodLabel: "Visa •••• 4242"
        )

        let spotify = SubscriptionItem(
            name: "Spotify",
            templateID: "spotify",
            category: .music,
            amount: Decimal(string: "11.99")!,
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .active,
            billingPlatform: .directWeb,
            startDate: addDays(-360),
            nextRenewalDate: addDays(11),
            reminderOffsetsMinutes: [1440],
            iconSymbol: "music.note",
            brandColorHex: "#1DB954",
            cancelURLString: "https://www.spotify.com/account/subscription/",
            paymentMethodLabel: "Mastercard •••• 8812"
        )

        let icloud = SubscriptionItem(
            name: "iCloud+",
            templateID: "icloud-plus",
            category: .cloudStorage,
            amount: Decimal(string: "2.99")!,
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .active,
            billingPlatform: .appleAppStore,
            startDate: addDays(-400),
            nextRenewalDate: addDays(16),
            reminderOffsetsMinutes: [1440],
            iconSymbol: "icloud.fill",
            brandColorHex: "#007AFF",
            cancelURLString: "https://apps.apple.com/account/subscriptions",
            paymentMethodLabel: "Apple Account"
        )

        // Regional / multi-currency active subscription to showcase FX clarity
        let regionalSub: SubscriptionItem
        switch region {
        case "JP":
            regionalSub = SubscriptionItem(
                name: "U-NEXT",
                templateID: "unext-jp",
                category: .streaming,
                amount: Decimal(2189),
                currencyCode: "JPY",
                billingCycle: .monthly,
                status: .active,
                billingPlatform: .directWeb,
                startDate: addDays(-90),
                nextRenewalDate: addDays(9),
                reminderOffsetsMinutes: [4320, 1440],
                iconSymbol: "play.tv.fill",
                brandColorHex: "#0F172A",
                cancelURLString: "https://account.unext.jp/account/contract"
            )
        case "KR":
            regionalSub = SubscriptionItem(
                name: "Coupang Wow",
                templateID: "coupang-wow-kr",
                category: .utilitiesTelecom,
                amount: Decimal(7890),
                currencyCode: "KRW",
                billingCycle: .monthly,
                status: .active,
                billingPlatform: .directWeb,
                startDate: addDays(-90),
                nextRenewalDate: addDays(9),
                reminderOffsetsMinutes: [4320, 1440],
                iconSymbol: "shippingbox.fill",
                brandColorHex: "#E31937",
                cancelURLString: "https://mc.coupang.com/ssr/desktop/my/wow-membership"
            )
        case "VN":
            regionalSub = SubscriptionItem(
                name: "VieON",
                templateID: "vieon-vn",
                category: .streaming,
                amount: Decimal(69000),
                currencyCode: "VND",
                billingCycle: .monthly,
                status: .active,
                billingPlatform: .directWeb,
                startDate: addDays(-90),
                nextRenewalDate: addDays(9),
                reminderOffsetsMinutes: [4320, 1440],
                iconSymbol: "play.tv.fill",
                brandColorHex: "#16A34A",
                cancelURLString: "https://vieon.vn/tai-khoan/"
            )
        default:
            regionalSub = SubscriptionItem(
                name: "1Password",
                templateID: "1password",
                category: .cloudStorage,
                amount: Decimal(string: "35.88")!,
                currencyCode: "EUR",
                billingCycle: .yearly,
                status: .active,
                billingPlatform: .directWeb,
                startDate: addDays(-210),
                nextRenewalDate: addDays(21),
                reminderOffsetsMinutes: [4320, 1440],
                iconSymbol: "key.fill",
                brandColorHex: "#0572EC",
                cancelURLString: "https://my.1password.com/billing",
                paymentMethodLabel: "EUR Travel Card"
            )
        }

        // 4. Two Canceled items with real annualized savings
        let canceledAudible = SubscriptionItem(
            name: "Audible",
            templateID: "audible",
            category: .music,
            amount: Decimal(string: "14.95")!,
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .canceled,
            billingPlatform: .directWeb,
            startDate: addDays(-60),
            nextRenewalDate: addDays(-12),
            canceledAt: addDays(-14),
            savedAnnualAmount: Decimal(string: "179.40")!,
            iconSymbol: "headphones",
            brandColorHex: "#F7991C",
            cancelURLString: "https://www.audible.com/account/overview"
        )

        let canceledAdobe = SubscriptionItem(
            name: "Adobe Creative Cloud",
            templateID: "adobe-cc",
            category: .aiProductivity,
            amount: Decimal(string: "22.99")!,
            currencyCode: "USD",
            billingCycle: .monthly,
            status: .canceled,
            billingPlatform: .directWeb,
            startDate: addDays(-45),
            nextRenewalDate: addDays(-5),
            canceledAt: addDays(-7),
            savedAnnualAmount: Decimal(string: "275.88")!,
            iconSymbol: "paintbrush.pointed.fill",
            brandColorHex: "#DA1F26",
            cancelURLString: "https://account.adobe.com/plans"
        )

        let items = [
            criticalTrial,
            warningTrial,
            chatgpt,
            netflix,
            spotify,
            icloud,
            regionalSub,
            canceledAudible,
            canceledAdobe
        ]

        for item in items {
            context.insert(item)
        }
        try? context.save()
        return items.count
    }
}
#endif
