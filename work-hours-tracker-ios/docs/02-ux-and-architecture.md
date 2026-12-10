# ShiftLedger — UX & Technical Architecture (`02-ux-and-architecture.md`)

---

## 1. Design Language: Precision Ledger & Timepiece

- **Visual Identity:** Crisp financial-ledger hierarchy inspired by modern payroll ledgers paired with tactile precision chronometers.
- **Adaptive Surfaces (`ThemeColors`):**
  - **Brand Accent:** Deep Ledger Teal `#0F766E` (Light) / Luminous Teal `#2DD4BF` (Dark).
  - **Semantic Status:** Clocked In Emerald `#059669`, Break / Daily OT Amber `#D97706`, Overtime / Double-Time Crimson `#DC2626`.
  - **Canvas & Cards:** Light (`#F4F7F9` canvas / `#FFFFFF` card) and Dark (`#0B1118` canvas / `#131D27` card), tabular monospaced figures (`AppTypography.timerHero`, `AppTypography.payHero`, `AppTypography.monoDigit`).

---

## 2. Information Architecture (4 Tabs + Modal Sheets)

1. **`Time Clock` Tab (`TimeClockView`)**
   - Horizontal Job Profile selector pill strip + quick **New Job** action.
   - Live Chronometer Card backed by persisted SwiftData timestamps (`WorkShift.clockInAt` + `BreakInterval.startedAt`), surviving force-quit/reboot cleanly.
   - 1-tap **Clock In**, **Take Break** (Unpaid Meal / Paid Short Break), **Resume Shift**, **Clock Out & Save**, and confirmation-guarded **Discard Active Shift**.
   - **Current Pay Period Snapshot** + Swift Charts daily Regular/OT/DT bar breakdown.
2. **`Timesheets` Tab (`TimesheetsView` & `ShiftDetailView`)**
   - Job filter strip, Pay Period stepper (`< Previous | Range | Next >`), search bar (notes, tags, job), and period KPI summary.
   - Swipe actions for Edit (`ShiftEditorSheetView`) and confirmation-guarded Delete.
   - `ShiftDetailView` displaying midnight-split calendar day slices, break log breakdown, Regular/OT/DT earnings, and 1-tap Shift PDF export.
3. **`Payroll` Tab (`PayrollInsightsView` & `JobEditorSheetView`)**
   - Full Paycheck Breakdown (Regular, 1.5x OT, 2.0x DT, Tips/Bonuses, Daily Stipends, Gross Pay, Estimated Tax Withholding, Estimated After-Tax Net Pay).
   - Daily Earnings Swift Chart + Period PDF/CSV quick export.
   - Job Profiles Directory & `JobEditorSheetView` (hourly rate, currency, daily stipend, pay period frequency + start weekday `Mon–Sun`, OT thresholds, auto-break rules, tax presets, and `MapKit` + `CoreLocation` geofence picker).
4. **`Settings` Tab (`SettingsView`)**
   - Membership & **Restore Purchases** (`AppStore.sync()`).
   - Default currency, midnight split toggle, net pay display toggle, long-shift forgotten-clock-out reminder threshold, haptics, and live **English / Tiếng Việt** language switcher.
   - **Load Sample Jobs & Shifts**, **Export CSV**, **Export / Restore JSON Backup** (UUID-deduplicated with security-scoped file access), **Reset All Saved Data**, and On-Device Privacy Pledge.

---

## 3. Core Persistence, Payroll Engine & Concurrency Architecture

- **SwiftData Schema (`JobProfile`, `WorkShift`, `BreakInterval`):**
  - All non-optional attributes have inline defaults; cascade delete rules flow `JobProfile` -> `WorkShift` -> `BreakInterval`.
  - Active shifts remain `isCompleted == false` (`clockOutAt == nil`), and open breaks remain `endedAt == nil` in SwiftData so `TimeClockManager.restoreActiveShift(from:)` reconstructs exact elapsed work & break durations after any app kill.
- **Deterministic Payroll Engine (`PayrollCalculator`):**
  - Value-type inputs (`PayrollJobConfig`, `PayrollShiftInput`, `PayrollBreakInput`) compute merged unpaid break intervals, auto-break top-ups without double deduction, midnight calendar day slices, non-pyramiding daily + weekly OT (`regular + ot15 + dt20 == totalWorkedHours`), custom weekday period ranges, daily expense stipends, and tax deductions.
- **Geofence & Reminder Isolation (`GeofenceReminderService`):**
  - `@MainActor @Observable` service using a nonisolated `LocationDelegateProxy` (`CLLocationManagerDelegate`) that hops strictly to `@MainActor` via `Task { @MainActor [weak self] in ... }` before mutating observable state or scheduling `UNUserNotificationCenter` arrival/departure alerts.
- **StoreKit 2 & WidgetKit Isolation:**
  - `SLStoreManager` checks `Transaction.currentEntitlements` (`revocationDate == nil` + expiration check) and runs `AppStore.sync()` on restore.
  - `WidgetExtension` imports only Apple frameworks and `Shared/` (`AppConstants`, `L10n`, `PayrollEnums`, `WidgetSnapshot`, `WidgetSnapshotStore`) — zero `Core/` or `SwiftData` references — and uses `Color.clear` inside `.containerBackground(for: .widget)` for Lock Screen accessories.
