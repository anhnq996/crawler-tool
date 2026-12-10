# Static Code Audit Report — CribNote (`baby-tracker-ios`)

- **Scope:** Full static audit across all `39` Swift source/test files (`4` `Shared/`, `13` `App/Sources/Core/`, `15` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `5` `Tests/`), `App/Info.plist`, `App/BabyTracker.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/PrivacyInfo.xcprivacy`, `Assets.xcassets`, `scripts/generate_project.rb`, and `BabyTracker.xcodeproj/project.pbxproj`.
- **Host Environment Limitation:** Audited on Ubuntu Linux (`ruby`, `swiftc`, and `xcodebuild` are unavailable on this host). Runtime compilation, SwiftUI rendering, simulator UI tests, and physical iPhone StoreKit/notification/AirDrop tests were **not** executed here and must run on macOS (`xcodebuild test -scheme BabyTracker` or `ruby scripts/generate_project.rb` followed by `xcodebuild test`).

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Blocking / Correctness Issues

- **Format-Specifier Crash Guard in Onboarding Copy (`App/Sources/UI/Screens/Onboarding/OnboardingFlowView.swift` & `App/Resources/Localizable.xcstrings`):**
  - **Finding:** Converting `"100% free forever"` inside a `String(format:)` format string containing `%@` creates an invalid `% f` specifier prefix that crashes at runtime under `L10n.tr(..., arguments:)`.
  - **Fix:** Updated the key to `"1 baby stays completely free forever. Optional Lifetime Pro (%@) unlocks multi-baby profiles, AirDrop .cribnote caregiver merge, and Pediatrician PDF reports."` with dynamic `pro_lifetime_v1` price argument and validated `0` format-specifier mismatches across all `469` `L10n.tr` calls and `345` × `23` catalog entries.
- **0 remaining P0 static issues** (`0` delimiter balance errors, `0` Widget target isolation violations, `0` JSON/XML/plist syntax errors).

---

### P1 — High-Priority Logic, Localization, Concurrency, State & Lifecycle Fixes

1. **Paused Multi-Day Sleep Overlap Math (`App/Sources/Core/Services/WHOGrowthCalculator.swift`, `BabyExportSyncService.swift`, `Tests/WHOGrowthCalculatorTests.swift`)**
   - **Finding:** `WHOGrowthCalculator.dailySummary` and `BabyExportSyncService.drawDailySleepChart` previously clamped raw `startedAt...endedAt` wall-clock intervals per day rather than scaling `effectiveDurationSeconds` (`durationSeconds`), causing paused sleep intervals to overcount awake pause time or diverge between Summary and PDF chart totals.
   - **Fix:** Proportionally scaled `session.effectiveDurationSeconds` across `overlapWall / totalWall` so overnight splits remain exact while paused intervals never inflate daily sleep hours; added regression coverage in `WHOGrowthCalculatorTests`.

2. **Partner Sync Merge Bounds & Timestamp Invariants (`App/Sources/Core/Services/BabyExportSyncService.swift`)**
   - **Finding:** Updating existing `FeedingLog` and `GrowthMeasurement` records during `.cribnote` `mergeArchive` did not enforce `endedAt >= timestamp` or clamp imported weight/length/head-circumference values (`weightKg`, `lengthCm`, `headCircumferenceCm`).
   - **Fix:** Clamped imported `FeedingLog` end dates to `>= timestamp` and clamped `GrowthMeasurement` metrics (`0.3...40.0` kg, `20.0...130.0` cm length, `18.0...65.0` cm head circumference) on update, matching model validation bounds.

3. **23-Language Live Localization, Format Locale & `LanguagePickerView` (`Shared/L10n.swift`, `Shared/BabyEnums.swift`, `FeedingLog.swift`, `CNStoreManager.swift`, `LanguagePickerView.swift`, `SettingsView.swift`, `DashboardView.swift`, `TimelineLogView.swift`, `TrendsGrowthView.swift`)**
   - **Finding:** CribNote initially supported only `en` and `vi`, had inline `SettingsView` picker UI, hardcoded English strings in `FeedingLog.summaryText`, `"HC %@"`, `"%.1fh"`, `CNStoreManager` annual subtitle/fallback copy, and did not forward `locale` into `VolumeUnit.format` or `drawDailySleepChart` date formatting.
   - **Fix:**
     - Expanded `AppLanguages.all` in `Shared/L10n.swift` to `24` entries (`"system"` System Default + `23` locales matching Kanso), preserving `"cribnote.selectedLanguageCode"` storage key, `"system"` default, and `"no" -> "nb"` fallback.
     - Added searchable `LanguagePickerView.swift` using `L10n.tr(..., locale: locale)` for every UI string and wired it into `SettingsView.swift`.
     - Localized `FeedingLog.summaryText`, `VolumeUnit.format(..., locale:)`, `BabyAvatarTheme.localizedTitle(locale:)`, PDF headers/chart labels (`BabyExportSyncService`), and `CNStoreManager.refreshLocalizedCopy(locale:)`.
     - Populated `100%` of `App/Resources/Localizable.xcstrings` (`345` keys × `23` locales) and `App/Resources/InfoPlist.xcstrings` (`CFBundleDisplayName` × `23` locales), plus `Tests/L10nTests.swift` verifying all `24` options, `"no" -> "nb"` fallback, `100%` catalog coverage, and canonical format-specifier parity.

4. **StoreKit Load Flag, Timer Pause/Resume/Discard Tests & Pre-Existing P1 Lifecycle Guards (`CNStoreManager.swift`, `PaywallView.swift`, `BabyTimerEngineTests.swift`, `SettingsView.swift`, `DashboardView.swift`, `TrendsGrowthView.swift`, `QuickLogSheets.swift`)**
   - **Finding & Fixes:**
     - Added `hasLoadedProducts` to `CNStoreManager` so `PaywallView.task` avoids redundant product fetches while refreshing localized copy on locale updates.
     - Added `testNursingAndSleepPauseResumeAndDiscard()` in `Tests/BabyTimerEngineTests.swift` covering `pauseNursing`, `resumeNursing`, `discardNursing`, `toggleSleepPause`, and `discardSleep`.
     - Retained all prior lifecycle fixes: orphaned timer discard & multi-row last-baby guard in `SettingsView.deleteBabies(at:)`, `isDeleted`/baby-switch guards on `undoDiaperToast` and widget sync on sleep-type changes in `DashboardView`, `@MainActor` + pre-export cleanup in `TrendsGrowthView` / `SettingsView`, newline-aware `csvEscape`, safe clamped `DatePicker` bounds in `QuickLogSheets`, and unified Swift Charts `y: .value(...)` series labels in `TrendsGrowthView`.

---

## Architecture & Security Checks Verified

- **Persistent L/R Breastfeeding & Sleep Timers (`BabyTimerEngine`):** `@MainActor @Observable` persists `PersistedNursingState`, `PersistedSleepState`, and `nextRecommendedSideByBaby` immediately to App Group `UserDefaults` (`group.com.helpfulbench.babytracker`), computing live wall-clock durations and never getting stuck on Left/Right switches.
- **SwiftData, `.cribnote` Partner Sync, PDF & CSV Safety:** `BabyProfile` cascades (`deleteRule: .cascade`) to all 5 log models with default property values and zero `@Attribute(.unique)`. `BabyExportSyncService` performs UUID-deduplicated `.cribnote` merge (`incoming.updatedAt > existing.updatedAt`), `UIGraphicsPDFRenderer` (`612×792` US Letter) Pediatrician Visit PDFs, per-call `ISO8601DateFormatter` instances, RFC-4180 formula-safe CSV escaping, and `startAccessingSecurityScopedResource()` / `stopAccessingSecurityScopedResource()` wrapping for `.fileImporter` and `onOpenURL`.
- **StoreKit 2, Notifications, Concurrency & WidgetKit:** `CNStoreManager` verifies `Transaction.currentEntitlements` (`revocationDate == nil` + expiration check) and `AppStore.sync()` restore (`pro_lifetime_v1`, `pro_annual_v1`). All views use `Task { @MainActor in ... }` and 2-argument `.onChange`; `BabyTrackerWidget` imports only `SwiftUI` + `WidgetKit` + `Shared/` symbols and uses `Color.clear` for `.accessoryCircular` and `.accessoryRectangular`.

---

## Static Verification Summary (Post-Final-Edit, Linux Host)

- **Swift Source & Test Suite (`39` `.swift` files):** `0` comment/string-aware `{}`/`()`/`[]` mismatches, `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` 1-argument `.onChange`, `0` `TODO`/`FIXME`, `0` legacy brand references, `0` SwiftUI `.system(size:)` usages, clean Widget isolation (`SwiftUI` + `WidgetKit` only).
- **Localization & Specifiers:** `469` `L10n.tr` calls across `345` unique keys; exact `345`/`345` match in `App/Resources/Localizable.xcstrings` across `23` locales (`7,935` translated entries) + `1` key (`CFBundleDisplayName`) × `23` locales in `App/Resources/InfoPlist.xcstrings`; `0` format-specifier mismatches between Swift calls and any of the `23` locales.
- **Assets, Property Lists & Xcode Project:** `3` verified `1024×1024` AppIcon PNGs, valid JSON across `.storekit`/`.xcassets`/`.xcstrings`, valid XML/plist across both `Info.plist`, both `.entitlements`, both `PrivacyInfo.xcprivacy`, and `BabyTracker.xcodeproj/xcshareddata/xcschemes/BabyTracker.xcscheme`, plus `24` `knownRegions` and separated App/Widget target resource phases in `BabyTracker.xcodeproj/project.pbxproj` and `scripts/generate_project.rb`.
