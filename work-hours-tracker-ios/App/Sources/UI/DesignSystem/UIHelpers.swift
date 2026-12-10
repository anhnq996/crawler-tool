import SafariServices
import SwiftData
import SwiftUI
import UIKit
import WidgetKit

@MainActor
public enum SLSyncService {
    private static var pendingSyncTask: Task<Void, Never>?

    public static func syncAll(
        preferences: AppPreferences,
        isPro: Bool,
        modelContext: ModelContext?
    ) {
        pendingSyncTask?.cancel()

        let jobDescriptor = FetchDescriptor<JobProfile>(
            predicate: #Predicate<JobProfile> { !$0.isArchived },
            sortBy: [SortDescriptor(\.createdAt, order: .forward)]
        )
        let jobs = (try? modelContext?.fetch(jobDescriptor)) ?? []

        let shiftDescriptor = FetchDescriptor<WorkShift>(
            sortBy: [SortDescriptor(\.clockInAt, order: .reverse)]
        )
        let allShifts = (try? modelContext?.fetch(shiftDescriptor)) ?? []

        let activeShift = allShifts.first(where: { !$0.isCompleted })
        let selectedJob = jobs.first(where: { $0.id == preferences.selectedJobID })
            ?? activeShift?.job
            ?? jobs.first

        let now = Date()
        var activeShiftInfo: WidgetActiveShiftInfo? = nil
        if let active = activeShift {
            let jobForActive = active.job ?? selectedJob
            let rate = active.hourlyRateOverride ?? jobForActive?.hourlyRate ?? AppConstants.defaultHourlyRate
            let completedUnpaid = active.breaks
                .filter { !$0.isPaid && $0.endedAt != nil }
                .reduce(0.0) { $0 + $1.durationSeconds(at: now) }
            activeShiftInfo = WidgetActiveShiftInfo(
                shiftID: active.id,
                jobTitle: jobForActive?.name ?? L10n.tr("Primary Job", locale: preferences.effectiveLocale),
                jobColorHex: jobForActive?.colorHex ?? JobColorPalette.ledgerTeal.rawValue,
                clockInAt: active.clockInAt,
                isOnBreak: active.isOnBreak,
                breakStartedAt: active.activeBreak?.startedAt,
                completedUnpaidBreakSeconds: completedUnpaid,
                hourlyRate: rate,
                currencyCode: jobForActive?.currencyCode ?? preferences.defaultCurrencyCode
            )
        }

        let snapshot: WidgetSnapshot
        if let job = selectedJob {
            let config = PayrollJobConfig(from: job)
            let window = PayrollCalculator.payPeriodRange(
                for: now,
                frequency: job.payPeriodFrequency,
                startWeekday: job.payPeriodStartWeekday,
                anchorDate: job.payPeriodAnchorDate
            )
            let jobShifts = allShifts
                .filter { ($0.job?.id ?? $0.jobID) == job.id && $0.isCompleted }
                .map(PayrollShiftInput.init(from:))
            let summary = PayrollCalculator.calculatePayroll(
                shifts: jobShifts,
                job: config,
                window: window,
                splitOvernightAtMidnight: preferences.splitOvernightAtMidnight,
                referenceDate: now
            )

            snapshot = WidgetSnapshot(
                activeShift: activeShiftInfo,
                periodLabel: window.formattedRange(locale: preferences.effectiveLocale),
                periodStart: window.start,
                periodEnd: window.end,
                periodWorkedHours: summary.totalWorkedHours,
                periodOvertimeHours: summary.totalOvertimeHours,
                periodGrossPay: summary.grossPay,
                periodNetPay: summary.estimatedNetPay,
                currencyCode: job.currencyCode,
                shiftsCountInPeriod: summary.shiftBreakdownsByID.count,
                activeJobName: job.name,
                isPro: isPro,
                updatedAt: now
            )
        } else {
            let base = WidgetSnapshot.empty(isPro: isPro, locale: preferences.effectiveLocale)
            snapshot = WidgetSnapshot(
                activeShift: activeShiftInfo,
                periodLabel: base.periodLabel,
                periodStart: base.periodStart,
                periodEnd: base.periodEnd,
                periodWorkedHours: 0,
                periodOvertimeHours: 0,
                periodGrossPay: 0,
                periodNetPay: 0,
                currencyCode: preferences.defaultCurrencyCode,
                shiftsCountInPeriod: 0,
                activeJobName: nil,
                isPro: isPro,
                updatedAt: now
            )
        }

        GeofenceReminderService.shared.syncMonitoredRegions(
            for: jobs,
            isPro: isPro,
            notificationsEnabled: preferences.clockRemindersEnabled
        )

        pendingSyncTask = Task { @MainActor in
            guard !Task.isCancelled else { return }
            WidgetSnapshotStore.save(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}

public struct ShareableFileItem: Identifiable {
    public let id = UUID()
    public let url: URL

    public init(url: URL) {
        self.url = url
    }
}

public struct SafariView: UIViewControllerRepresentable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public static func safeWebURL(_ candidate: URL?) -> URL {
        guard let candidate,
              let scheme = candidate.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = candidate.host,
              !host.isEmpty else {
            return AppConstants.privacyPolicyURL
        }
        return candidate
    }

    public func makeUIViewController(context: Context) -> SFSafariViewController {
        let validURL = Self.safeWebURL(url)
        let controller = SFSafariViewController(url: validURL)
        controller.dismissButtonStyle = .done
        return controller
    }

    public func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

public struct ShareSheet: UIViewControllerRepresentable {
    public let items: [Any]

    public init(items: [Any]) {
        self.items = items
    }

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = controller.popoverPresentationController {
            popover.permittedArrowDirections = []
        }
        return controller
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

public struct JobColorDot: View {
    public let hex: String
    public var size: CGFloat = 10

    public init(hex: String, size: CGFloat = 10) {
        self.hex = hex
        self.size = size
    }

    public var body: some View {
        Circle()
            .fill(ThemeColors.fromHex(hex))
            .frame(width: size, height: size)
    }
}
