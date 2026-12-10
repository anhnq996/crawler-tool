# Static Code Audit Report — ShiftLedger (`work-hours-tracker-ios`)

- **Scope:** Full static audit across all 36 Swift source/test files (`4` `Shared/`, `10` `App/Sources/Core/`, `17` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `3` `Tests/`), `App/Info.plist`, `App/WorkHoursTracker.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Authored and verified on Ubuntu Linux without Xcode/`swiftc`/`ruby`; runtime compilation, simulator UI tests, and StoreKit/CoreLocation tests must run on macOS (`ruby scripts/generate_project.rb` then `xcodebuild test`).

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Blocking / Correctness Issues

- **0 P0 issues** identified (`0` missing symbols, `0` unbalanced delimiters, `0` Widget target isolation violations, `0` JSON/XML syntax failures).

---

### P1 — High-Priority Concurrency, Charting, Sheet Lifecycle & Persistence Fixes

1. **Swift Charts `BarMark` Overlapping Daily Overtime Bars (`App/Sources/UI/Screens/Clock/TimeClockView.swift`)**
   - **Finding:** `TimeClockView`'s current pay-period bar chart initially rendered Regular, Overtime (`1.5x`), and Double-Time (`2.0x`) `BarMark`s starting from `y: 0` without `yStart`/`yEnd` bounds, which would draw overlapping bars on days with overtime instead of stacked segments. Also `TimeClockView.periodSummary` previously included incomplete active shifts while `TimesheetsView`, `PayrollInsightsView`, and `SLSyncService` filtered `$0.isCompleted`.
   - **Fix (`TimeClockView.swift`):** Updated `BarMark`s to use explicit `yStart`/`yEnd` cumulative bounds (`0 -> regularHours`, `regularHours -> regularHours + overtime15Hours`, `regularHours + overtime15Hours -> totalHours`) and aligned `periodSummary` to filter `$0.isCompleted`.

2. **Modal Sheet Dismissal Collision Before Presenting Paywall (`App/Sources/UI/Screens/Payroll/JobEditorSheetView.swift`, `App/Sources/UI/Screens/Timesheets/ShiftDetailView.swift`)**
   - **Finding:** Tapping Pro upgrade buttons inside locally presented modal sheets (`JobEditorSheetView`, `ShiftDetailView`) previously triggered `dismiss()` and `router.presentPaywallSafely()` in the same synchronous turn, risking a SwiftUI presentation collision while the child sheet dismissed.
   - **Fix (`JobEditorSheetView.swift`, `ShiftDetailView.swift`):** Captured `let appRouter = router`, called `dismiss()`, and dispatched `appRouter.presentPaywallSafely()` after a `350ms` `@MainActor` delay so dismissal settles cleanly before presenting `PaywallView`.

3. **Deleted SwiftData Model Render Guard (`App/Sources/UI/Screens/Timesheets/ShiftDetailView.swift`)**
   - **Finding:** Deleting a `WorkShift` from inside `ShiftDetailView` could evaluate `shift.sortedBreaks` or `shift.job` during the sheet dismissal transition frame if SwiftUI re-rendered `body` after `modelContext.delete(shift)`.
   - **Fix (`ShiftDetailView.swift`):** Extracted `shiftDetailsSections` guarded by `if !shift.isDeleted`, added `.disabled(shift.isDeleted)` on the Edit button, and guarded `exportShiftPDF()` and delete action with `!shift.isDeleted`.

4. **Dangling Active `WorkShift` When Deleting an Active Job (`App/Sources/UI/Screens/Payroll/PayrollInsightsView.swift`)**
   - **Finding:** `deleteJob(_ job: JobProfile)` previously deleted `job` (cascade-deleting all linked `WorkShift` and `BreakInterval` rows) without discarding an active shift running under `TimeClockManager.shared.activeShift`, leaving `activeShift` referencing an invalidated SwiftData model and keeping `tickerTask` running.
   - **Fix (`PayrollInsightsView.swift`):** Injected `@Environment(TimeClockManager.self) private var clockManager`; inside `deleteJob(_:)`, added `if let active = clockManager.activeShift, (active.job?.id ?? active.jobID) == job.id { clockManager.discardActiveShift(in: modelContext) }` and cleared `if selectedJobID == job.id { selectedJobID = nil }` before deleting `job`.

5. **Swift 5.0 Explicit `@MainActor` View Helper Hardening (`PayrollInsightsView.swift`, `JobEditorSheetView.swift`, `TimesheetsView.swift`, `ShiftDetailView.swift`, `ShiftEditorSheetView.swift`, `SettingsView.swift`)**
   - **Finding:** Under `SWIFT_VERSION = 5.0` / iOS 17 SDK, `View` isolates `body`—not private helper methods—to `@MainActor`. Action, export, deep-link, and SwiftData mutation helpers lacked explicit `@MainActor` annotations.
   - **Fix:** Annotated `@MainActor` explicitly on `handleCreateJobTap`, `deleteJob`, `runProExport`, `cleanupTempShareFile`, `saveJob`, `handlePendingDeepLinkIfNeeded`, `deleteShift`, `exportPeriodPDF`, `exportPeriodCSV`, `exportShiftPDF`, `saveShift`, `handleJSONImport`, and `deleteAllSavedData`.

---

## Architecture & Security Checks Verified

- **SwiftData Persistence & Time Clock:** `JobProfile`, `WorkShift`, and `BreakInterval` define inline defaults and cascade rules (`JobProfile` -> `WorkShift` -> `BreakInterval`). `TimeClockManager` persists `WorkShift` (`isCompleted == false`, `clockOutAt == nil`) and `BreakInterval` (`endedAt == nil`) timestamps immediately in `ModelContext` and restores active shifts/breaks across simulated app termination (`TimeClockPersistenceTests`).
- **Payroll & Overtime Engine:** `PayrollCalculator` merges overlapping unpaid breaks, applies automatic unpaid meal break top-ups without double-deducting logged breaks, splits overnight shifts across midnight into calendar day slices, enforces non-pyramiding daily (`1.5x`/`2.0x`) and weekly (`>40h`) overtime (`regular + ot15 + dt20 == totalWorkedHours`), supports custom start weekdays (`Mon–Sun`, Weekly/Bi-Weekly/Semi-Monthly/Monthly), daily expense stipends, tips/bonuses, and after-tax net pay.
- **CSV / PDF / JSON Safety & Temp Cleanup:** `PayrollExportService` generates paginated US Letter (`612x792`) `UIGraphicsPDFRenderer` timesheets, RFC-4180 CSV with leading `=,+,-,@,\t,\r` formula-injection escaping checked both raw and whitespace-trimmed, and UUID-deduplicated JSON backup/restore. All `ShareSheet` presentations (`TimesheetsView`, `ShiftDetailView`, `PayrollInsightsView`, `SettingsView`) delete temporary exported files on dismiss.
- **Concurrency & Permissions:** Explicit `@MainActor` on `AppPreferences`, `SLStoreManager`, `TimeClockManager`, `GeofenceReminderService`, `HapticEngine`, `SLSyncService`, `AppRouter`, and async onboarding helpers; `LocationDelegateProxy` hops to `@MainActor` via `Task { @MainActor [weak self] in ... }`; `OnboardingFlowView` sets `hasCompletedOnboarding = true` strictly after async notification authorization completes; `SLStoreManager` checks `Transaction.currentEntitlements` and `AppStore.sync()`.

---

## Static Verification Checklist (Post-Final-Edit)

All checks passed via `python3` static verification on Ubuntu Linux after the final edits (**0 errors**):
- **JSON & Assets (`6` JSON, `3` PNG):** Validated `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `App/Configuration.storekit` (`major: 3, minor: 0`, `_developerTeamID: "9S62582432"`, `pro_lifetime_v1` `$12.99`, `pro_annual_v1` `$5.99`), `Assets.xcassets/Contents.json`, `AccentColor.colorset/Contents.json`, `AppIcon.appiconset/Contents.json`, and verified 3 `1024x1024` RGB PNG icons (`AppIcon-Light-1024.png`, `AppIcon-Dark-1024.png`, `AppIcon-Tinted-1024.png`).
- **XML & Project Config (`4` XML/plist + `<Scheme>` heredoc):** Validated `App/Info.plist` (`NSLocationWhenInUseUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription`, `ITSAppUsesNonExemptEncryption = false`, URL scheme `shiftledger`), `App/WorkHoursTracker.entitlements` (App Groups only), `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements` (App Groups only), and the `<Scheme>` heredoc in `scripts/generate_project.rb`.
- **Swift Delimiters & Rules (`36` `.swift` files):** Verified comment- and string-aware `{}`/`()`/`[]` balance across `4` `Shared/`, `10` `Core/`, `17` `UI/`, `2` `WidgetExtension/`, and `3` `Tests/` files; confirmed `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` unresolved task-comment markers, `0` 1-arg `.onChange` usages, unique `AppLanguages.storageKey` (`shiftledger.selectedLanguageCode`), clean Widget isolation (`Shared/` symbols only, `Color.clear` for `.accessoryCircular` & `.accessoryRectangular`), and consistent identifiers (`com.helpfulbench.workhours`, `com.helpfulbench.workhours.widgets`, `com.helpfulbench.workhours.tests`, `group.com.helpfulbench.workhours`, `shiftledger`, `9S62582432`, `WorkHoursTracker.xcodeproj`).
- **Localization (`340` keys / `430` calls):** Verified 100% EN+VI coverage, non-empty UTF-8 values, `0` unused/missing keys, and 100% matching format specifiers & argument counts across all `L10n.tr(...)` calls and `App/Resources/Localizable.xcstrings`.
