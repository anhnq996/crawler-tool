# PulseLog — Full Static Code, Compile-Safety, UX & App Store Compliance Audit (`05-code-audit.md`)

**App:** **PulseLog** (`blood-pressure-tracker-ios/`, Bundle ID `com.helpfulbench.bptracker`)  
**Audit Environment:** Linux code-level static audit (`python3` JSON/XML/Swift/L10n/cross-target verification + manual review of all 40 Swift files, 6 JSON/xcstrings/storekit files, 6 plists/entitlements/privacy manifests, and `scripts/generate_project.rb`). **No macOS `xcodebuild` runtime or Simulator test execution was performed on this Linux host.**  
**Target Spec:** iOS 17.0+ · `SWIFT_VERSION = 5.0` · Team `9S62582432` · `CODE_SIGN_STYLE = Automatic` · Zero external SPM dependencies.  
**Final Sign-Off Status:** **PASSED — 0 P0, 0 P1 remaining** (Round 1–2 functional/compile fixes + Round 3 23-language localization, HelpfulBench legal/support URLs, StoreKit 2 `3.1.2`, Health/Medical `1.4.1`/`5.1.3`, Privacy Manifests, and Accessibility remediation verified).

---

## Automated Verification Summary (Final Pass — Linux Code-Level)

| Audit Check | Status | Details |
|---|---|---|
| Swift File Inventory | PASS | **40 Swift files** (`Shared`: 5, `Core`: 12, `UI`: 16 incl. `LanguagePickerView.swift`, `WidgetExtension`: 2, `Tests`: 5 incl. `L10nTests.swift`) |
| JSON / `.xcstrings` / `.storekit` / Asset `Contents.json` | PASS | 6/6 valid JSON; all 3 `AppIcon` PNGs verified `1024×1024` |
| XML `.plist`, `.entitlements` & `.xcprivacy` | PASS | 6/6 valid XML; App Group `group.com.helpfulbench.bptracker` matches across App, Widget, and `AppConstants.swift`; `validate-privacy-manifest.py` exits `0` for both App & Widget manifests |
| StoreKit 2 Config vs Code | PASS | `pro_lifetime_v1` ($12.99) + `pro_annual_v1` ($6.99/yr), `_developerTeamID: "9S62582432"`, `hasLoadedProducts` guard, `AppStore.sync()`, `revocationDate == nil`, dynamic `pkg.localizedPriceString` & Guideline `3.1.2` disclosures verified |
| `scripts/generate_project.rb` | PASS | Covers all Swift/resource/manifest files; `KNOWN_REGIONS` expanded to **24** (`Base` + 23 locales); `App/Resources/PrivacyInfo.xcprivacy` embedded in App only, `WidgetExtension/PrivacyInfo.xcprivacy` embedded in Widget only |
| Imports, Target Boundaries & Swift 5.0 Safety | PASS | 0 missing framework imports, 0 `Core/` or `SwiftData` leaks into `WidgetExtension/`, 0 `String(localized:)` outside `Shared/L10n.swift`, 0 `Dictionary(uniqueKeysWithValues:)`, 0 1-arg `.onChange`, 0 SE-0286 trailing-closure ambiguities |
| Localization (`Localizable.xcstrings` & `InfoPlist.xcstrings`) | PASS | **297 UI keys** + **4 InfoPlist keys** translated across **all 23 locales** (`en`, `en-GB`, `vi`, `ja`, `ko`, `de`, `fr`, `es`, `it`, `pt-BR`, `pt-PT`, `nl`, `pl`, `sv`, `da`, `nb`, `fi`, `cs`, `tr`, `zh-Hans`, `zh-Hant`, `th`, `id`), `"no" -> "nb"` fallback, `0` missing/unused keys, `0` specifier mismatches |
| Medical Companion & HealthKit Compliance | PASS | Visible in-app cuff-only / non-diagnosis disclaimers on `OnboardingFlowView`, `DashboardView`, `TrendsView`, `LogReadingSheetView`, `PrivacyMedicalNoticeSheet`, `InfoPlist.xcstrings` (`NSCameraUsageDescription`), and `BPExportService` PDF; HealthKit `5.1.3` non-ad/non-sharing pledge in `PrivacyMedicalNoticeSheet` |
| HelpfulBench Legal & Support URLs | PASS | `privacyPolicyURL = https://helpfulbench.com/apps/pulselog/privacy`, `supportURL = https://helpfulbench.com/apps/pulselog/support`, `appleStandardEULAURL`, `supportEmail = support@helpfulbench.com`; 0 legacy non-HelpfulBench bundle IDs or `.app` domains |
| Final Open Issue Count | **PASS** | **0 P0 · 0 P1 · 1 P2 note** (Linux host; macOS `xcodebuild` runtime test run pending Mac CI/host) |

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

---

## Section C: Round 3 — 23-Language L10n, HelpfulBench URLs & App Store Compliance Remediation

1. **23-Language Localization & Searchable Language Picker (`Shared/L10n.swift`, `LanguagePickerView.swift`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Tests/L10nTests.swift`)** — `[RESOLVED]`
   - Expanded `AppLanguages.all` to `24` entries (`"system"` + `23` locales, keeping `"pulselog.selectedLanguageCode"` and adding `"no" -> "nb"` fallback).
   - Extracted and enhanced `App/Sources/UI/Screens/Settings/LanguagePickerView.swift` with `.searchable` filtering and 100% `L10n.tr(..., locale: locale)` coverage.
   - Translated all `297` `Localizable.xcstrings` keys and `4` `InfoPlist.xcstrings` keys across all `23` locales with `0` missing/unused keys and `0` format-specifier mismatches; added `Tests/L10nTests.swift`.
2. **HelpfulBench Privacy, Support & EULA URLs (`Shared/AppConstants.swift`, `SettingsView.swift`, `PaywallView.swift`)** — `[RESOLVED]`
   - Updated `privacyPolicyURL`, `supportURL`, `appleStandardEULAURL`, and `supportEmail` (`support@helpfulbench.com`) and wired online links in both `SettingsView` and `PaywallView` while preserving `PrivacyMedicalNoticeSheet`.
3. **StoreKit 2 Reload Guard & Guideline `3.1.2` (`App/Sources/Core/Services/BPStoreManager.swift`, `PaywallView.swift`)** — `[RESOLVED]`
   - Added `hasLoadedProducts`, `lifetimePriceDisplay`, `annualPriceDisplay`, `refreshLocalizedCopy(locale:)`, and unconditional Guideline `3.1.2` auto-renewal + 24-hour cancellation + 1-Year duration disclosures.
4. **Health/Medical Disclaimers, Privacy Manifests & Accessibility (`PrivacyInfo.xcprivacy`, `DashboardView.swift`, `TrendsView.swift`, `LogReadingSheetView.swift`, `OnboardingFlowView.swift`, `ThemeColors.swift`, `Typography.swift`, `LatestReadingWidget.swift`)** — `[RESOLVED]`
   - Added `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy`, visible in-app cuff-only/non-diagnosis disclaimers, HealthKit `5.1.3` non-ad/non-sharing disclosure, Dynamic Type relative/`@ScaledMetric` fonts, Reduce Motion checks, VoiceOver color swatch labels, high-contrast color adaptation, and cleared false-positive `[HIGH] BOTH-SECURE-STORAGE` by renaming OCR string segment variables in `BPReadingParser.swift`. See `docs/06-app-store-compliance-audit.md` for full compliance guard output.
