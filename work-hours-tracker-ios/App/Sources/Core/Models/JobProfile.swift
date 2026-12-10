import Foundation
import SwiftData

@Model
public final class JobProfile {
    public var id: UUID = UUID()
    public var name: String = ""
    public var employerName: String = ""
    public var colorHex: String = JobColorPalette.ledgerTeal.rawValue
    public var currencyCode: String = "USD"
    public var hourlyRate: Double = AppConstants.defaultHourlyRate
    public var overtimeModeRaw: String = OvertimeRuleMode.dailyAndWeekly.rawValue
    public var dailyOvertimeThresholdHours: Double = AppConstants.defaultDailyOTThresholdHours
    public var doubleTimeThresholdHours: Double = AppConstants.defaultDoubleTimeThresholdHours
    public var weeklyOvertimeThresholdHours: Double = AppConstants.defaultWeeklyOTThresholdHours
    public var overtimeMultiplier: Double = AppConstants.defaultOTMultiplier
    public var doubleTimeMultiplier: Double = AppConstants.defaultDoubleTimeMultiplier
    public var autoBreakEnabled: Bool = false
    public var autoBreakTriggerHours: Double = AppConstants.defaultAutoBreakTriggerHours
    public var autoBreakMinutes: Int = AppConstants.defaultAutoBreakMinutes
    public var dailyExpenseStipend: Double = 0.0
    public var payPeriodFrequencyRaw: String = PayPeriodFrequency.biWeekly.rawValue
    public var payPeriodStartWeekdayRaw: Int = PeriodStartWeekday.monday.rawValue
    public var payPeriodAnchorDate: Date = Date()
    public var taxPresetRaw: String = TaxFilingPreset.standardW2.rawValue
    public var federalTaxPercent: Double = AppConstants.defaultFederalTaxPercent
    public var stateTaxPercent: Double = AppConstants.defaultStateTaxPercent
    public var payrollTaxPercent: Double = AppConstants.defaultPayrollTaxPercent
    public var geofenceEnabled: Bool = false
    public var geofenceLocationName: String = ""
    public var geofenceLatitude: Double? = nil
    public var geofenceLongitude: Double? = nil
    public var geofenceRadiusMeters: Double = AppConstants.defaultGeofenceRadiusMeters
    public var isArchived: Bool = false
    public var isDemo: Bool = false
    public var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \WorkShift.job)
    public var shifts: [WorkShift] = []

    public init(
        id: UUID = UUID(),
        name: String,
        employerName: String = "",
        colorHex: String = JobColorPalette.ledgerTeal.rawValue,
        currencyCode: String = "USD",
        hourlyRate: Double = AppConstants.defaultHourlyRate,
        overtimeMode: OvertimeRuleMode = .dailyAndWeekly,
        dailyOvertimeThresholdHours: Double = AppConstants.defaultDailyOTThresholdHours,
        doubleTimeThresholdHours: Double = AppConstants.defaultDoubleTimeThresholdHours,
        weeklyOvertimeThresholdHours: Double = AppConstants.defaultWeeklyOTThresholdHours,
        overtimeMultiplier: Double = AppConstants.defaultOTMultiplier,
        doubleTimeMultiplier: Double = AppConstants.defaultDoubleTimeMultiplier,
        autoBreakEnabled: Bool = false,
        autoBreakTriggerHours: Double = AppConstants.defaultAutoBreakTriggerHours,
        autoBreakMinutes: Int = AppConstants.defaultAutoBreakMinutes,
        dailyExpenseStipend: Double = 0.0,
        payPeriodFrequency: PayPeriodFrequency = .biWeekly,
        payPeriodStartWeekday: PeriodStartWeekday = .monday,
        payPeriodAnchorDate: Date = Date(),
        taxPreset: TaxFilingPreset = .standardW2,
        federalTaxPercent: Double = AppConstants.defaultFederalTaxPercent,
        stateTaxPercent: Double = AppConstants.defaultStateTaxPercent,
        payrollTaxPercent: Double = AppConstants.defaultPayrollTaxPercent,
        geofenceEnabled: Bool = false,
        geofenceLocationName: String = "",
        geofenceLatitude: Double? = nil,
        geofenceLongitude: Double? = nil,
        geofenceRadiusMeters: Double = AppConstants.defaultGeofenceRadiusMeters,
        isArchived: Bool = false,
        isDemo: Bool = false,
        createdAt: Date = Date(),
        shifts: [WorkShift] = []
    ) {
        self.id = id
        self.name = Self.sanitizeName(name)
        self.employerName = employerName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.colorHex = colorHex
        self.currencyCode = currencyCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "USD" : currencyCode.uppercased()
        let safeRate = hourlyRate.isFinite ? hourlyRate : AppConstants.defaultHourlyRate
        let safeDailyOT = dailyOvertimeThresholdHours.isFinite ? dailyOvertimeThresholdHours : AppConstants.defaultDailyOTThresholdHours
        let safeDoubleOT = doubleTimeThresholdHours.isFinite ? doubleTimeThresholdHours : AppConstants.defaultDoubleTimeThresholdHours
        let safeWeeklyOT = weeklyOvertimeThresholdHours.isFinite ? weeklyOvertimeThresholdHours : AppConstants.defaultWeeklyOTThresholdHours
        let safeOTMult = overtimeMultiplier.isFinite ? overtimeMultiplier : AppConstants.defaultOTMultiplier
        let safeDTMult = doubleTimeMultiplier.isFinite ? doubleTimeMultiplier : AppConstants.defaultDoubleTimeMultiplier
        let safeTrigger = autoBreakTriggerHours.isFinite ? autoBreakTriggerHours : AppConstants.defaultAutoBreakTriggerHours
        let safeStipend = dailyExpenseStipend.isFinite ? dailyExpenseStipend : 0.0
        let safeFedTax = federalTaxPercent.isFinite ? federalTaxPercent : AppConstants.defaultFederalTaxPercent
        let safeStateTax = stateTaxPercent.isFinite ? stateTaxPercent : AppConstants.defaultStateTaxPercent
        let safePayrollTax = payrollTaxPercent.isFinite ? payrollTaxPercent : AppConstants.defaultPayrollTaxPercent
        let safeRadius = geofenceRadiusMeters.isFinite ? geofenceRadiusMeters : AppConstants.defaultGeofenceRadiusMeters

        self.hourlyRate = max(AppConstants.minHourlyRate, min(AppConstants.maxHourlyRate, safeRate))
        self.overtimeModeRaw = overtimeMode.rawValue
        self.dailyOvertimeThresholdHours = max(1.0, min(24.0, safeDailyOT))
        self.doubleTimeThresholdHours = max(self.dailyOvertimeThresholdHours, min(24.0, safeDoubleOT))
        self.weeklyOvertimeThresholdHours = max(1.0, min(168.0, safeWeeklyOT))
        self.overtimeMultiplier = max(1.0, min(4.0, safeOTMult))
        self.doubleTimeMultiplier = max(self.overtimeMultiplier, min(5.0, safeDTMult))
        self.autoBreakEnabled = autoBreakEnabled
        self.autoBreakTriggerHours = max(1.0, min(24.0, safeTrigger))
        self.autoBreakMinutes = max(0, min(240, autoBreakMinutes))
        self.dailyExpenseStipend = max(0.0, safeStipend)
        self.payPeriodFrequencyRaw = payPeriodFrequency.rawValue
        self.payPeriodStartWeekdayRaw = payPeriodStartWeekday.rawValue
        self.payPeriodAnchorDate = payPeriodAnchorDate
        self.taxPresetRaw = taxPreset.rawValue
        self.federalTaxPercent = max(0.0, min(60.0, safeFedTax))
        self.stateTaxPercent = max(0.0, min(30.0, safeStateTax))
        self.payrollTaxPercent = max(0.0, min(30.0, safePayrollTax))
        self.geofenceEnabled = geofenceEnabled
        self.geofenceLocationName = geofenceLocationName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.geofenceLatitude = geofenceLatitude.flatMap { $0.isFinite ? $0 : nil }
        self.geofenceLongitude = geofenceLongitude.flatMap { $0.isFinite ? $0 : nil }
        self.geofenceRadiusMeters = max(AppConstants.minGeofenceRadiusMeters, min(AppConstants.maxGeofenceRadiusMeters, safeRadius))
        self.isArchived = isArchived
        self.isDemo = isDemo
        self.createdAt = createdAt
        self.shifts = shifts
    }

    public var overtimeMode: OvertimeRuleMode {
        get { OvertimeRuleMode(rawValue: overtimeModeRaw) ?? .dailyAndWeekly }
        set { overtimeModeRaw = newValue.rawValue }
    }

    public var payPeriodFrequency: PayPeriodFrequency {
        get { PayPeriodFrequency(rawValue: payPeriodFrequencyRaw) ?? .biWeekly }
        set { payPeriodFrequencyRaw = newValue.rawValue }
    }

    public var payPeriodStartWeekday: PeriodStartWeekday {
        get { PeriodStartWeekday(rawValue: payPeriodStartWeekdayRaw) ?? .monday }
        set { payPeriodStartWeekdayRaw = newValue.rawValue }
    }

    public var taxPreset: TaxFilingPreset {
        get { TaxFilingPreset(rawValue: taxPresetRaw) ?? .standardW2 }
        set { taxPresetRaw = newValue.rawValue }
    }

    public var totalTaxPercent: Double {
        min(AppConstants.maxTotalTaxPercent, max(0.0, federalTaxPercent + stateTaxPercent + payrollTaxPercent))
    }

    public var hasValidGeofenceCoordinates: Bool {
        guard let lat = geofenceLatitude, let lon = geofenceLongitude else { return false }
        return lat.isFinite && lon.isFinite && (-90.0...90.0).contains(lat) && (-180.0...180.0).contains(lon)
    }

    public static func sanitizeName(_ raw: String, locale: Locale = L10n.activeLocale) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? L10n.tr("Primary Job", locale: locale) : trimmed
    }
}
