# ShiftLedger — Work Hours Tracker, Overtime & Payroll Ledger (iOS & WidgetKit)

**ShiftLedger** is an ad-free, local-first time clock, overtime calculator, and payroll ledger for iOS 17+ built entirely with native Apple frameworks (**SwiftUI**, **SwiftData**, **CoreLocation**, **MapKit**, **UserNotifications**, **Swift Charts**, **StoreKit 2**, **WidgetKit**) — **zero cloud servers, zero user accounts, zero ads, zero external SPM dependencies**.

Built directly from PakTool niche & pain-point research (`data/exports/run_51_work-hours-tracker.md`) to solve every top 1★–3★ complaint against incumbent work-hours tracker apps:
- **Zero Ads & Honest Free Tier:** 1 Job Profile + unlimited live shift clock-in/out, breaks, daily & weekly overtime, and pay-period totals are **100% free forever with zero ads**.
- **Configurable Pay Periods & Custom Start Weekdays:** Supports **Weekly**, **Bi-Weekly**, **Semi-Monthly** (1st–15th / 16th–EOM), and **Monthly** pay schedules with any custom start weekday (**Monday–Sunday**, including Thursday!) so calculations match your real paycheck.
- **Overnight Shifts, Auto Breaks & After-Tax Net Pay:** Splits overnight shifts across midnight, applies non-pyramiding `1.5x`/`2.0x` daily & weekly overtime, deducts automatic unpaid meal breaks, tracks daily expense stipends/tips/bonuses, and estimates after-tax net pay.
- **Work-Site Geofences & Multi-Format Exports:** Optional on-device `CoreLocation` arrival/departure reminders, multi-page `UIGraphicsPDFRenderer` Payroll Timesheets, formula-safe RFC-4180 CSV spreadsheets, and UUID-deduplicated lossless JSON backup/restore.
- **Honest Pay-Once Lifetime (`$12.99`) + Annual (`$5.99/yr`):** Native StoreKit 2 (`Transaction.currentEntitlements` + `AppStore.sync()` restore) so Lifetime unlocks are never lost across app updates or device transfers.

---

## Project Structure

- `Shared/` — Constants (`AppConstants`), live `en`/`vi` localization (`L10n`), payroll/schedule enums & formatting (`PayrollEnums`), and `WidgetSnapshot` shared between App and Widget targets.
- `App/Sources/Core/` — SwiftData models (`JobProfile`, `WorkShift`, `BreakInterval`), `AppPreferences`, `PayrollCalculator` (OT, overnight splits, pay periods, tax), `TimeClockManager`, `GeofenceReminderService`, `PayrollExportService` (PDF/CSV/JSON), `SLStoreManager`, and `DemoDataSeeder`.
- `App/Sources/UI/` — Precision Ledger & Timepiece design system, Onboarding, Live Time Clock, Timesheets & Shift Detail, Payroll & Jobs (with MapKit geofence editor), Paywall, and Settings.
- `WidgetExtension/` — Home Screen (Small & Medium) and Lock Screen active shift / pay-period summary widgets (`shiftledger://`).
- `Tests/` — XCTest unit tests (`PayrollCalculatorTests`, `TimeClockPersistenceTests`, `PayrollExportServiceTests`).
- `scripts/generate_project.rb` — Reproducible `xcodeproj` generator targeting iOS 17.0, Swift 5.0, Automatic Signing (Team `9S62582432`).

---

## macOS Setup, Build & Test

> Note: Code was authored on Ubuntu Linux without Xcode installed. Run project generation and tests on macOS:

```bash
cd work-hours-tracker-ios
gem install xcodeproj   # if not already installed
ruby scripts/generate_project.rb
open WorkHoursTracker.xcodeproj
```

### Run Unit Tests via CLI (macOS)

```bash
xcodebuild test \
  -project WorkHoursTracker.xcodeproj \
  -scheme WorkHoursTracker \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGN_ALLOWED=NO
```

### Testing StoreKit 2 & Geofence Reminders
1. `App/Configuration.storekit` is attached to `WorkHoursTracker.xcscheme` for local Xcode testing of `$12.99` Lifetime Pro (`pro_lifetime_v1`), `$5.99/yr` Annual Pro (`pro_annual_v1`), and **Restore Purchases**.
2. Grant optional **Location** & **Notification** permissions when configuring a work-site geofence in **Payroll & Jobs** (`NSLocationWhenInUseUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription`). In Xcode Simulator, use **Features -> Location -> Custom Location** to trigger arrival and departure reminders.
