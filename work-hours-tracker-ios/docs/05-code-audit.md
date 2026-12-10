# Static Code Audit Report — ShiftLedger (`work-hours-tracker-ios`)

- **Scope:** Full code-level audit across all `38` Swift source/test files (`4` `Shared/`, `10` `App/Sources/Core/`, `18` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `4` `Tests/`), `App/Info.plist`, `App/WorkHoursTracker.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/PrivacyInfo.xcprivacy`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, `scripts/generate_project.rb`, and `WorkHoursTracker.xcodeproj/project.pbxproj`.
- **Host Environment Note:** Code-level audit and automated static checks performed on Linux (no macOS / `xcodebuild` / `swiftc` runtime execution in this environment). Compile, XCTest suite execution, StoreKit sandbox testing, and on-device CoreLocation geofence verification must be run on macOS (`WorkHoursTracker.xcodeproj` or `ruby scripts/generate_project.rb` then `xcodebuild test`).

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Correctness & Data Integrity Fixes

1. **Semi-Monthly / Monthly Mid-Week Weekly Overtime Boundary Bug (`App/Sources/Core/Services/PayrollCalculator.swift`)**
   - **Finding:** `calculatePayroll(shifts:job:window:splitOvernightAtMidnight:calendar:)` previously truncated shift slices to `window.contains(slice.sliceStart)` *before* running weekly regular-hour accumulation. When a workweek straddled a semi-monthly (`15th -> 16th`) or monthly boundary under `.weeklyOnly` or `.dailyAndWeekly` overtime rules, earlier days in the same workweek outside `window` were ignored, causing weekly `40h` overtime thresholds inside the active pay period to undercount overtime.
   - **Fix (`PayrollCalculator.swift`, `Tests/PayrollCalculatorTests.swift`):** Kept all calendar-day slices belonging to any workweek overlapping `window`, walked each full workweek chronologically to advance `weeklyRegularConsumed`, and accumulated `regularHours`, `overtime15Hours`, `doubleTime20Hours`, `distinctWorkedDays`, and daily stipends strictly for slices inside `window`. Added `testSemiMonthlyMidWeekWeeklyOvertimeBoundary` to `Tests/PayrollCalculatorTests.swift`.

2. **`CLLocationManager` Synchronous Authorization & Geofence Failure Handling (`App/Sources/Core/Services/GeofenceReminderService.swift`, `JobEditorSheetView.swift`, `ShiftLedgerApp.swift`)**
   - **Finding:** `requestAlwaysAuthorizationForGeofences()` previously called `requestWhenInUseAuthorization()` and `requestAlwaysAuthorization()` back-to-back synchronously while `.notDetermined`, which iOS CoreLocation ignores before `WhenInUse` resolves. Furthermore, `GeofenceReminderService` had no `monitoringDidFailFor` delegate callback or user-visible `locationErrorMessage`, and tapping `Use Current Location Pin` while `.notDetermined` only granted permission without retrying the location pin fetch.
   - **Fix (`GeofenceReminderService.swift`, `JobEditorSheetView.swift`, `ShiftLedgerApp.swift`):**
     - Split permission flow into an explicit two-step transition (`WhenInUse` first, upgrading to `Always` after `.authorizedWhenInUse`), stored `pendingLocationRequest` to automatically retry `requestLocation()` in `onAuthorizationChange`, added monotonic `coordinateRevision` so SwiftUI reliably observes repeated pin updates, implemented `locationManager(_:monitoringDidFailFor:withError:)` surfacing `locationErrorMessage`, localized geofence notification content via `L10n.tr(..., locale: L10n.activeLocale)`, and added `.onChange(of: geofenceService.authorizationStatus)` in `ShiftLedgerApp.swift` to re-sync geofences upon permission grant.
     - Updated `JobEditorSheetView.swift` to hide background-alert toggle when `.denied`/`.restricted`, show a two-step prompt button (`Enable Location for Geofence Alerts` / `Enable Background Geofence Alerts`) plus an `Open iOS Settings` fallback, and clamp numeric fields with `.isFinite`.

3. **Widget Paid-Break Timer & Backward-Compatible Decode (`Shared/WidgetSnapshot.swift`, `App/Sources/UI/DesignSystem/UIHelpers.swift`)**
   - **Finding:** `WidgetSnapshot.workedSeconds(at:)` treated all active breaks identically as unpaid/paused elapsed time even when `isBreakPaid == true`.
   - **Fix (`WidgetSnapshot.swift`, `UIHelpers.swift`):** Added `activeBreakIsPaid: Bool = false` with custom backward-compatible `Codable` decoding, finite non-negative bounds guards, and updated `SLSyncService.syncAll` to use `PayrollCalculator.breakBreakdown` for merged completed unpaid breaks.

4. **Test-Isolation Leak, Product-Reload & Locale Refresh Gaps (`AppPreferences.swift`, `SLStoreManager.swift`, `PaywallView.swift`, `TimeClockManager.swift`, `DemoDataSeeder.swift`, `JobProfile.swift`, `WorkShift.swift`)**
   - **Finding:**
     - `AppPreferences.init(defaults:)` fell back to `UserDefaults.standard` when an isolated test `UserDefaults` suite didn't contain a language key yet, leaking host language state into unit tests.
     - `SLStoreManager.init` seeded `packages = Self.deterministicFallbackPackages()`, so `PaywallView` checking `storeManager.packages.isEmpty` never retried `loadProducts()` if an initial launch fetch failed; `loadProducts()` also used `AppConstants` copy without `L10n.activeLocale`, and `refreshEntitlements()` didn't filter `!transaction.isUpgraded`.
     - `TimeClockManager.tickerTask` lacked `defer { self?.tickerTask = nil }` on exit and did not filter `!isDeleted` consistently across SwiftData models.
     - `DemoDataSeeder.forceReset` and `SettingsView.deleteAllSavedData` could double-delete cascade-deleted relationships without `&& !isDeleted`.
     - `JobProfile` and `WorkShift` initializers clamped numeric rates/taxes without `.isFinite` checks against `NaN`/`Infinity`.
   - **Fix:** Added `hasLoadedProducts` tracking in `SLStoreManager` checked by `PaywallView`, fixed all five items cleanly with explicit `locale` threading, `defer` cleanup, `!isDeleted` guards, `.isFinite` validation, and isolated test `UserDefaults` behavior.

---

### P1 — 23-Language Live Localization, Charting, Sheet Lifecycle & Concurrency Fixes

1. **23-Language Localization & Live In-App Switching (`Shared/L10n.swift`, `LanguagePickerView.swift`, `SettingsView.swift`, `Localizable.xcstrings`, `InfoPlist.xcstrings`)**
   - Expanded `AppLanguages.all` to `24` entries (`"system"` System Default + 23 locales: `en`, `en-GB`, `vi`, `ja`, `ko`, `de`, `fr`, `es`, `it`, `pt-BR`, `pt-PT`, `nl`, `pl`, `sv`, `da`, `nb`, `fi`, `cs`, `tr`, `zh-Hans`, `zh-Hant`, `th`, `id`), keeping `"shiftledger.selectedLanguageCode"` storage key and adding Norwegian `"no" -> "nb"` fallback plus empty-identifier guard.
   - Created searchable `App/Sources/UI/Screens/Settings/LanguagePickerView.swift` using `L10n.tr(..., locale: locale)` for 100% of labels, search placeholder, empty-state text, and section header, wired into `SettingsView.swift`.
   - Translated 100% of all `368` keys in `App/Resources/Localizable.xcstrings` and all `3` keys in `App/Resources/InfoPlist.xcstrings` into all `23` locales with verified format specifier parity.
   - Added `PayrollFormatting.formattedDate(_:dateStyle:timeStyle:locale:)` and locale-aware `PayrollFormatting.decimalHours(_:locale:)` (`Shared/PayrollEnums.swift`), and updated views, PDF reports, and widgets (`TimeClockView`, `ClockOutSheetView`, `PayrollInsightsView`, `TimesheetsView`, `ShiftDetailView`, `PayrollExportService` PDF tables/summary, `ShiftSummaryWidget`, `OnboardingFlowView`, `PaywallView`) to format dates, localized decimal hours/tax percentages (`locale:`), chart series labels, button titles, and widget `"HRS"` via `L10n` / `Locale` (while preserving C-locale `%.2f` numeric columns in CSV exports).

2. **Swift Charts `BarMark` Overlapping Daily Overtime Bars (`App/Sources/UI/Screens/Clock/TimeClockView.swift`)**
   - Updated `BarMark`s to use explicit `yStart`/`yEnd` cumulative bounds (`0 -> regularHours`, `regularHours -> regularHours + overtime15Hours`, `regularHours + overtime15Hours -> totalHours`) and aligned `periodSummary` to filter `$0.isCompleted`.

3. **Modal Sheet Dismissal Collision Before Presenting Paywall (`JobEditorSheetView.swift`, `ShiftDetailView.swift`)**
   - Captured `let appRouter = router`, dismissed the child sheet, and dispatched `appRouter.presentPaywallSafely()` after a `350ms` `@MainActor` delay. Also added `@Query` job fallback in `ShiftDetailView.exportShiftPDF()` so exports succeed even if SwiftData relationship lazy loading hasn't populated `shift.job`.

4. **Deleted SwiftData Model & Active Job Deletion Guards (`ShiftDetailView.swift`, `PayrollInsightsView.swift`, `SettingsView.swift`)**
   - Added `!shift.isDeleted` / `!job.isDeleted` guards across render bodies, Edit/Delete/Export handlers, `SettingsView` demo seed reset (discards an active shift first only when `activeShift.isDemo == true` before `DemoDataSeeder.seedIfNeeded`), and `PayrollInsightsView.deleteJob(_:)`.

5. **Swift 5.0 Explicit `@MainActor` View Helper Hardening**
   - Annotated `@MainActor` explicitly on async/mutating helper methods across `PayrollInsightsView.swift`, `JobEditorSheetView.swift`, `TimesheetsView.swift`, `ShiftDetailView.swift`, `ShiftEditorSheetView.swift`, and `SettingsView.swift`.

---

## Static Verification Summary (Post-Final-Edit on Linux)

All checks ran on Linux after the final edit (**0 errors**):
- **Swift Delimiters & Rules (`38` `.swift` files):** Verified comment- and string-aware `{}`/`()`/`[]` balance across all `38` files (`4` `Shared/`, `10` `Core/`, `18` `UI/`, `2` `WidgetExtension/`, `4` `Tests/`); confirmed `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` 1-arg `.onChange` usages, `0` external SPM packages, and strict Widget target isolation.
- **23-Locale String Catalogs (`368` keys / `470` calls + `3` InfoPlist keys):** Verified `100%` 23-locale `"translated"` coverage, `0` missing or stale keys, and `100%` ordered format specifier parity across `App/Resources/Localizable.xcstrings` and `App/Resources/InfoPlist.xcstrings`.
- **Unit Test Updates (`Tests/`):** Added `Tests/L10nTests.swift` (24 `AppLanguages.all` entries, `"system"` default, `"no" -> "nb"` fallback, `AppPreferences` & `SLStoreManager` switching, full `.xcstrings` 23-locale & specifier validation) plus semi-monthly mid-week OT test in `Tests/PayrollCalculatorTests.swift` and `\n`/`\r\n` CSV injection assertions in `Tests/PayrollExportServiceTests.swift` (runtime `xcodebuild test` pending on macOS).
- **Xcode Project (`scripts/generate_project.rb`, `WorkHoursTracker.xcodeproj/`):** Updated `KNOWN_REGIONS` to all `24` entries, wired `LanguagePickerView.swift` & `L10nTests.swift` & `PrivacyInfo.xcprivacy` (App+Widget in separate resources phases), and wrote `WorkHoursTracker.xcodeproj/project.pbxproj` and `WorkHoursTracker.xcodeproj/xcshareddata/xcschemes/WorkHoursTracker.xcscheme`.
