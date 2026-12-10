# PulseLog — Full Static Code, Compile-Safety, UX & App Store Compliance Audit (`05-code-audit.md`)

**App:** **PulseLog** (`blood-pressure-tracker-ios/`, Bundle ID `com.helpfulbench.bptracker`)  
**Audit Environment:** Ubuntu Linux static audit (`python3` JSON/XML/Swift-lexer/L10n/cross-target verification + exhaustive manual review of all 38 Swift files, 6 JSON/xcstrings/storekit files, 4 plists/entitlements, and `scripts/generate_project.rb`).  
**Target Spec:** iOS 17.0+ · `SWIFT_VERSION = 5.0` · Team `9S62582432` · `CODE_SIGN_STYLE = Automatic` · Zero external SPM dependencies.  
**Final Sign-Off Status:** **PASSED — 0 P0, 0 P1 remaining** (2 P0 + 11 P1 + 3 P2 items resolved and verified across 2 audit rounds; 1 non-blocking P2 note remains).

---

## Automated Verification Summary (Final Pass)

| Audit Check | Status | Details |
|---|---|---|
| Swift File Inventory | PASS | **38 Swift files** (`Shared`: 5, `Core`: 12, `UI`: 15, `WidgetExtension`: 2, `Tests`: 4) |
| JSON / `.xcstrings` / `.storekit` / Asset `Contents.json` | PASS | 6/6 valid JSON; all 3 `AppIcon` PNGs verified `1024×1024` |
| XML `.plist` & `.entitlements` | PASS | 4/4 valid XML; App Group `group.com.helpfulbench.bptracker` matches across App, Widget, and `AppConstants.swift` |
| StoreKit 2 Config vs Code | PASS | `pro_lifetime_v1` ($12.99) + `pro_annual_v1` ($6.99/yr), `_developerTeamID: "9S62582432"`, `AppStore.sync()` + `revocationDate == nil` verified |
| `scripts/generate_project.rb` | PASS | All 38 Swift files covered; `DEVELOPMENT_TEAM = '9S62582432'`, `SWIFT_VERSION = '5.0'`, `IPHONEOS_DEPLOYMENT_TARGET = '17.0'`, `CODE_SIGN_STYLE = 'Automatic'` on all targets; `Localizable.xcstrings` in both App & Widget |
| Swift Lexer Delimiter & String Balance | PASS | 38/38 Swift files balanced (0 errors) |
| Imports, Target Boundaries & Cross-File APIs | PASS | 0 missing framework imports, 0 `Shared/` or `WidgetExtension/` leaks into `Core/`/`UI/`, 0 unknown static symbol references, 0 deprecated `String(localized:)`, 0 deprecated `Color(UIColor)`, 0 unsafe `Dictionary(uniqueKeysWithValues:)`, 0 Swift 5.0 SE-0286 trailing-closure ambiguities |
| Localization (`Localizable.xcstrings` & `InfoPlist.xcstrings`) | PASS | **287 EN+VI keys** complete, **471 literal `L10n.tr(...)` calls**, 0 missing keys, 0 format specifier mismatches |
| Medical Companion Compliance | PASS | Explicit disclaimer in `OnboardingFlowView`, `PrivacyMedicalNoticeSheet`, `Info.plist` (`NSCameraUsageDescription`), `InfoPlist.xcstrings`, `BPExportService` PDF, and `README.md` — never claims phone measures BP |
| Final Open Issue Count | **PASS** | **0 P0 · 0 P1 · 1 P2 note** |

---

## Section A: Core & Resource Fixes (Owner: `@bp-architect-core`)

### P0 — Critical Real-Device Bugs

1. **HealthKit false-positive authorization & Heart Rate permission failure drops BP saves (`App/Sources/Core/Services/HealthKitSyncService.swift:94-209`)** — `[RESOLVED]`
   - **Bug 1 (False-positive authorization):** On physical iOS devices, `HKHealthStore.requestAuthorization(toShare:read:)` invokes its completion handler with `success == true` even when the user taps **"Don't Allow"** / **"Turn All Off"**. Returning `granted` without checking `isAuthorized` caused Settings to turn ON `Sync with Apple Health` while silently failing to write readings.
   - **Bug 2 (Heart Rate denial breaks Blood Pressure save):** Appending `hrSample` without verifying `authorizationStatus(for: hrType) == .sharingAuthorized` caused `store.save([correlation, hrSample])` to reject the entire batch if the user enabled Blood Pressure write access but declined Heart Rate write access.
   - **Resolution Verified:** `requestAuthorization()` now requires `granted && isAuthorized` after `refreshAuthorizationState()` (setting `lastErrorMessage` and returning `false` otherwise). `saveReading(_:)` checks `.sharingAuthorized` on both `sysType` and `diaType` (throwing `.notAuthorized` if denied) and only appends `hrSample` when `healthStore.authorizationStatus(for: hrType) == .sharingAuthorized`.

---

### P1 — High-Priority Core Correctness, OCR, Export & Reminder Fixes

2. **Vision OCR passes unsupported `"vi"` tag instead of iOS 17 `"vi-VT"` (`App/Sources/Core/Services/BPMonitorOCRService.swift:66-72, 145-191`)** — `[RESOLVED]`
   - **Resolution Verified:** Added `resolveRecognitionLanguages(preferredLanguages:for:)` matching requested tags against `request.supportedRecognitionLanguages()` (exact then primary language subtag match so `"vi"` / `"vi-VN"` resolves cleanly to iOS 17 `"vi-VT"`, preserving `"en-US"` fallback).

3. **`BPReadingParser` strips merged LCD labels (`SYS128`, `DIA82`, `PUL72`) & skips 7-segment slash pairs (`12O/8O`) (`App/Sources/Core/Services/BPReadingParser.swift:84-86, 339-397`, `Tests/BPReadingParserTests.swift:71-89`)** — `[RESOLVED]`
   - **Resolution Verified:** Added `separateMergedBPLabels(in:)` separating `SYS`/`DIA`/`PUL`/`HR` from 2–3 digit vitals before model-number noise stripping (preserving `"BP7450"`/`"HEM-7120"` noise filtering); widened `fixSevenSegmentDigits` max length to `7` when containing `"/"`; added `testMergedBPLabelsAndSevenSegmentSlashPairs`.

4. **CSV duplicate-profile-ID crash risk & Doctor PDF disclaimer/card clipping (`App/Sources/Core/Services/BPExportService.swift:219-222, 660-672, 907-938`)** — `[RESOLVED]`
   - **Resolution Verified:** Switched CSV profile map to `Dictionary(..., uniquingKeysWith: { first, _ in first })`; raised empty overall KPI card to `kpiHeight` (`68`), `splitHeight` to `66`, and Medical Disclaimer box to `66` (`ensureSpace(74)`, body rect height `40`) so 3-line EN/VI disclaimers never clip.

5. **`BPNotificationScheduler.reschedule` cancels pending 3-second test notifications (`App/Sources/Core/Services/BPNotificationScheduler.swift:80-84, 119-136`, `Tests/BPNotificationSchedulerTests.swift:98-114`)** — `[RESOLVED]`
   - **Resolution Verified:** Added `testIdentifierPrefix = "pulselog.reminder.test."` and `cancelScheduledRepeatingReminders()` used by `reschedule(...)` so foreground sync never cancels pending 3-second test notifications; verified with unit test assertions.

6. **Add EN+VI localization keys for secondary profile deletion (`App/Resources/Localizable.xcstrings`)** — `[RESOLVED]`
   - **Resolution Verified:** Added complete EN+VI entries for `"Delete Profile"`, `"Delete Profile?"`, and `"This removes this profile and its readings from this device."` (287 total EN+VI keys; 0 missing keys).

---

### P2 — Core Polish

7. **Unused `locale` parameter in `BPFormatting.formatDelta` (`Shared/BPFormatting.swift:38`)** — `[NOTE — ACCEPTED]`
   - `locale` is accepted for API consistency across `BPFormatting` helpers while returning compact signed integers (`+5`, `-3`). Safe and non-blocking.

---

## Section B: UI & Widget Fixes (Owner: `@bp-ui`)

### P0 — Swift 5.0 Compile Blocker (Caught in Round 2 Verification)

0. **SE-0286 single trailing-closure ambiguity on `ProfileEditorSheet` (`App/Sources/UI/Screens/Dashboard/DashboardView.swift:89-99`, `App/Sources/UI/Screens/Settings/SettingsView.swift:501-508`)** — `[RESOLVED]`
   - **Bug:** Adding `var onDelete: (() -> Void)? = nil` after `let onSave: (BPProfile) -> Void` on `ProfileEditorSheet` caused two call sites using single unlabeled trailing closures (`ProfileEditorSheet(existingProfile: nil) { created in ... }`) to hit Swift 5.0's SE-0286 backward scan targeting `onDelete` instead of `onSave`.
   - **Resolution Verified:** Updated both call sites (`DashboardView.swift:89-99` and `SettingsView.swift:501-508`) to pass explicit `onSave:` labels; all 3 `ProfileEditorSheet` call sites verified unambiguous under `SWIFT_VERSION = 5.0`.

---

### P1 — High-Priority Real-Device UX & Reliability Fixes

1. **Direct `.sheet(item:)` swap `.readingDetail` → `.editReading` can fail to present on real iPhones (`App/Sources/UI/Screens/MainTabView.swift:65-80`)** — `[RESOLVED]`
   - **Resolution Verified:** `ReadingDetailSheetView.onEdit` now dismisses `router.activeSheet = nil` and schedules `router.presentEditReading(targetID)` after 350ms on `@MainActor`.

2. **Unguarded `.onAppear` resets form fields after Camera / Paywall dismissal (`App/Sources/UI/Screens/Log/LogReadingSheetView.swift:46, 758-760`, `App/Sources/UI/Screens/Settings/SettingsView.swift:1057, 1156-1166`)** — `[RESOLVED]`
   - **Resolution Verified:** Guarded initial state population with `@State private var didPopulateInitialState = false` in both `LogReadingSheetView` and `ProfileEditorSheet`.

3. **Stale `pulseText` persists across subsequent 2-value OCR scans (`App/Sources/UI/Screens/Log/LogReadingSheetView.swift:947-955`)** — `[RESOLVED]`
   - **Resolution Verified:** Always assigns `pulseText = parsed.pulse.map(String.init) ?? ""` when a new OCR scan populates the form.

4. **JSON Backup restore on a fresh iPhone leaves user viewing an empty `"Me"` profile with duplicate primaries (`App/Sources/UI/DesignSystem/UIHelpers.swift:215-322`, `HistoryExportView.swift:441-446`, `SettingsView.swift:884-889`)** — `[RESOLVED]`
   - **Resolution Verified:** Centralized `BPBackupRestoreHelper.restore(...)` prevents duplicate `isPrimary = true` profiles, replaces untouched empty default primaries when an imported primary brings readings, and switches `preferences.selectedProfileID` to the imported profile owning restored readings when the active profile would otherwise be empty.

5. **HealthKit toggle & Sync Now alignment with real-device authorization (`App/Sources/UI/Screens/Settings/SettingsView.swift:743-783`)** — `[RESOLVED]`
   - **Resolution Verified:** Both `handleHealthKitToggle` and `performHealthKitSyncNow` require `granted && healthKit.isAuthorized` and present the Open Settings alert when not authorized.

6. **No UI to delete a secondary family profile (`App/Sources/UI/Screens/Settings/SettingsView.swift:105-114, 552-571, 976-997, 1118-1205`)** — `[RESOLVED]`
   - **Resolution Verified:** Added confirmation-gated secondary (`!profile.isPrimary`) profile deletion via both swipe actions in `SettingsView` and a destructive section inside `ProfileEditorSheet`, deleting associated `BPReading` records, resetting `selectedProfileID` to primary if active, and calling `resyncAll()`.

---

### P2 — UI & Widget Polish

7. **Deprecated `Color(UIColor)` initializer in Widget (`WidgetExtension/Sources/LatestReadingWidget.swift:401-465`)** — `[RESOLVED]`
   - All 11 occurrences updated to `Color(uiColor: UIColor { ... })`.
8. **ASCII digit filter on numeric vital fields (`App/Sources/UI/Screens/Log/LogReadingSheetView.swift:544`)** — `[RESOLVED]`
   - Tightened to `.filter { $0.isASCII && $0.isNumber }`.
9. **Doctor PDF `rangeTitle` with active category filter (`App/Sources/UI/Screens/History/HistoryExportView.swift:380-385`)** — `[RESOLVED]`
   - Appends active `selectedCategory.localizedShortTitleKey` when filtering non-empty readings.
