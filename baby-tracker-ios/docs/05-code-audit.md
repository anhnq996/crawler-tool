# Static Code Audit Report — CribNote (`baby-tracker-ios`)

- **Scope:** Full static audit across all `37` Swift source/test files (`4` `Shared/`, `13` `App/Sources/Core/`, `14` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `4` `Tests/`), `App/Info.plist`, `App/BabyTracker.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Audited on Ubuntu Linux without Xcode/`swiftc`/`ruby`; runtime compilation, simulator UI tests, and physical iPhone StoreKit/notification/AirDrop tests must run on macOS (`ruby scripts/generate_project.rb` then `xcodebuild test`).

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Blocking / Correctness Issues

- **0 P0 issues** identified (`0` missing symbols, `0` unbalanced delimiters, `0` Widget target isolation violations, `0` JSON/XML syntax failures).

---

### P1 — High-Priority Concurrency, State, Resource & Lifecycle Fixes

1. **Orphaned Active Timers & Multi-Row Last-Baby Guard (`App/Sources/UI/Screens/Settings/SettingsView.swift`)**
   - **Finding:** `deleteBabies(at:)` previously deleted `BabyProfile` rows without discarding active timers in `BabyTimerEngine` and checked `babies.count > 1` against the unmutated `@Query` array inside the `offsets` loop, allowing multi-row deletions to remove the final baby profile or leave stale timers running for deleted `babyID`s.
   - **Fix (`SettingsView.swift`):** Added `timerEngine.discardNursing(for: baby.id)` and `timerEngine.discardSleep(for: baby.id)` before `modelContext.delete(baby)`, tracked `remainingCount` + `deletedIDs` across `offsets` to enforce the `>= 1` baby invariant, and updated `preferences.activeBabyID` from non-deleted profiles before calling `CNSyncService.syncAll(...)`.

2. **Deleted `@Model` / Baby-Switch Guard on `undoDiaperToast` & Sleep-Type Widget Sync (`App/Sources/UI/Screens/Dashboard/DashboardView.swift`)**
   - **Finding:** `undoDiaperToast` retained a `DiaperLog` `@Model` reference across tab switches and baby profile changes without checking `isDeleted` or `babyID == baby.id`, and toggling `Nap`/`Night` in the active Sleep `Picker` did not trigger an immediate `CNSyncService.syncAll(...)` widget refresh.
   - **Fix (`DashboardView.swift`):** Guarded `diaperUndoBanner` with `!undoDiaper.isDeleted && undoDiaper.babyID == baby.id`, cleared `undoDiaperToast = nil` on `.onChange(of: preferences.activeBabyIDString)`, added `guard !diaper.isDeleted` in `undoLastDiaper`, and added `CNSyncService.syncAll(...)` in the Sleep Type `Picker` setter.

3. **Explicit `@MainActor` & Pre-Export Temp Cleanup (`App/Sources/UI/Screens/Trends/TrendsGrowthView.swift`, `App/Sources/UI/Screens/Settings/SettingsView.swift`)**
   - **Finding:** `cleanupTempShareFile()` lacked explicit `@MainActor` isolation and was only called on sheet dismissal rather than also right before generating a new temp export file. Additionally, multiple `.sheet`/`.fileImporter` modifiers could collide under SwiftUI.
   - **Fix (`TrendsGrowthView.swift`, `SettingsView.swift`):** Annotated `@MainActor` on `cleanupTempShareFile()`, called `cleanupTempShareFile()` immediately before assigning new export URLs in `exportPediatricianPDF` and `runProAction`, consolidated file importing into a single `.fileImporter`, and unified modal presentation into `.sheet(item: ..., onDismiss: cleanupTempShareFile)`.

4. **CSV Formula-Injection Newline Guard (`App/Sources/Core/Services/BabyExportSyncService.swift` & `Tests/BabyExportSyncServiceTests.swift`)**
   - **Finding:** `csvEscape` previously checked `.trimmingCharacters(in: .whitespaces)`, missing payloads prefixed with leading newlines (`"\n=1+1"` or `"\r\n-SUM(A1:A2)"`).
   - **Fix (`BabyExportSyncService.swift`, `BabyExportSyncServiceTests.swift`):** Switched to `.trimmingCharacters(in: .whitespacesAndNewlines)` and added regression assertions in `testCSVFormulaInjectionProtectionAndRFC4180Quoting`.

5. **`DatePicker` ClosedRange Runtime Guard & Swift Charts Y-Axis Unification (`App/Sources/UI/Screens/Dashboard/QuickLogSheets.swift`, `TrendsGrowthView.swift`)**
   - **Finding:** `ManualSleepSheet` and `GrowthMeasurementSheet` used unguarded `ClosedRange` `DatePicker` bounds (`startedAt...Date()`, `baby.birthDate...Date()`), and `TrendsGrowthView`'s WHO `Chart` used distinct `y: .value(...)` labels across series; `DashboardView` also had a trailing `let _ = baby` inside `@ViewBuilder`.
   - **Fix:** Clamped `DatePicker` bounds safely (`minDate...maxDate`) with `.onChange` synchronization, unified `y: .value("Value", ...)` across WHO curves and baby points, and removed `let _ = baby`.

---

## Architecture & Security Checks Verified

- **Persistent L/R Breastfeeding & Sleep Timers (`BabyTimerEngine`):** `@MainActor @Observable` state persists `PersistedNursingState`, `PersistedSleepState`, and `nextRecommendedSideByBaby` immediately to App Group `UserDefaults` (`group.com.helpfulbench.babytracker`), computing live durations from `Date()` wall-clock offsets. Supports free switching between Left and Right without pausing or getting stuck on one side, plus manual next-side override.
- **SwiftData, `.cribnote` Partner Sync, PDF & CSV Safety:** `BabyProfile` cascades (`deleteRule: .cascade`) to `FeedingLog`, `SleepSession`, `DiaperLog`, `PumpingLog`, and `GrowthMeasurement` with default property values and zero `@Attribute(.unique)`. `BabyExportSyncService` implements UUID-deduplicated `.cribnote` merge (`incoming.updatedAt > existing.updatedAt`), `UIGraphicsPDFRenderer` (`612×792` US Letter) Pediatrician Visit PDFs with daily sleep chart & WHO table, per-call `ISO8601DateFormatter` instances, and RFC-4180 CSV escaping guarding leading `=`, `+`, `-`, `@`, `\t`, `\r` (raw and `.whitespacesAndNewlines`-trimmed). Security-scoped file URLs from `.fileImporter` and `onOpenURL` wrap `startAccessingSecurityScopedResource()` / `stopAccessingSecurityScopedResource()`.
- **StoreKit 2, Notifications, Concurrency & WidgetKit:** `CNStoreManager` verifies `Transaction.currentEntitlements` (`revocationDate == nil` + expiration check) and `AppStore.sync()` restore (`pro_lifetime_v1` `$12.99`, `pro_annual_v1` `$5.99/yr`). `OnboardingFlowView` awaits completion before setting `hasCompletedOnboarding = true`; all view async tasks use `Task { @MainActor in ... }` and 2-argument `.onChange`; `CribNoteApp` attaches `CribNoteNotificationDelegate` (`[.banner, .sound]`); `BabyTrackerWidget` imports only Apple frameworks + `Shared/` symbols and uses `Color.clear` for `.accessoryCircular` & `.accessoryRectangular`.

---

## Static Verification Checklist (Post-Final-Edit)

All checks passed via `python3` static verification on Ubuntu Linux after the final edits (**0 errors**):
- **JSON & Assets (`6` JSON, `3` PNG):** Validated `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `App/Configuration.storekit` (`major: 3`, `minor: 0`, `_developerTeamID: "9S62582432"`, `pro_lifetime_v1` `$12.99`, `pro_annual_v1` `$5.99` `P1Y`), `Assets.xcassets/Contents.json`, `AccentColor.colorset/Contents.json`, `AppIcon.appiconset/Contents.json`, and verified 3 `1024x1024` PNG icons (`AppIcon-Light-1024.png`, `AppIcon-Dark-1024.png`, `AppIcon-Tinted-1024.png`).
- **XML & Project Config (`4` XML/plist + `<Scheme>` heredoc):** Validated `App/Info.plist`, `App/BabyTracker.entitlements` (App Group only), `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements` (App Group only), and the `textwrap.dedent`-cleaned `<Scheme>` heredoc in `scripts/generate_project.rb`.
- **Swift Delimiters & Rules (`37` `.swift` files):** Verified comment- and string-aware `{}`/`()`/`[]` balance across `4` `Shared/`, `13` `Core/`, `14` `UI/`, `2` `WidgetExtension/`, and `4` `Tests/` files; confirmed `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` `TODO`/`FIXME`, `0` 1-arg `.onChange` usages, clean Widget isolation (`Shared/` symbols only, `Color.clear` for `.accessoryCircular` & `.accessoryRectangular`), unique `AppLanguages.storageKey` (`cribnote.selectedLanguageCode`), and consistent identifiers (`com.helpfulbench.babytracker`, `com.helpfulbench.babytracker.widgets`, `com.helpfulbench.babytracker.tests`, `group.com.helpfulbench.babytracker`, `cribnote`, `9S62582432`, `BabyTracker.xcodeproj`).
- **Localization (`318` keys / `431` calls):** Verified 100% EN+VI coverage, non-empty UTF-8 values, `0` unused/missing keys, and 100% matching format specifiers & argument counts across all `L10n.tr(...)` calls and `App/Resources/Localizable.xcstrings`.
