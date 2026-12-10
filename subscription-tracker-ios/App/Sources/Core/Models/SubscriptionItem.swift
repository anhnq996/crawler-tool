import Foundation
import SwiftData

@Model
public final class SubscriptionItem {
    public var id: UUID = UUID()
    public var name: String = ""
    public var templateID: String? = nil
    public var categoryRaw: String = ServiceCategory.other.rawValue
    public var amountDecimalString: String = "0"
    public var currencyCode: String = "USD"
    public var billingCycleRaw: String = BillingCycle.monthly.rawValue
    public var statusRaw: String = SubscriptionStatus.active.rawValue
    public var billingPlatformRaw: String = BillingPlatform.appleAppStore.rawValue
    public var startDate: Date = Date()
    public var nextRenewalDate: Date = Date()
    public var trialEndDate: Date? = nil
    public var trialConvertedAt: Date? = nil
    public var canceledAt: Date? = nil
    public var savedAnnualAmountDecimalString: String? = nil
    public var reminderOffsetsMinutes: [Int] = [4320, 1440, 120]
    public var iconSymbol: String = "creditcard.fill"
    public var brandColorHex: String = "#1D4ED8"
    public var cancelURLString: String? = nil
    public var paymentMethodLabel: String = ""
    public var notes: String = ""
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    public init(
        id: UUID = UUID(),
        name: String = "",
        templateID: String? = nil,
        category: ServiceCategory = .other,
        amount: Decimal = 0,
        currencyCode: String = "USD",
        billingCycle: BillingCycle = .monthly,
        status: SubscriptionStatus = .active,
        billingPlatform: BillingPlatform = .appleAppStore,
        startDate: Date = Date(),
        nextRenewalDate: Date = Date(),
        trialEndDate: Date? = nil,
        trialConvertedAt: Date? = nil,
        canceledAt: Date? = nil,
        savedAnnualAmount: Decimal? = nil,
        reminderOffsetsMinutes: [Int] = [4320, 1440, 120],
        iconSymbol: String = "creditcard.fill",
        brandColorHex: String = "#1D4ED8",
        cancelURLString: String? = nil,
        paymentMethodLabel: String = "",
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.templateID = templateID
        self.categoryRaw = category.rawValue
        let clampedAmount = amount < 0 ? 0 : amount
        self.amountDecimalString = NSDecimalNumber(decimal: clampedAmount).stringValue
        self.currencyCode = currencyCode.uppercased()
        self.billingCycleRaw = billingCycle.rawValue
        self.statusRaw = status.rawValue
        self.billingPlatformRaw = billingPlatform.rawValue
        self.startDate = startDate
        self.nextRenewalDate = nextRenewalDate
        self.trialEndDate = trialEndDate
        self.trialConvertedAt = trialConvertedAt
        self.canceledAt = canceledAt
        if let savedAnnualAmount {
            self.savedAnnualAmountDecimalString = NSDecimalNumber(decimal: savedAnnualAmount).stringValue
        } else {
            self.savedAnnualAmountDecimalString = nil
        }
        self.reminderOffsetsMinutes = reminderOffsetsMinutes
        self.iconSymbol = iconSymbol
        self.brandColorHex = brandColorHex
        self.cancelURLString = cancelURLString
        self.paymentMethodLabel = paymentMethodLabel
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var amount: Decimal {
        get {
            Decimal(string: amountDecimalString, locale: Locale(identifier: "en_US_POSIX")) ?? 0
        }
        set {
            let clamped = newValue < 0 ? 0 : newValue
            amountDecimalString = NSDecimalNumber(decimal: clamped).stringValue
        }
    }

    public var billingCycle: BillingCycle {
        get { BillingCycle(rawValue: billingCycleRaw) ?? .monthly }
        set { billingCycleRaw = newValue.rawValue }
    }

    public var status: SubscriptionStatus {
        get { SubscriptionStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }

    public var billingPlatform: BillingPlatform {
        get { BillingPlatform(rawValue: billingPlatformRaw) ?? .other }
        set { billingPlatformRaw = newValue.rawValue }
    }

    public var category: ServiceCategory {
        get { ServiceCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    public var effectiveNextDate: Date {
        if status == .trial, let trialEndDate {
            return trialEndDate
        }
        return nextRenewalDate
    }

    public var cancelDeadlineDate: Date {
        if status == .trial, let trialEndDate {
            if billingPlatform.requires24HourEarlyCancel {
                return trialEndDate.addingTimeInterval(-24 * 3600)
            }
            return trialEndDate
        }
        return nextRenewalDate
    }

    public var monthlyNormalizedAmount: Decimal {
        switch billingCycle {
        case .weekly:
            return (amount * Decimal(52)) / Decimal(12)
        case .monthly:
            return amount
        case .quarterly:
            return amount / Decimal(3)
        case .semiAnnual:
            return amount / Decimal(6)
        case .yearly:
            return amount / Decimal(12)
        }
    }

    public var yearlyNormalizedAmount: Decimal {
        amount * billingCycle.yearlyMultiplier
    }

    public var savedAnnualAmount: Decimal {
        if let raw = savedAnnualAmountDecimalString,
           let parsed = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")) {
            return parsed
        }
        return status == .canceled ? yearlyNormalizedAmount : 0
    }

    public var monogram: String {
        Self.makeMonogram(from: name)
    }

    public static func makeMonogram(from name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "?" }
        let words = trimmed.split { $0.isWhitespace || $0 == "-" || $0 == "/" || $0 == "+" }
        if words.count >= 2 {
            let first = words[0].prefix(1)
            let second = words[1].prefix(1)
            return (String(first) + String(second)).uppercased()
        }
        let letters = trimmed.filter { $0.isLetter || $0.isNumber }
        if letters.count >= 2 {
            return String(letters.prefix(2)).uppercased()
        }
        return String(trimmed.prefix(2)).uppercased()
    }

    public func urgencyLevel(relativeTo now: Date = .now) -> UrgencyLevel {
        let interval = cancelDeadlineDate.timeIntervalSince(now)
        if interval <= 24 * 3600 {
            return .critical
        } else if interval <= 72 * 3600 {
            return .warning
        } else if interval <= 7 * 24 * 3600 {
            return .upcoming
        } else {
            return .safe
        }
    }

    public func daysUntilDeadline(relativeTo now: Date = .now) -> Int {
        let interval = cancelDeadlineDate.timeIntervalSince(now)
        if interval <= 0 {
            return 0
        }
        return Int(ceil(interval / 86_400.0))
    }

    public func hoursUntilDeadline(relativeTo now: Date = .now) -> Int {
        let interval = cancelDeadlineDate.timeIntervalSince(now)
        if interval <= 0 {
            return 0
        }
        return Int(ceil(interval / 3600.0))
    }

    public func markAsCanceled(at date: Date = .now) {
        status = .canceled
        canceledAt = date
        savedAnnualAmountDecimalString = NSDecimalNumber(decimal: yearlyNormalizedAmount).stringValue
        updatedAt = date
    }

    @discardableResult
    public func advanceOrConvertIfNeeded(referenceDate: Date = .now, calendar: Calendar = .current) -> Bool {
        if status == .trial, let trialEndDate, trialEndDate <= referenceDate {
            status = .active
            trialConvertedAt = trialEndDate
            var candidate = billingCycle.nextDate(from: trialEndDate, calendar: calendar)
            var guardCount = 0
            while candidate <= referenceDate && guardCount < 500 {
                candidate = billingCycle.nextDate(from: candidate, calendar: calendar)
                guardCount += 1
            }
            nextRenewalDate = candidate
            updatedAt = referenceDate
            return true
        }

        let startOfReferenceDay = calendar.startOfDay(for: referenceDate)
        if status == .active && nextRenewalDate < startOfReferenceDay {
            var candidate = nextRenewalDate
            var guardCount = 0
            while candidate < startOfReferenceDay && guardCount < 500 {
                candidate = billingCycle.nextDate(from: candidate, calendar: calendar)
                guardCount += 1
            }
            if candidate != nextRenewalDate {
                nextRenewalDate = candidate
                updatedAt = referenceDate
                return true
            }
        }

        return false
    }
}
