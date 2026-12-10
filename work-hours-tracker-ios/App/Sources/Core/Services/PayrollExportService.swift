import Foundation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

public struct BreakIntervalBackupDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let shiftID: UUID
    public let startedAt: Date
    public let endedAt: Date?
    public let isPaid: Bool
    public let label: String

    public init(from model: BreakInterval) {
        self.id = model.id
        self.shiftID = model.shiftID
        self.startedAt = model.startedAt
        self.endedAt = model.endedAt
        self.isPaid = model.isPaid
        self.label = model.label
    }

    public init(
        id: UUID,
        shiftID: UUID,
        startedAt: Date,
        endedAt: Date?,
        isPaid: Bool,
        label: String
    ) {
        self.id = id
        self.shiftID = shiftID
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.isPaid = isPaid
        self.label = label
    }
}

public struct WorkShiftBackupDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let jobID: UUID
    public let clockInAt: Date
    public let clockOutAt: Date?
    public let isCompleted: Bool
    public let tipsAmount: Double
    public let bonusAmount: Double
    public let hourlyRateOverride: Double?
    public let manualUnpaidBreakMinutes: Int
    public let notes: String
    public let tagsCSV: String
    public let isDemo: Bool
    public let createdAt: Date
    public let breaks: [BreakIntervalBackupDTO]

    public init(from shift: WorkShift) {
        self.id = shift.id
        self.jobID = shift.job?.id ?? shift.jobID
        self.clockInAt = shift.clockInAt
        self.clockOutAt = shift.clockOutAt
        self.isCompleted = shift.isCompleted
        self.tipsAmount = shift.tipsAmount
        self.bonusAmount = shift.bonusAmount
        self.hourlyRateOverride = shift.hourlyRateOverride
        self.manualUnpaidBreakMinutes = shift.manualUnpaidBreakMinutes
        self.notes = shift.notes
        self.tagsCSV = shift.tagsCSV
        self.isDemo = shift.isDemo
        self.createdAt = shift.createdAt
        self.breaks = shift.sortedBreaks.map(BreakIntervalBackupDTO.init(from:))
    }

    public init(
        id: UUID,
        jobID: UUID,
        clockInAt: Date,
        clockOutAt: Date?,
        isCompleted: Bool,
        tipsAmount: Double = 0,
        bonusAmount: Double = 0,
        hourlyRateOverride: Double? = nil,
        manualUnpaidBreakMinutes: Int = 0,
        notes: String = "",
        tagsCSV: String = "",
        isDemo: Bool = false,
        createdAt: Date = Date(),
        breaks: [BreakIntervalBackupDTO] = []
    ) {
        self.id = id
        self.jobID = jobID
        self.clockInAt = clockInAt
        self.clockOutAt = clockOutAt
        self.isCompleted = isCompleted
        self.tipsAmount = tipsAmount
        self.bonusAmount = bonusAmount
        self.hourlyRateOverride = hourlyRateOverride
        self.manualUnpaidBreakMinutes = manualUnpaidBreakMinutes
        self.notes = notes
        self.tagsCSV = tagsCSV
        self.isDemo = isDemo
        self.createdAt = createdAt
        self.breaks = breaks
    }
}

public struct JobProfileBackupDTO: Codable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let employerName: String
    public let colorHex: String
    public let currencyCode: String
    public let hourlyRate: Double
    public let overtimeModeRaw: String
    public let dailyOvertimeThresholdHours: Double
    public let doubleTimeThresholdHours: Double
    public let weeklyOvertimeThresholdHours: Double
    public let overtimeMultiplier: Double
    public let doubleTimeMultiplier: Double
    public let autoBreakEnabled: Bool
    public let autoBreakTriggerHours: Double
    public let autoBreakMinutes: Int
    public let dailyExpenseStipend: Double
    public let payPeriodFrequencyRaw: String
    public let payPeriodStartWeekdayRaw: Int
    public let payPeriodAnchorDate: Date
    public let taxPresetRaw: String
    public let federalTaxPercent: Double
    public let stateTaxPercent: Double
    public let payrollTaxPercent: Double
    public let geofenceEnabled: Bool
    public let geofenceLocationName: String
    public let geofenceLatitude: Double?
    public let geofenceLongitude: Double?
    public let geofenceRadiusMeters: Double
    public let isArchived: Bool
    public let isDemo: Bool
    public let createdAt: Date

    public init(from job: JobProfile) {
        self.id = job.id
        self.name = job.name
        self.employerName = job.employerName
        self.colorHex = job.colorHex
        self.currencyCode = job.currencyCode
        self.hourlyRate = job.hourlyRate
        self.overtimeModeRaw = job.overtimeModeRaw
        self.dailyOvertimeThresholdHours = job.dailyOvertimeThresholdHours
        self.doubleTimeThresholdHours = job.doubleTimeThresholdHours
        self.weeklyOvertimeThresholdHours = job.weeklyOvertimeThresholdHours
        self.overtimeMultiplier = job.overtimeMultiplier
        self.doubleTimeMultiplier = job.doubleTimeMultiplier
        self.autoBreakEnabled = job.autoBreakEnabled
        self.autoBreakTriggerHours = job.autoBreakTriggerHours
        self.autoBreakMinutes = job.autoBreakMinutes
        self.dailyExpenseStipend = job.dailyExpenseStipend
        self.payPeriodFrequencyRaw = job.payPeriodFrequencyRaw
        self.payPeriodStartWeekdayRaw = job.payPeriodStartWeekdayRaw
        self.payPeriodAnchorDate = job.payPeriodAnchorDate
        self.taxPresetRaw = job.taxPresetRaw
        self.federalTaxPercent = job.federalTaxPercent
        self.stateTaxPercent = job.stateTaxPercent
        self.payrollTaxPercent = job.payrollTaxPercent
        self.geofenceEnabled = job.geofenceEnabled
        self.geofenceLocationName = job.geofenceLocationName
        self.geofenceLatitude = job.geofenceLatitude
        self.geofenceLongitude = job.geofenceLongitude
        self.geofenceRadiusMeters = job.geofenceRadiusMeters
        self.isArchived = job.isArchived
        self.isDemo = job.isDemo
        self.createdAt = job.createdAt
    }

    public init(
        id: UUID,
        name: String,
        employerName: String = "",
        colorHex: String = JobColorPalette.ledgerTeal.rawValue,
        currencyCode: String = "USD",
        hourlyRate: Double = AppConstants.defaultHourlyRate,
        overtimeModeRaw: String = OvertimeRuleMode.dailyAndWeekly.rawValue,
        dailyOvertimeThresholdHours: Double = AppConstants.defaultDailyOTThresholdHours,
        doubleTimeThresholdHours: Double = AppConstants.defaultDoubleTimeThresholdHours,
        weeklyOvertimeThresholdHours: Double = AppConstants.defaultWeeklyOTThresholdHours,
        overtimeMultiplier: Double = AppConstants.defaultOTMultiplier,
        doubleTimeMultiplier: Double = AppConstants.defaultDoubleTimeMultiplier,
        autoBreakEnabled: Bool = false,
        autoBreakTriggerHours: Double = AppConstants.defaultAutoBreakTriggerHours,
        autoBreakMinutes: Int = AppConstants.defaultAutoBreakMinutes,
        dailyExpenseStipend: Double = 0,
        payPeriodFrequencyRaw: String = PayPeriodFrequency.biWeekly.rawValue,
        payPeriodStartWeekdayRaw: Int = PeriodStartWeekday.monday.rawValue,
        payPeriodAnchorDate: Date = Date(),
        taxPresetRaw: String = TaxFilingPreset.standardW2.rawValue,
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
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.employerName = employerName
        self.colorHex = colorHex
        self.currencyCode = currencyCode
        self.hourlyRate = hourlyRate
        self.overtimeModeRaw = overtimeModeRaw
        self.dailyOvertimeThresholdHours = dailyOvertimeThresholdHours
        self.doubleTimeThresholdHours = doubleTimeThresholdHours
        self.weeklyOvertimeThresholdHours = weeklyOvertimeThresholdHours
        self.overtimeMultiplier = overtimeMultiplier
        self.doubleTimeMultiplier = doubleTimeMultiplier
        self.autoBreakEnabled = autoBreakEnabled
        self.autoBreakTriggerHours = autoBreakTriggerHours
        self.autoBreakMinutes = autoBreakMinutes
        self.dailyExpenseStipend = dailyExpenseStipend
        self.payPeriodFrequencyRaw = payPeriodFrequencyRaw
        self.payPeriodStartWeekdayRaw = payPeriodStartWeekdayRaw
        self.payPeriodAnchorDate = payPeriodAnchorDate
        self.taxPresetRaw = taxPresetRaw
        self.federalTaxPercent = federalTaxPercent
        self.stateTaxPercent = stateTaxPercent
        self.payrollTaxPercent = payrollTaxPercent
        self.geofenceEnabled = geofenceEnabled
        self.geofenceLocationName = geofenceLocationName
        self.geofenceLatitude = geofenceLatitude
        self.geofenceLongitude = geofenceLongitude
        self.geofenceRadiusMeters = geofenceRadiusMeters
        self.isArchived = isArchived
        self.isDemo = isDemo
        self.createdAt = createdAt
    }
}

public struct ShiftLedgerBackupArchive: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let jobCount: Int
    public let shiftCount: Int
    public let jobs: [JobProfileBackupDTO]
    public let shifts: [WorkShiftBackupDTO]

    public init(
        schemaVersion: Int = 1,
        exportedAt: Date = Date(),
        jobs: [JobProfileBackupDTO],
        shifts: [WorkShiftBackupDTO]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.jobCount = jobs.count
        self.shiftCount = shifts.count
        self.jobs = jobs
        self.shifts = shifts
    }
}

public struct DecodedPayrollBackup: Hashable, Sendable {
    public let exportedAt: Date
    public let jobs: [JobProfileBackupDTO]
    public let shifts: [WorkShiftBackupDTO]

    public init(exportedAt: Date, jobs: [JobProfileBackupDTO], shifts: [WorkShiftBackupDTO]) {
        self.exportedAt = exportedAt
        self.jobs = jobs
        self.shifts = shifts
    }
}

public enum PayrollExportError: Error, LocalizedError {
    case invalidBackupFormat
    case noShiftsToExport

    public var errorDescription: String? {
        switch self {
        case .invalidBackupFormat:
            return L10n.tr("The selected file is not a valid ShiftLedger JSON backup.")
        case .noShiftsToExport:
            return L10n.tr("There are no completed shifts available to export for this selection.")
        }
    }
}

public enum PayrollExportService {
    private static func makeISOFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }

    // MARK: - CSV Export (RFC-4180 + Formula Injection Protection)

    public static func makeCSVString(
        jobs: [JobProfile],
        shifts: [WorkShift],
        splitOvernightAtMidnight: Bool = true,
        locale: Locale = L10n.activeLocale
    ) -> String {
        let isoFormatter = makeISOFormatter()
        let jobsByID = Dictionary(grouping: jobs, by: \.id).compactMapValues(\.first)

        // Precompute breakdowns per job so weekly/daily OT columns are exact
        var breakdownsByShiftID: [UUID: ShiftPayBreakdown] = [:]
        let shiftsByJobID = Dictionary(grouping: shifts) { $0.job?.id ?? $0.jobID }
        for (jobID, jobShifts) in shiftsByJobID {
            let job = jobsByID[jobID]
            let config = job.map(PayrollJobConfig.init(from:)) ?? PayrollJobConfig()
            let inputs = jobShifts.map(PayrollShiftInput.init(from:))
            let summary = PayrollCalculator.calculatePayroll(
                shifts: inputs,
                job: config,
                window: nil,
                splitOvernightAtMidnight: splitOvernightAtMidnight
            )
            for (sid, bd) in summary.shiftBreakdownsByID {
                breakdownsByShiftID[sid] = bd
            }
        }

        let headers = [
            "Shift ID",
            "Job Name",
            "Employer",
            "Clock In",
            "Clock Out",
            "Gross Span (h)",
            "Unpaid Break (min)",
            "Worked Hours",
            "Regular Hours",
            "OT 1.5x Hours",
            "DT 2.0x Hours",
            "Hourly Rate",
            "Regular Pay",
            "OT Pay",
            "DT Pay",
            "Tips",
            "Bonus",
            "Daily Stipend",
            "Gross Pay",
            "Est. Tax",
            "Est. Net Pay",
            "Currency",
            "Tags",
            "Notes"
        ]

        var rows: [String] = [headers.joined(separator: ",")]
        let sortedShifts = shifts.sorted { $0.clockInAt > $1.clockInAt }
        rows.reserveCapacity(sortedShifts.count + 1)

        for shift in sortedShifts {
            let job = shift.job ?? jobsByID[shift.jobID]
            let jobConfig = job.map(PayrollJobConfig.init(from:)) ?? PayrollJobConfig()
            let bd = breakdownsByShiftID[shift.id] ?? PayrollCalculator.singleShiftBreakdown(
                PayrollShiftInput(from: shift),
                job: jobConfig,
                splitOvernightAtMidnight: splitOvernightAtMidnight
            )
            let grossSpanHours = bd.breakBreakdown.grossSpanSeconds / 3600.0

            let fields: [(value: String, isText: Bool)] = [
                (shift.id.uuidString, false),
                (job?.name ?? L10n.tr("Primary Job", locale: locale), true),
                (job?.employerName ?? "", true),
                (isoFormatter.string(from: shift.clockInAt), false),
                (shift.clockOutAt.map { isoFormatter.string(from: $0) } ?? "", false),
                (String(format: "%.2f", grossSpanHours), false),
                ("\(bd.breakBreakdown.totalUnpaidBreakMinutes)", false),
                (String(format: "%.2f", bd.totalWorkedHours), false),
                (String(format: "%.2f", bd.regularHours), false),
                (String(format: "%.2f", bd.overtime15Hours), false),
                (String(format: "%.2f", bd.doubleTime20Hours), false),
                (String(format: "%.2f", bd.effectiveRate), false),
                (String(format: "%.2f", bd.regularPay), false),
                (String(format: "%.2f", bd.overtimePay), false),
                (String(format: "%.2f", bd.doubleTimePay), false),
                (String(format: "%.2f", bd.tipsAmount), false),
                (String(format: "%.2f", bd.bonusAmount), false),
                (String(format: "%.2f", bd.stipendAmount), false),
                (String(format: "%.2f", bd.grossPay), false),
                (String(format: "%.2f", bd.estimatedTax), false),
                (String(format: "%.2f", bd.estimatedNetPay), false),
                (job?.currencyCode ?? "USD", true),
                (shift.tagsCSV, true),
                (shift.notes, true)
            ]

            let row = fields
                .map { csvEscape($0.value, guardFormula: $0.isText) }
                .joined(separator: ",")
            rows.append(row)
        }

        return rows.joined(separator: "\n")
    }

    public static func writeCSVFile(
        jobs: [JobProfile],
        shifts: [WorkShift],
        splitOvernightAtMidnight: Bool = true,
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        guard !shifts.isEmpty else {
            throw PayrollExportError.noShiftsToExport
        }
        let csv = makeCSVString(
            jobs: jobs,
            shifts: shifts,
            splitOvernightAtMidnight: splitOvernightAtMidnight,
            locale: locale
        )
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ShiftLedger-Timesheet-\(fileDateStamp()).csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: - Lossless JSON Backup & UUID-Deduplicated Restore

    public static func makeJSONData(jobs: [JobProfile], shifts: [WorkShift]) throws -> Data {
        let sortedJobs = jobs.sorted { $0.createdAt < $1.createdAt }
        let sortedShifts = shifts.sorted { $0.clockInAt > $1.clockInAt }
        let archive = ShiftLedgerBackupArchive(
            jobs: sortedJobs.map(JobProfileBackupDTO.init(from:)),
            shifts: sortedShifts.map(WorkShiftBackupDTO.init(from:))
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    public static func writeJSONFile(jobs: [JobProfile], shifts: [WorkShift]) throws -> URL {
        let data = try makeJSONData(jobs: jobs, shifts: shifts)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ShiftLedger-Backup-\(fileDateStamp()).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    public static func decodeJSONBackup(_ data: Data) throws -> DecodedPayrollBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        guard let archive = try? decoder.decode(ShiftLedgerBackupArchive.self, from: data) else {
            throw PayrollExportError.invalidBackupFormat
        }

        var seenJobIDs = Set<UUID>()
        var cleanJobs: [JobProfileBackupDTO] = []
        cleanJobs.reserveCapacity(archive.jobs.count)

        for raw in archive.jobs {
            guard seenJobIDs.insert(raw.id).inserted else { continue }
            guard raw.hourlyRate.isFinite, raw.hourlyRate >= 0 else { continue }

            let otMode = OvertimeRuleMode(rawValue: raw.overtimeModeRaw) ?? .dailyAndWeekly
            let freq = PayPeriodFrequency(rawValue: raw.payPeriodFrequencyRaw) ?? .biWeekly
            let weekday = PeriodStartWeekday(rawValue: raw.payPeriodStartWeekdayRaw) ?? .monday
            let taxPreset = TaxFilingPreset(rawValue: raw.taxPresetRaw) ?? .standardW2

            cleanJobs.append(
                JobProfileBackupDTO(
                    id: raw.id,
                    name: JobProfile.sanitizeName(raw.name),
                    employerName: raw.employerName.trimmingCharacters(in: .whitespacesAndNewlines),
                    colorHex: raw.colorHex,
                    currencyCode: raw.currencyCode.isEmpty ? "USD" : raw.currencyCode.uppercased(),
                    hourlyRate: min(AppConstants.maxHourlyRate, max(0, raw.hourlyRate)),
                    overtimeModeRaw: otMode.rawValue,
                    dailyOvertimeThresholdHours: max(1.0, min(24.0, raw.dailyOvertimeThresholdHours)),
                    doubleTimeThresholdHours: max(1.0, min(24.0, raw.doubleTimeThresholdHours)),
                    weeklyOvertimeThresholdHours: max(1.0, min(168.0, raw.weeklyOvertimeThresholdHours)),
                    overtimeMultiplier: max(1.0, min(4.0, raw.overtimeMultiplier)),
                    doubleTimeMultiplier: max(1.0, min(5.0, raw.doubleTimeMultiplier)),
                    autoBreakEnabled: raw.autoBreakEnabled,
                    autoBreakTriggerHours: max(1.0, min(24.0, raw.autoBreakTriggerHours)),
                    autoBreakMinutes: max(0, min(240, raw.autoBreakMinutes)),
                    dailyExpenseStipend: max(0.0, raw.dailyExpenseStipend),
                    payPeriodFrequencyRaw: freq.rawValue,
                    payPeriodStartWeekdayRaw: weekday.rawValue,
                    payPeriodAnchorDate: raw.payPeriodAnchorDate,
                    taxPresetRaw: taxPreset.rawValue,
                    federalTaxPercent: max(0.0, min(60.0, raw.federalTaxPercent)),
                    stateTaxPercent: max(0.0, min(30.0, raw.stateTaxPercent)),
                    payrollTaxPercent: max(0.0, min(30.0, raw.payrollTaxPercent)),
                    geofenceEnabled: raw.geofenceEnabled,
                    geofenceLocationName: raw.geofenceLocationName.trimmingCharacters(in: .whitespacesAndNewlines),
                    geofenceLatitude: raw.geofenceLatitude,
                    geofenceLongitude: raw.geofenceLongitude,
                    geofenceRadiusMeters: max(AppConstants.minGeofenceRadiusMeters, min(AppConstants.maxGeofenceRadiusMeters, raw.geofenceRadiusMeters)),
                    isArchived: raw.isArchived,
                    isDemo: raw.isDemo,
                    createdAt: raw.createdAt
                )
            )
        }

        var seenShiftIDs = Set<UUID>()
        var cleanShifts: [WorkShiftBackupDTO] = []
        cleanShifts.reserveCapacity(archive.shifts.count)

        for raw in archive.shifts {
            guard seenShiftIDs.insert(raw.id).inserted else { continue }
            guard raw.tipsAmount.isFinite, raw.bonusAmount.isFinite else { continue }

            var seenBreakIDs = Set<UUID>()
            var cleanBreaks: [BreakIntervalBackupDTO] = []
            for br in raw.breaks {
                guard seenBreakIDs.insert(br.id).inserted else { continue }
                let safeEnded = br.endedAt.map { $0 >= br.startedAt ? $0 : br.startedAt }
                cleanBreaks.append(
                    BreakIntervalBackupDTO(
                        id: br.id,
                        shiftID: raw.id,
                        startedAt: br.startedAt,
                        endedAt: safeEnded,
                        isPaid: br.isPaid,
                        label: br.label.trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                )
            }

            let safeOut = raw.clockOutAt.map { $0 >= raw.clockInAt ? $0 : raw.clockInAt }
            cleanShifts.append(
                WorkShiftBackupDTO(
                    id: raw.id,
                    jobID: raw.jobID,
                    clockInAt: raw.clockInAt,
                    clockOutAt: safeOut,
                    isCompleted: raw.isCompleted,
                    tipsAmount: max(0.0, raw.tipsAmount),
                    bonusAmount: max(0.0, raw.bonusAmount),
                    hourlyRateOverride: raw.hourlyRateOverride.map { max(0.0, $0) },
                    manualUnpaidBreakMinutes: max(0, raw.manualUnpaidBreakMinutes),
                    notes: raw.notes.trimmingCharacters(in: .whitespacesAndNewlines),
                    tagsCSV: raw.tagsCSV.trimmingCharacters(in: .whitespacesAndNewlines),
                    isDemo: raw.isDemo,
                    createdAt: raw.createdAt,
                    breaks: cleanBreaks
                )
            )
        }

        return DecodedPayrollBackup(exportedAt: archive.exportedAt, jobs: cleanJobs, shifts: cleanShifts)
    }

    @MainActor
    @discardableResult
    public static func restore(
        _ backup: DecodedPayrollBackup,
        into context: ModelContext
    ) -> (jobsInserted: Int, shiftsInserted: Int, breaksInserted: Int) {
        let existingJobs = (try? context.fetch(FetchDescriptor<JobProfile>())) ?? []
        var jobsByID = Dictionary(grouping: existingJobs, by: \.id).compactMapValues(\.first)

        let existingShifts = (try? context.fetch(FetchDescriptor<WorkShift>())) ?? []
        let existingShiftIDs = Set(existingShifts.map(\.id))

        var jobsInserted = 0
        var shiftsInserted = 0
        var breaksInserted = 0

        for dto in backup.jobs where jobsByID[dto.id] == nil {
            let job = JobProfile(
                id: dto.id,
                name: dto.name,
                employerName: dto.employerName,
                colorHex: dto.colorHex,
                currencyCode: dto.currencyCode,
                hourlyRate: dto.hourlyRate,
                overtimeMode: OvertimeRuleMode(rawValue: dto.overtimeModeRaw) ?? .dailyAndWeekly,
                dailyOvertimeThresholdHours: dto.dailyOvertimeThresholdHours,
                doubleTimeThresholdHours: dto.doubleTimeThresholdHours,
                weeklyOvertimeThresholdHours: dto.weeklyOvertimeThresholdHours,
                overtimeMultiplier: dto.overtimeMultiplier,
                doubleTimeMultiplier: dto.doubleTimeMultiplier,
                autoBreakEnabled: dto.autoBreakEnabled,
                autoBreakTriggerHours: dto.autoBreakTriggerHours,
                autoBreakMinutes: dto.autoBreakMinutes,
                dailyExpenseStipend: dto.dailyExpenseStipend,
                payPeriodFrequency: PayPeriodFrequency(rawValue: dto.payPeriodFrequencyRaw) ?? .biWeekly,
                payPeriodStartWeekday: PeriodStartWeekday(rawValue: dto.payPeriodStartWeekdayRaw) ?? .monday,
                payPeriodAnchorDate: dto.payPeriodAnchorDate,
                taxPreset: TaxFilingPreset(rawValue: dto.taxPresetRaw) ?? .standardW2,
                federalTaxPercent: dto.federalTaxPercent,
                stateTaxPercent: dto.stateTaxPercent,
                payrollTaxPercent: dto.payrollTaxPercent,
                geofenceEnabled: dto.geofenceEnabled,
                geofenceLocationName: dto.geofenceLocationName,
                geofenceLatitude: dto.geofenceLatitude,
                geofenceLongitude: dto.geofenceLongitude,
                geofenceRadiusMeters: dto.geofenceRadiusMeters,
                isArchived: dto.isArchived,
                isDemo: dto.isDemo,
                createdAt: dto.createdAt
            )
            context.insert(job)
            jobsByID[job.id] = job
            jobsInserted += 1
        }

        for dto in backup.shifts where !existingShiftIDs.contains(dto.id) {
            let ownerJob: JobProfile
            if let matched = jobsByID[dto.jobID] {
                ownerJob = matched
            } else {
                let fallback = JobProfile(
                    id: dto.jobID,
                    name: L10n.tr("Restored Job"),
                    isDemo: dto.isDemo
                )
                context.insert(fallback)
                jobsByID[fallback.id] = fallback
                ownerJob = fallback
                jobsInserted += 1
            }

            let shift = WorkShift(
                id: dto.id,
                jobID: ownerJob.id,
                clockInAt: dto.clockInAt,
                clockOutAt: dto.clockOutAt,
                isCompleted: dto.isCompleted,
                tipsAmount: dto.tipsAmount,
                bonusAmount: dto.bonusAmount,
                hourlyRateOverride: dto.hourlyRateOverride,
                manualUnpaidBreakMinutes: dto.manualUnpaidBreakMinutes,
                notes: dto.notes,
                tagsCSV: dto.tagsCSV,
                isDemo: dto.isDemo,
                createdAt: dto.createdAt,
                job: ownerJob
            )
            context.insert(shift)

            var restoredBreaks: [BreakInterval] = []
            restoredBreaks.reserveCapacity(dto.breaks.count)
            for brDTO in dto.breaks {
                let br = BreakInterval(
                    id: brDTO.id,
                    shiftID: shift.id,
                    startedAt: brDTO.startedAt,
                    endedAt: brDTO.endedAt,
                    isPaid: brDTO.isPaid,
                    label: brDTO.label,
                    shift: shift
                )
                restoredBreaks.append(br)
                context.insert(br)
                breaksInserted += 1
            }
            shift.breaks = restoredBreaks
            ownerJob.shifts.append(shift)
            shiftsInserted += 1
        }

        try? context.save()
        return (jobsInserted, shiftsInserted, breaksInserted)
    }

    // MARK: - Multi-Page Payroll Timesheet PDF

    public static func makeTimesheetPDFData(
        job: JobProfile,
        shifts: [WorkShift],
        summary: PeriodPayrollSummary,
        periodTitle: String,
        locale: Locale = L10n.activeLocale
    ) -> Data {
        #if canImport(UIKit)
        let sorted = shifts.sorted { $0.clockInAt < $1.clockInAt }
        let generatedText = formatDateTime(Date(), locale: locale)

        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 36
        let contentWidth = pageRect.width - margin * 2
        let footerTopY = pageRect.height - 48
        let maxContentY = footerTopY - 12

        let brandTealDark = UIColor(red: 11 / 255, green: 79 / 255, blue: 74 / 255, alpha: 1)
        let softTeal = UIColor(red: 240 / 255, green: 253 / 255, blue: 250 / 255, alpha: 1)
        let slatePrimary = UIColor(red: 15 / 255, green: 23 / 255, blue: 42 / 255, alpha: 1)
        let slateSecondary = UIColor(red: 71 / 255, green: 85 / 255, blue: 105 / 255, alpha: 1)
        let slateTertiary = UIColor(red: 100 / 255, green: 116 / 255, blue: 139 / 255, alpha: 1)
        let cardSurface = UIColor(red: 248 / 255, green: 250 / 255, blue: 252 / 255, alpha: 1)
        let borderGray = UIColor(red: 226 / 255, green: 232 / 255, blue: 240 / 255, alpha: 1)
        let accentTeal = UIColor(red: 15 / 255, green: 118 / 255, blue: 110 / 255, alpha: 1)
        let amberAccent = UIColor(red: 217 / 255, green: 119 / 255, blue: 6 / 255, alpha: 1)

        let leftStyle = NSMutableParagraphStyle()
        leftStyle.alignment = .left
        leftStyle.lineBreakMode = .byTruncatingTail

        let leftWrapStyle = NSMutableParagraphStyle()
        leftWrapStyle.alignment = .left
        leftWrapStyle.lineBreakMode = .byWordWrapping

        let rightStyle = NSMutableParagraphStyle()
        rightStyle.alignment = .right
        rightStyle.lineBreakMode = .byTruncatingTail

        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextCreator as String: AppConstants.appName,
            kCGPDFContextTitle as String: L10n.tr("ShiftLedger Payroll Timesheet", locale: locale)
        ]

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)

        return renderer.pdfData { context in
            var pageNumber = 0
            var cursorY: CGFloat = margin

            func drawFooter(on cgContext: CGContext) {
                cgContext.saveGState()
                cgContext.setStrokeColor(borderGray.cgColor)
                cgContext.setLineWidth(0.75)
                cgContext.move(to: CGPoint(x: margin, y: footerTopY))
                cgContext.addLine(to: CGPoint(x: margin + contentWidth, y: footerTopY))
                cgContext.strokePath()
                cgContext.restoreGState()

                let notice = L10n.tr(
                    "Generated on-device by ShiftLedger · Informational payroll timesheet & tax estimate.",
                    locale: locale
                )
                let noticeAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.0, weight: .regular),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                notice.draw(in: CGRect(x: margin, y: footerTopY + 9, width: contentWidth - 84, height: 14), withAttributes: noticeAttrs)

                let pageLabel = L10n.tr("Page %lld", locale: locale, arguments: [pageNumber])
                let pageAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 8.5, weight: .medium),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: rightStyle
                ]
                pageLabel.draw(in: CGRect(x: margin + contentWidth - 84, y: footerTopY + 9, width: 84, height: 14), withAttributes: pageAttrs)
            }

            func beginPage(isContinuation: Bool) {
                if pageNumber > 0 {
                    drawFooter(on: context.cgContext)
                }
                context.beginPage()
                pageNumber += 1

                if isContinuation {
                    let barRect = CGRect(x: margin, y: margin, width: contentWidth, height: 28)
                    let path = UIBezierPath(roundedRect: barRect, cornerRadius: 8)
                    brandTealDark.setFill()
                    path.fill()

                    let titleAttrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 10.2, weight: .bold),
                        .foregroundColor: UIColor.white,
                        .paragraphStyle: leftStyle
                    ]
                    "\(AppConstants.appName) · \(job.name) · \(periodTitle)".draw(
                        in: CGRect(x: margin + 12, y: margin + 7, width: contentWidth - 140, height: 15),
                        withAttributes: titleAttrs
                    )

                    let dateAttrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 9.0, weight: .medium),
                        .foregroundColor: UIColor.white.withAlphaComponent(0.9),
                        .paragraphStyle: rightStyle
                    ]
                    generatedText.draw(
                        in: CGRect(x: margin + contentWidth - 128, y: margin + 8, width: 116, height: 14),
                        withAttributes: dateAttrs
                    )
                    cursorY = barRect.maxY + 14
                } else {
                    cursorY = margin
                }
            }

            func ensureSpace(_ heightNeeded: CGFloat, onPageBreak: (() -> Void)? = nil) {
                if cursorY + heightNeeded > maxContentY {
                    beginPage(isContinuation: true)
                    onPageBreak?()
                }
            }

            func drawKPICard(
                rect: CGRect,
                title: String,
                value: String,
                subtitle: String,
                fillColor: UIColor = cardSurface,
                valueColor: UIColor = slatePrimary
            ) {
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 10)
                fillColor.setFill()
                path.fill()
                borderGray.setStroke()
                path.lineWidth = 0.8
                path.stroke()

                let titleAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.5, weight: .semibold),
                    .foregroundColor: slateSecondary,
                    .paragraphStyle: leftStyle
                ]
                title.draw(in: CGRect(x: rect.minX + 10, y: rect.minY + 9, width: rect.width - 20, height: 12), withAttributes: titleAttrs)

                let valueAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 15.0, weight: .bold),
                    .foregroundColor: valueColor,
                    .paragraphStyle: leftStyle
                ]
                value.draw(in: CGRect(x: rect.minX + 10, y: rect.minY + 24, width: rect.width - 20, height: 21), withAttributes: valueAttrs)

                let subAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 8.0, weight: .medium),
                    .foregroundColor: slateTertiary,
                    .paragraphStyle: leftStyle
                ]
                subtitle.draw(in: CGRect(x: rect.minX + 10, y: rect.minY + 47, width: rect.width - 20, height: 13), withAttributes: subAttrs)
            }

            beginPage(isContinuation: false)

            // 1. Header Banner
            let headerRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 86)
            let headerPath = UIBezierPath(roundedRect: headerRect, cornerRadius: 12)
            brandTealDark.setFill()
            headerPath.fill()

            let brandAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 20, weight: .bold),
                .foregroundColor: UIColor.white,
                .paragraphStyle: leftStyle
            ]
            AppConstants.appName.draw(in: CGRect(x: margin + 16, y: cursorY + 12, width: 250, height: 25), withAttributes: brandAttrs)

            let subtitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92),
                .paragraphStyle: leftStyle
            ]
            L10n.tr("Payroll & Shift Timesheet", locale: locale).draw(
                in: CGRect(x: margin + 16, y: cursorY + 39, width: 280, height: 16),
                withAttributes: subtitleAttrs
            )

            let rateStr = PayrollFormatting.currency(job.hourlyRate, currencyCode: job.currencyCode, locale: locale)
            let employerPart = job.employerName.isEmpty ? rateStr + "/h" : "\(job.employerName) · \(rateStr)/h"
            let jobLine = "\(job.name) · \(employerPart)"
            let jobLineAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 9.5, weight: .semibold),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92),
                .paragraphStyle: leftStyle
            ]
            jobLine.draw(in: CGRect(x: margin + 16, y: cursorY + 58, width: 320, height: 14), withAttributes: jobLineAttrs)

            let metaAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 9.2, weight: .medium),
                .foregroundColor: UIColor.white.withAlphaComponent(0.92),
                .paragraphStyle: rightStyle
            ]
            periodTitle.draw(
                in: CGRect(x: margin + contentWidth - 210, y: cursorY + 16, width: 194, height: 15),
                withAttributes: metaAttrs
            )
            L10n.tr("Generated %@", locale: locale, arguments: [generatedText]).draw(
                in: CGRect(x: margin + contentWidth - 210, y: cursorY + 36, width: 194, height: 15),
                withAttributes: metaAttrs
            )

            cursorY = headerRect.maxY + 14

            // 2. KPI Summary Cards
            let cardGap: CGFloat = 10
            let kpiWidth = (contentWidth - cardGap * 3) / 4
            let kpiHeight: CGFloat = 68

            drawKPICard(
                rect: CGRect(x: margin, y: cursorY, width: kpiWidth, height: kpiHeight),
                title: L10n.tr("Total Hours", locale: locale),
                value: PayrollFormatting.decimalHours(summary.totalWorkedHours, locale: locale),
                subtitle: L10n.tr("Reg %.1fh · OT %.1fh", locale: locale, arguments: [summary.regularHours, summary.totalOvertimeHours]),
                fillColor: softTeal,
                valueColor: accentTeal
            )
            drawKPICard(
                rect: CGRect(x: margin + (kpiWidth + cardGap), y: cursorY, width: kpiWidth, height: kpiHeight),
                title: L10n.tr("Gross Pay", locale: locale),
                value: PayrollFormatting.currency(summary.grossPay, currencyCode: job.currencyCode, locale: locale),
                subtitle: L10n.tr("%lld shifts logged", locale: locale, arguments: [sorted.count])
            )
            drawKPICard(
                rect: CGRect(x: margin + (kpiWidth + cardGap) * 2, y: cursorY, width: kpiWidth, height: kpiHeight),
                title: L10n.tr("Est. Withholding", locale: locale),
                value: PayrollFormatting.currency(summary.estimatedTax, currencyCode: job.currencyCode, locale: locale),
                subtitle: String(format: "%.1f%% %@", locale: locale, job.totalTaxPercent, L10n.tr("eff. rate", locale: locale)),
                valueColor: amberAccent
            )
            drawKPICard(
                rect: CGRect(x: margin + (kpiWidth + cardGap) * 3, y: cursorY, width: kpiWidth, height: kpiHeight),
                title: L10n.tr("Est. Net Pay", locale: locale),
                value: PayrollFormatting.currency(summary.estimatedNetPay, currencyCode: job.currencyCode, locale: locale),
                subtitle: L10n.tr("Tips + Stipend incl.", locale: locale),
                fillColor: softTeal,
                valueColor: accentTeal
            )

            cursorY += kpiHeight + 12

            // 3. Pay Rule & Breakdown Strip
            let metaBoxRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 34)
            let metaBoxPath = UIBezierPath(roundedRect: metaBoxRect, cornerRadius: 8)
            cardSurface.setFill()
            metaBoxPath.fill()
            borderGray.setStroke()
            metaBoxPath.lineWidth = 0.7
            metaBoxPath.stroke()

            let tipsStr = PayrollFormatting.currency(summary.tipsTotal + summary.bonusTotal, currencyCode: job.currencyCode, locale: locale)
            let stipendStr = PayrollFormatting.currency(summary.stipendTotal, currencyCode: job.currencyCode, locale: locale)
            let stripText = "\(job.payPeriodFrequency.localizedTitle(locale: locale)) (\(job.payPeriodStartWeekday.shortLabel(locale: locale))) · \(job.overtimeMode.localizedTitle(locale: locale)) · \(L10n.tr("Tips/Bonus", locale: locale)): \(tipsStr) · \(L10n.tr("Stipend", locale: locale)): \(stipendStr)"
            let stripAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 8.6, weight: .semibold),
                .foregroundColor: slateSecondary,
                .paragraphStyle: leftStyle
            ]
            stripText.draw(in: CGRect(x: margin + 12, y: cursorY + 10, width: contentWidth - 24, height: 15), withAttributes: stripAttrs)

            cursorY = metaBoxRect.maxY + 16

            // 4. Paginated Shift Log Table
            let columns: [(title: String, width: CGFloat, alignRight: Bool)] = [
                (L10n.tr("Date", locale: locale), 78, false),
                (L10n.tr("Clock In – Out", locale: locale), 124, false),
                (L10n.tr("Break", locale: locale), 52, true),
                (L10n.tr("Hours", locale: locale), 58, true),
                (L10n.tr("OT", locale: locale), 52, true),
                (L10n.tr("Tips/Extra", locale: locale), 76, true),
                (L10n.tr("Gross", locale: locale), contentWidth - 440, true)
            ]

            func drawTableHeader() {
                let headerH: CGFloat = 24
                let rect = CGRect(x: margin, y: cursorY, width: contentWidth, height: headerH)
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 6)
                softTeal.setFill()
                path.fill()

                var x = margin + 6
                for (index, col) in columns.enumerated() {
                    let padRight: CGFloat = (index == columns.count - 1) ? 10 : 6
                    let cellW = max(20, col.width - padRight)
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 8.5, weight: .bold),
                        .foregroundColor: brandTealDark,
                        .paragraphStyle: col.alignRight ? rightStyle : leftStyle
                    ]
                    col.title.draw(in: CGRect(x: x, y: cursorY + 6, width: cellW, height: 13), withAttributes: attrs)
                    x += col.width
                }
                cursorY += headerH + 2
            }

            let sectionTitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12, weight: .bold),
                .foregroundColor: slatePrimary,
                .paragraphStyle: leftStyle
            ]

            ensureSpace(64)
            L10n.tr("Shift Entries", locale: locale).draw(
                in: CGRect(x: margin, y: cursorY, width: contentWidth, height: 16),
                withAttributes: sectionTitleAttrs
            )
            cursorY += 20
            drawTableHeader()

            let jobConfig = PayrollJobConfig(from: job)

            if sorted.isEmpty {
                let emptyAttrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 9.5, weight: .regular),
                    .foregroundColor: slateSecondary,
                    .paragraphStyle: leftStyle
                ]
                L10n.tr("No completed shifts recorded in this pay period.", locale: locale).draw(
                    in: CGRect(x: margin + 6, y: cursorY + 6, width: contentWidth - 12, height: 15),
                    withAttributes: emptyAttrs
                )
                cursorY += 26
            } else {
                for (index, shift) in sorted.enumerated() {
                    let rowH: CGFloat = 22
                    ensureSpace(rowH) {
                        drawTableHeader()
                    }
                    let rowRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: rowH)
                    if index % 2 == 1 {
                        cardSurface.setFill()
                        UIRectFill(rowRect)
                    }

                    let bd = summary.shiftBreakdownsByID[shift.id] ?? PayrollCalculator.singleShiftBreakdown(
                        PayrollShiftInput(from: shift),
                        job: jobConfig
                    )
                    let dateStr = formatDateOnly(shift.clockInAt, locale: locale)
                    let inOutStr = "\(formatTimeOnly(shift.clockInAt, locale: locale)) – \(shift.clockOutAt.map { formatTimeOnly($0, locale: locale) } ?? L10n.tr("Active", locale: locale))"
                    let breakStr = "\(bd.breakBreakdown.totalUnpaidBreakMinutes)m"
                    let hoursStr = String(format: "%.2f", locale: locale, bd.totalWorkedHours)
                    let otStr = bd.totalOvertimeHours > 0 ? String(format: "%.2f", locale: locale, bd.totalOvertimeHours) : "—"
                    let extraAmount = bd.tipsAmount + bd.bonusAmount + bd.stipendAmount
                    let extraStr = extraAmount > 0 ? PayrollFormatting.currency(extraAmount, currencyCode: job.currencyCode, locale: locale) : "—"
                    let grossStr = PayrollFormatting.currency(bd.grossPay, currencyCode: job.currencyCode, locale: locale)

                    let rowValues = [dateStr, inOutStr, breakStr, hoursStr, otStr, extraStr, grossStr]
                    var x = margin + 6
                    for (colIndex, col) in columns.enumerated() {
                        let padRight: CGFloat = (colIndex == columns.count - 1) ? 10 : 6
                        let cellW = max(20, col.width - padRight)
                        let isOT = colIndex == 4 && bd.totalOvertimeHours > 0
                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: (colIndex >= 2)
                                ? UIFont.monospacedDigitSystemFont(ofSize: 8.6, weight: (colIndex == 6 || isOT) ? .semibold : .regular)
                                : UIFont.systemFont(ofSize: 8.5, weight: .regular),
                            .foregroundColor: isOT ? amberAccent : (colIndex == 6 ? slatePrimary : slateSecondary),
                            .paragraphStyle: col.alignRight ? rightStyle : leftStyle
                        ]
                        rowValues[colIndex].draw(in: CGRect(x: x, y: cursorY + 5, width: cellW, height: 13), withAttributes: attrs)
                        x += col.width
                    }

                    let cg = context.cgContext
                    cg.saveGState()
                    cg.setStrokeColor(borderGray.cgColor)
                    cg.setLineWidth(0.5)
                    cg.move(to: CGPoint(x: margin, y: rowRect.maxY))
                    cg.addLine(to: CGPoint(x: margin + contentWidth, y: rowRect.maxY))
                    cg.strokePath()
                    cg.restoreGState()

                    cursorY += rowH
                }
            }

            // 5. Disclaimer Box
            cursorY += 16
            ensureSpace(64)
            let boxRect = CGRect(x: margin, y: cursorY, width: contentWidth, height: 56)
            let boxPath = UIBezierPath(roundedRect: boxRect, cornerRadius: 8)
            softTeal.setFill()
            boxPath.fill()
            accentTeal.withAlphaComponent(0.35).setStroke()
            boxPath.lineWidth = 0.8
            boxPath.stroke()

            let dTitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 8.5, weight: .bold),
                .foregroundColor: brandTealDark,
                .paragraphStyle: leftStyle
            ]
            L10n.tr("Payroll & Tax Estimate Notice", locale: locale).draw(
                in: CGRect(x: boxRect.minX + 10, y: boxRect.minY + 7, width: contentWidth - 20, height: 12),
                withAttributes: dTitleAttrs
            )

            let dBodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 8.0, weight: .regular),
                .foregroundColor: slateSecondary,
                .paragraphStyle: leftWrapStyle
            ]
            L10n.tr(
                "All hours, overtime tiers, and tax withholdings are calculated locally on your device using your configured job rules. Verify final paycheck deductions with your employer or payroll provider.",
                locale: locale
            ).draw(
                in: CGRect(x: boxRect.minX + 10, y: boxRect.minY + 21, width: contentWidth - 20, height: 32),
                withAttributes: dBodyAttrs
            )

            drawFooter(on: context.cgContext)
        }
        #else
        return Data()
        #endif
    }

    public static func writeTimesheetPDFFile(
        job: JobProfile,
        shifts: [WorkShift],
        summary: PeriodPayrollSummary,
        periodTitle: String,
        locale: Locale = L10n.activeLocale
    ) throws -> URL {
        guard !shifts.isEmpty else {
            throw PayrollExportError.noShiftsToExport
        }
        let data = makeTimesheetPDFData(
            job: job,
            shifts: shifts,
            summary: summary,
            periodTitle: periodTitle,
            locale: locale
        )
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ShiftLedger-Timesheet-\(fileDateStamp()).pdf")
        try data.write(to: url, options: .atomic)
        return url
    }

    // MARK: - Escaping & Formatting Helpers

    public static func csvEscape(_ raw: String, guardFormula: Bool) -> String {
        var value = raw
        if guardFormula {
            let dangerousPrefixes: Set<Character> = ["=", "+", "-", "@", "\t", "\r"]
            let rawStartsDangerous = value.first.map { dangerousPrefixes.contains($0) } ?? false
            let trimmedStartsDangerous = value.trimmingCharacters(in: .whitespacesAndNewlines).first.map { dangerousPrefixes.contains($0) } ?? false
            if rawStartsDangerous || trimmedStartsDangerous {
                value = "'" + value
            }
        }
        let doubled = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(doubled)\""
    }

    private static func formatDateTime(_ date: Date, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private static func formatDateOnly(_ date: Date, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    private static func formatTimeOnly(_ date: Date, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private static func fileDateStamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        return formatter.string(from: Date())
    }
}
