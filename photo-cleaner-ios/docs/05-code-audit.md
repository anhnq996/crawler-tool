# Static Code Audit Report — CleanRoll (`photo-cleaner-ios`)

- **Scope:** Full code-level audit across all **42** Swift source/test files (`4` `Shared/`, `14` `App/Sources/Core/`, `17` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `5` `Tests/`), `App/Info.plist`, `App/PhotoCleaner.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings` (`260` keys × `23` locales), `App/Resources/InfoPlist.xcstrings` (`2` keys × `23` locales), `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/PrivacyInfo.xcprivacy`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Audited and verified at code level on Ubuntu Linux without macOS Xcode / `xcodebuild` / `ruby`; no runtime compilation, Simulator/device Photos testing, or StoreKit 2 purchase execution was run on Linux. On macOS, run `ruby scripts/generate_project.rb` to regenerate `PhotoCleaner.xcodeproj` and run `xcodebuild test`.

---

## Summary of Issues Found & Resolved (Baseline + Upgrade Audit)

### P0 — Compile / Correctness / Test Fixes Resolved

1. **`CGFloat` Referenced Without `CoreGraphics` in `Shared/AppConstants.swift` (Baseline)**
   - **Finding:** `Shared/AppConstants.swift` imported only `Foundation` while declaring `CGFloat`.
   - **Fix:** Changed `AppConstants.thumbnailTargetDimension` to `Double = 128` and converted via `CGFloat(AppConstants.thumbnailTargetDimension)` in `PhotoLibraryScanner.swift`.

2. **Failing Unit Test Assertion in `Tests/CleanerReportServiceTests.swift:21`**
   - **Finding:** `testCSVFormulaInjectionEscaping` passed `notes: "\t+SUM(1,2)"` to `CleaningHistoryEntry.init`, which invokes `CleaningHistoryEntry.sanitizeNotes(_:)` (`trimmingCharacters(in: .whitespacesAndNewlines)`), stripping the leading `\t` so `entry.notes` becomes `"+SUM(1,2)"`. The assertion checked `csv.contains("\"'\t+SUM")` instead of `csv.contains("\"'+SUM")`, which would fail under `xcodebuild test`.
   - **Fix (`Tests/CleanerReportServiceTests.swift`, `CleanerReportService.swift`):** Updated line 21 to `XCTAssertTrue(csv.contains("\"'+SUM"))` and hardened `CleanerReportService.csvEscape(_:)` to also escape formula triggers (`=`, `+`, `-`, `@`, `\t`, `\r`) preceded by leading spaces or newlines.

---

### P1 — Concurrency, PhotoKit, StoreKit 2, Localization & Accessibility Fixes

1. **Stale Scan Task State Clobber & Cancellation Hygiene (`App/Sources/Core/Services/PhotoLibraryScanner.swift`)**
   - **Finding:** Rapidly calling `startScan(...)` (e.g., toggling sensitivity presets or Demo mode while a batch scan was running) cancelled the prior `scanTask` and started a new task, but the cancelled task checked `if Task.isCancelled { isScanning = false; phase = .cancelled }` after `Task.detached` resumed—allowing an older cancelled scan to overwrite the newer active scan's state. Additionally, `thumbnailCache.setObject` omitted `cost:` (disabling `totalCostLimit`) and `fetchPHImage` did not cancel in-flight `PHImageManager` requests on SwiftUI task cancellation.
   - **Fix (`PhotoLibraryScanner.swift`):**
     - Added `activeScanToken` UUID generation guard across `startScan`, `cancelScan`, `exitDemoMode`, `runDemoScan`, `runRealPhotosScan`, and `finalizeScanResults` so superseded/cancelled tasks exit silently without mutating active scan state.
     - Passed byte `cost:` (`bytesPerRow * height`) to `thumbnailCache.setObject(...)` and cleared `thumbnailCache.removeAllObjects()` on `startScan` and `exitDemoMode`.
     - Wrapped `PHImageManager.default().requestImage` in `withTaskCancellationHandler` inside `fetchPHImage` to cancel superseded image decodes cleanly while guarding continuation resumption with `NSLock`.
     - Guarded `if assets.count > 0` inside `PHPhotoLibrary.shared().performChanges` in `commitStagedDeletions`.

2. **`FileTimestamp` Required Reason API Removal & Strict Concurrency Box (`App/Sources/Core/Services/VideoCompressorService.swift`)**
   - **Finding:** `VideoCompressorService.compressItem` called `FileManager.default.attributesOfItem(atPath: outputURL.path)` (classified by Apple as a `FileTimestamp` Required Reason API) solely to read `[.size]`, and captured mutable `var createdID` inside `performChanges`.
   - **Fix (`VideoCompressorService.swift`):** Replaced `attributesOfItem(atPath:)` with `outputURL.resourceValues(forKeys: [.fileSizeKey]).fileSize` (reading only byte size with zero FileTimestamp API access) and wrapped `createdID` in `LockedStringBox` (`@unchecked Sendable`).

3. **StoreKit 2 Reload Gate, Guideline `3.1.2` Disclosures & Restore Error Hygiene (`App/Sources/Core/Services/CleanerStoreManager.swift`, `App/Sources/UI/Screens/Paywall/PaywallView.swift`)**
   - **Finding:** `PaywallView.task` checked `if storeManager.packages.isEmpty`, which was always `false` because `CleanerStoreManager.init()` seeds `deterministicFallbackPackages()`. Thus, if initial launch `loadProducts()` failed offline, opening `PaywallView` later never retried `Product.products(for:)`. Also, `PaywallView.legalSection` omitted the `Annual Pro` auto-renewal and 24-hour cancellation disclosures, and `restorePurchases()` could retain an `AppStore.sync()` error string even when `isPro` verified `true`.
   - **Fix:** Added `hasLoadedProducts`, `lifetimePriceDisplay`, `annualPriceDisplay`, and `refreshLocalizedCopy(locale:)` in `CleanerStoreManager`, cleared `errorMessage` when `restorePurchases()` restores `isPro`, updated `PaywallView.task` to guard on `!storeManager.hasLoadedProducts`, cleared `statusBanner = nil` before purchase/restore taps, added Free/Pro comparison headers, and added complete Guideline `3.1.2` dynamic pricing/auto-renewal/24h cancellation copy plus online Privacy/EULA/Support/Manage Subscriptions links.

4. **23-Language Live Localization & HelpfulBench URLs (`Shared/L10n.swift`, `Shared/AppConstants.swift`, `LanguagePickerView.swift`, `SettingsView.swift`, `StorageCleanerWidget.swift`)**
   - **Finding:** Expanded from 2 locales (`en`, `vi`) to 24 selector entries (`"system"` + 23 locales: `en`, `en-GB`, `vi`, `ja`, `ko`, `de`, `fr`, `es`, `it`, `pt-BR`, `pt-PT`, `nl`, `pl`, `sv`, `da`, `nb`, `fi`, `cs`, `tr`, `zh-Hans`, `zh-Hant`, `th`, `id`), keeping `storageKey = "cleanroll.selectedLanguageCode"`, `"system"` default, and adding Norwegian `"no" -> "nb"` macro-code fallback in `L10n.localizationBundle(for:)`.
   - **Fix:**
     - Added searchable `LanguagePickerView.swift` using `L10n.tr(..., locale: locale)` for all visible text and wired it into `SettingsView.swift`.
     - Propagated `@Environment(\.locale)` and `locale`-aware `Date.FormatStyle`, enum titles, CSV export labels, and `%lld` format specifiers across all App UI screens and `StorageCleanerWidget`.
     - Updated `Shared/AppConstants.swift` with `privacyPolicyURL = https://helpfulbench.com/apps/cleanroll/privacy`, `supportURL = https://helpfulbench.com/apps/cleanroll/support`, and `appleStandardEULAURL`, wired in both `SettingsView` and `PaywallView` while preserving the offline `PrivacyInfoSheetView`.

5. **Accessibility, Reduce Motion, Dynamic Type, High Contrast & SwiftData Safety**
   - Added `@Environment(\.accessibilityReduceMotion)` guards in `MainTabView`, `OnboardingFlowView`, `FullResComparisonSheetView`, and `SwipeDeclutterView` (disabling card tilt and animated transitions when enabled).
   - Replaced hardcoded `.system(size: ...)` fonts with relative Dynamic Type text styles across `Typography.swift`, `OnboardingFlowView`, `PaywallView`, `ReviewBinSheetView`, `SmartCleanView`, and `SwipeDeclutterView`.
   - Added `traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled` support in `ThemeColors.swift` and `.accessibilityLabel` / `.accessibilityHidden(true)` attributes across `UIHelpers.swift`, `SmartCleanView`, `FullResComparisonSheetView`, `SwipeDeclutterView`, `PaywallView`, and `StorageCleanerWidget`.
   - Synced `WidgetSnapshotStore.save(summary)` synchronously in `WidgetSyncService.syncAll` and on `.background` scene transitions in `CleanRollApp`.

---

## Verified Architecture & Safety Invariants

- **Honest Free Tier & Always-Free Rescue:** Full on-device scan is unlimited and free; free users get `50` deletions/day (`AppConstants.freeDailyDeleteLimit`); rescuing or unstaging items from `ReviewBinSheetView` and undoing in `SwipeDeclutterView` are always 100% free.
- **Zero-Fear Two-Step Deletion:** Confirming deletion invokes `PHPhotoLibrary.shared().performChanges { if assets.count > 0 { PHAssetChangeRequest.deleteAssets(assets) } }` with clear UI guidance noting Apple Photos retains items in *Recently Deleted* for 30 days.
- **Memory-Bounded Large-Library Engine:** `PhotoLibraryScanner` processes `PHAsset`s in `40`-item chunks inside `autoreleasepool` using `128×128` local thumbnails (`isNetworkAccessAllowed = false`) and a cost-bounded `NSCache` (`140` entries / `24 MB`) with task-cancellation support.
- **WidgetKit Isolation:** `WidgetExtension` imports only `SwiftUI` and `WidgetKit` (referencing `Shared/` symbols only; zero `Core/` or `SwiftData` references) and renders `Color.clear` inside `.containerBackground(for: .widget)` for `.accessoryCircular` and `.accessoryRectangular`.

---

## Static Verification Summary (Post-Final-Edit, Linux)

- **Swift Delimiters & Code Rules (`42` `.swift` files):** 100% balanced `{}`/`()`/`[]` outside comments/strings; `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` 1-arg `.onChange`, `0` `UIKit`/`CoreGraphics` imports in `Shared/`, `0` `TODO`/`FIXME`, `0` legacy non-HelpfulBench bundle ID references anywhere in `photo-cleaner-ios/`.
- **Localization (`App/Resources/Localizable.xcstrings` & `App/Resources/InfoPlist.xcstrings`):** `260` `L10n.tr` keys in `Localizable.xcstrings` + `2` keys (`CFBundleDisplayName`, `NSPhotoLibraryUsageDescription`) in `InfoPlist.xcstrings` verified 100% translated across all `23` locales (`0` missing, `0` unused, `0` empty, `100%` format specifier parity).
- **Project & Compliance Checks:** `scripts/generate_project.rb` defines `24` `KNOWN_REGIONS`, `SWIFT_VERSION = 5.0`, `IPHONEOS_DEPLOYMENT_TARGET = 17.0`, `DEVELOPMENT_TEAM = 9S62582432`, and separate App/Widget `PrivacyInfo.xcprivacy` build resources (`ruby` not installed on this Linux host, no `.xcodeproj` generated); `validate-privacy-manifest.py` exits `0`; `accessibility-audit.py` reports **`critical=0 high=0 medium=0 low=11`**; `app-store-compliance-guard.sh` reports **`CLEAR.`** (`critical=0 high=1 medium=1`).
