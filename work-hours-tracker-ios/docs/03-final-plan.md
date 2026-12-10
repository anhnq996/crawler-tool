# ShiftLedger — Final Implementation Plan (`03-final-plan.md`)

**Target Directory:** `work-hours-tracker-ios/`  
**Targets:** `WorkHoursTracker` (`com.helpfulbench.workhours`), `WorkHoursTrackerWidget` (`com.helpfulbench.workhours.widgets`), `WorkHoursTrackerTests` (`com.helpfulbench.workhours.tests`)  
**SDK & Signing:** iOS 17.0, Swift 5.0, Automatic Signing (`9S62582432`), `KNOWN_REGIONS = %w[Base en vi]`, zero external SPM dependencies.

---

## 1. Target & File Inventory

### Shared (`Shared/` — compiled into App & Widget)
1. `Shared/AppConstants.swift` — Bundle IDs, App Group `group.com.helpfulbench.workhours`, deep links `shiftledger://`, StoreKit IDs (`pro_lifetime_v1`, `pro_annual_v1`), free tier limit (`1` job profile), payroll & geofence defaults.
2. `Shared/L10n.swift` — Live in-app locale switcher (`system`, `en`, `vi`) backed by `UserDefaults.standard` and `group.com.helpfulbench.workhours` (`storageKey = "shiftledger.selectedLanguageCode"`).
3. `Shared/PayrollEnums.swift` — `PayPeriodFrequency`, `PeriodStartWeekday`, `OvertimeRuleMode`, `TaxFilingPreset`, `JobColorPalette`, `ShiftClockState`, `PayrollFormatting`.
4. `Shared/WidgetSnapshot.swift` — `WidgetActiveShiftInfo`, `WidgetSnapshot`, `WidgetSnapshotStore` over App Group `UserDefaults`.

### Core Models, State & Services (`App/Sources/Core/`)
5. `Core/Models/JobProfile.swift` — SwiftData `@Model` storing hourly rate, currency, pay period schedule/start weekday, OT rules, auto-break settings, daily stipend, tax percentages, geofence coordinates, and cascading `shifts`.
6. `Core/Models/WorkShift.swift` — SwiftData `@Model` storing persisted clock-in/out timestamps, tips, bonus, rate override, manual unpaid break minutes, tags, notes, and cascading `breaks`.
7. `Core/Models/BreakInterval.swift` — SwiftData `@Model` storing persisted break start/end timestamps (`endedAt == nil` while active) and paid/unpaid flag.
8. `Core/State/AppPreferences.swift` — `@MainActor @Observable` preferences persisted to `group.com.helpfulbench.workhours`.
9. `Core/Services/PayrollCalculator.swift` — Pure deterministic payroll engine (break interval merging, auto-break deduction, overnight midnight slicing, non-pyramiding daily/weekly OT, custom start weekday periods, net pay).
10. `Core/Services/TimeClockManager.swift` — `@MainActor @Observable` persistent live shift & break timer manager surviving app kill.
11. `Core/Services/GeofenceReminderService.swift` — `@MainActor @Observable` `CoreLocation` circular geofence region manager, `CLGeocoder` lookup, and `UserNotifications` arrival/departure + long-shift reminders.
12. `Core/Services/PayrollExportService.swift` — Multi-page `UIGraphicsPDFRenderer` payroll timesheet PDF, formula-safe RFC-4180 CSV export, and UUID-deduplicated JSON backup/restore.
13. `Core/Services/SLStoreManager.swift` — Native StoreKit 2 (`$12.99` Lifetime / `$5.99/yr` Annual, `Transaction.currentEntitlements`, `AppStore.sync()` restore, UI test overrides).
14. `Core/Services/DemoDataSeeder.swift` — Seeds 2 realistic demo jobs and 6 shifts (including overnight & double-time shifts) on demand.

### SwiftUI Design System & Screens (`App/Sources/UI/`)
15. `UI/DesignSystem/` — `ThemeColors.swift`, `Typography.swift`, `CardSurface.swift`, `HapticEngine.swift`, `UIHelpers.swift` (`SLSyncService.syncAll`, `ShareSheet`, `SafariView`, `JobColorDot`).
16. `UI/ShiftLedgerApp.swift` — `@main App`, `AppRouter` (`shiftledger://`), `ModelContainer([JobProfile.self, WorkShift.self, BreakInterval.self])`, StoreKit launch listener, UI test launch flags.
17. `UI/Screens/Onboarding/OnboardingFlowView.swift`
18. `UI/Screens/MainTabView.swift`
19. `UI/Screens/Clock/` — `TimeClockView.swift` & `ClockOutSheetView.swift`
20. `UI/Screens/Timesheets/` — `TimesheetsView.swift`, `ShiftDetailView.swift`, `ShiftEditorSheetView.swift`
21. `UI/Screens/Payroll/` — `PayrollInsightsView.swift` & `JobEditorSheetView.swift`
22. `UI/Screens/Paywall/PaywallView.swift`
23. `UI/Screens/Settings/SettingsView.swift`

### Widget Extension (`WidgetExtension/`)
24. `WidgetExtension/Info.plist` & `WidgetExtension/WidgetExtension.entitlements`
25. `WidgetExtension/Sources/ShiftLedgerWidgetBundle.swift`
26. `WidgetExtension/Sources/ShiftSummaryWidget.swift`

### Project Configs, Resources, Tests & Scripts
27. `App/Info.plist`, `App/WorkHoursTracker.entitlements`, `App/Configuration.storekit`
28. `App/Resources/Assets.xcassets/` (`AccentColor.colorset`, `AppIcon.appiconset` with 1024px Light/Dark/Tinted PNGs), `InfoPlist.xcstrings`, `Localizable.xcstrings`
29. `Tests/` — `PayrollCalculatorTests.swift`, `TimeClockPersistenceTests.swift`, `PayrollExportServiceTests.swift`
30. `scripts/generate_project.rb`
31. `docs/05-code-audit.md`
