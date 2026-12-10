import SwiftData
import XCTest
@testable import WorkHoursTracker

final class TimeClockPersistenceTests: XCTestCase {
    @MainActor
    func testLiveShiftAndBreakSurviveSimulatedAppKillAndRestore() throws {
        let schema = Schema([JobProfile.self, WorkShift.self, BreakInterval.self])
        let config = ModelConfiguration("workhours-clock-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let job = JobProfile(name: "ICU Nurse", hourlyRate: 45.0)
        context.insert(job)
        try context.save()

        let startAt = Date(timeIntervalSince1970: 1_796_900_000)
        let breakStartAt = startAt.addingTimeInterval(3_600)

        let manager1 = TimeClockManager()
        let shift = manager1.clockIn(job: job, in: context, at: startAt)
        _ = manager1.startBreak(isPaid: false, label: "Dinner", in: context, at: breakStartAt)
        XCTAssertEqual(manager1.clockState, .onBreak)

        // Simulate app termination & relaunch with a brand new TimeClockManager reading the same store
        let manager2 = TimeClockManager()
        manager2.restoreActiveShift(from: context)
        XCTAssertEqual(manager2.activeShift?.id, shift.id)
        XCTAssertEqual(manager2.clockState, .onBreak)
        XCTAssertEqual(manager2.activeBreak?.label, "Dinner")

        let breakEndAt = breakStartAt.addingTimeInterval(1_800)
        let clockOutAt = startAt.addingTimeInterval(8 * 3_600)
        manager2.endBreak(in: context, at: breakEndAt)
        XCTAssertEqual(manager2.clockState, .clockedIn)

        let completed = manager2.clockOut(tipsAmount: 25.0, notes: "Smooth shift", in: context, at: clockOutAt)
        XCTAssertNil(manager2.activeShift)
        XCTAssertEqual(completed?.isCompleted, true)
        XCTAssertEqual(completed?.tipsAmount, 25.0)

        let bd = PayrollCalculator.singleShiftBreakdown(
            PayrollShiftInput(from: try XCTUnwrap(completed)),
            job: PayrollJobConfig(from: job)
        )
        XCTAssertEqual(bd.breakBreakdown.totalUnpaidBreakMinutes, 30)
        XCTAssertEqual(bd.totalWorkedHours, 7.5, accuracy: 1e-4)
    }

    @MainActor
    func testJobDeletionCascadesToShiftsAndBreaks() throws {
        let schema = Schema([JobProfile.self, WorkShift.self, BreakInterval.self])
        let config = ModelConfiguration("workhours-cascade-\(UUID().uuidString)", schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = container.mainContext

        let job = JobProfile(name: "Warehouse Lead", hourlyRate: 28.0)
        context.insert(job)

        let start = Date(timeIntervalSince1970: 1_796_910_000)
        let shift = WorkShift(
            jobID: job.id,
            clockInAt: start,
            clockOutAt: start.addingTimeInterval(28_800),
            isCompleted: true,
            job: job
        )
        context.insert(shift)
        let br = BreakInterval(
            shiftID: shift.id,
            startedAt: start.addingTimeInterval(14_400),
            endedAt: start.addingTimeInterval(16_200),
            isPaid: false,
            shift: shift
        )
        context.insert(br)
        shift.breaks = [br]
        job.shifts = [shift]
        try context.save()

        XCTAssertEqual(try context.fetch(FetchDescriptor<WorkShift>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<BreakInterval>()).count, 1)

        context.delete(job)
        try context.save()

        XCTAssertEqual(try context.fetch(FetchDescriptor<JobProfile>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<WorkShift>()).count, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<BreakInterval>()).count, 0)
    }

    @MainActor
    func testFreeTierJobGateAllowsOneJobAndUnlocksWithPro() {
        let suiteName = "workhours-store-test-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let store = SLStoreManager(defaults: defaults)

        store.applyUITestProOverride(false)
        XCTAssertTrue(store.canAddJob(currentNonDemoJobCount: 0))
        XCTAssertFalse(store.canAddJob(currentNonDemoJobCount: 1))
        XCTAssertFalse(store.canExportReports())
        XCTAssertFalse(store.canUseGeofenceReminders())

        store.applyUITestProOverride(true)
        XCTAssertTrue(store.canAddJob(currentNonDemoJobCount: 1))
        XCTAssertTrue(store.canExportReports())
        XCTAssertTrue(store.canUseGeofenceReminders())

        defaults.removePersistentDomain(forName: suiteName)
    }
}
