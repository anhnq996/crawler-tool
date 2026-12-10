# Static Code Audit Report — CleanRoll (`photo-cleaner-ios`)

- **Scope:** Full static audit across all 40 Swift source/test files (`Shared/`, `App/Sources/`, `WidgetExtension/Sources/`, `Tests/`), `App/Info.plist`, `App/PhotoCleaner.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Authored and audited on Ubuntu Linux without Xcode/`swiftc`/`ruby`; runtime compilation, Simulator/device Photos testing, and StoreKit 2 purchase flow verification must run on macOS (`ruby scripts/generate_project.rb` then Xcode Build & Test).

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Blocking / Compile Correctness Issues Fixed

1. **`CGFloat` Referenced Without `CoreGraphics` in `Shared/AppConstants.swift`**
   - **Finding:** `Shared/AppConstants.swift` imported only `Foundation` while declaring `public static let thumbnailTargetDimension: CGFloat = 128`, which can fail compilation with `cannot find type 'CGFloat' in scope` on iOS SDKs where `CoreGraphics` is not implicitly re-exported.
   - **Fix:** Changed `AppConstants.thumbnailTargetDimension` to `Double = 128` (keeping `Shared/` pure `Foundation`-only) and converted with `CGFloat(AppConstants.thumbnailTargetDimension)` at the `CGSize` call site in `App/Sources/Core/Services/PhotoLibraryScanner.swift`.

---

### P1 — Reliability, Concurrency & UX Fixes

2. **Demo Library Toggle Desync in `SettingsView` & `PhotoLibraryScanner`**
   - **Finding:** Toggling **Use Built-in Demo Library** OFF when Photos permission was not granted left `scanner.isDemoMode == true` and demo assets active; toggling it ON while a real scan was running was ignored by `!scanner.isScanning`.
   - **Fix:** Added `PhotoLibraryScanner.exitDemoMode(storeManager:modelContext:)` to cancel active scans, clear demo state/clusters/staged IDs, restore permission status, reset `storageBreakdown`, and sync `WidgetSyncService`. Updated `SettingsView` `.onChange(of: preferences.useDemoLibrary)` and `.onChange(of: preferences.sensitivityPreset)` so switching modes or presets cancels any active scan and restarts or exits cleanly.

3. **Rapid Double-Tap / Drag Race in `SwipeDeclutterView`**
   - **Finding:** `commitSwipe(item:stageForDeletion:)` slept `160ms` during the card exit animation before calling `scanner.recordSwipeDecision(...)` without locking out button taps or drag gestures, allowing rapid taps to push duplicate `SwipeActionRecord` entries onto `swipeUndoStack`.
   - **Fix:** Added `@State private var isAnimatingSwipe = false` in `App/Sources/UI/Screens/Swipe/SwipeDeclutterView.swift`, guarded `handleDragEnd` and `commitSwipe` against re-entrancy, disabled card hit-testing and action buttons during the `160ms` transition, and reset `isAnimatingSwipe` in a `defer` block.

4. **Synchronous Re-Clustering on `@MainActor` After Confirmed Deletion (`PhotoLibraryScanner`)**
   - **Finding:** `PhotoLibraryScanner.commitStagedDeletions(...)` ran `DuplicateClusterEngine.cluster(items: allAssets, preset: preset)` synchronously on `@MainActor`, risking main-thread UI stalls on large libraries.
   - **Fix:** Captured `let remainingItems = allAssets` and offloaded `DuplicateClusterEngine.cluster(items: remainingItems, preset: preset)` onto `await Task.detached(priority: .userInitiated) { ... }.value`.

---

## Verified Architecture & Safety Invariants

- **Honest Free Tier & Always-Free Rescue:** Full on-device scan is unlimited and free; free users get `50` deletions/day (`AppConstants.freeDailyDeleteLimit`); rescuing or unstaging items from `ReviewBinSheetView` and undoing in `SwipeDeclutterView` are always 100% free.
- **Zero-Fear Two-Step Deletion:** Confirming deletion invokes `PHPhotoLibrary.shared().performChanges { PHAssetChangeRequest.deleteAssets(assets) }` with clear UI guidance noting Apple Photos retains items in *Recently Deleted* for 30 days.
- **Memory-Bounded Large-Library Engine:** `PhotoLibraryScanner` processes `PHAsset`s in `40`-item chunks inside `autoreleasepool` using `128×128` local thumbnails (`isNetworkAccessAllowed = false`) and a bounded `NSCache` (`140` entries / `24 MB`).
- **SwiftUI Modal & Export Safety:** `AppRouter` sequences paywall handoff after `ReviewBinSheetView` or detail sheets dismiss; `SettingsView` deletes temporary CSV/JSON files upon `ShareSheet` dismissal; `CleanerReportService` escapes leading CSV formula characters (`=`, `+`, `-`, `@`, `\t`, `\r`) and uses per-call `ISO8601DateFormatter`s.
- **WidgetKit Isolation:** `WidgetExtension` references only `Shared/` symbols and renders `Color.clear` inside `.containerBackground(for: .widget)` for `.accessoryCircular` and `.accessoryRectangular`.

---

## Static Verification Checklist (Post-Final-Edit)

All checks verified via Python static analysis script on Ubuntu Linux (zero errors):
- Validated JSON syntax for `App/Resources/Localizable.xcstrings` (`240` keys, 100% EN+VI parity and matching printf format specifiers), `App/Resources/InfoPlist.xcstrings`, `App/Configuration.storekit` (`_applicationInternalID = 500000002`, `pro_lifetime_v1` `$12.99`, `pro_annual_v1` `$5.99`), and all `Assets.xcassets/**/Contents.json` catalogs.
- Validated XML well-formedness for `App/Info.plist`, `App/PhotoCleaner.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, and the `PhotoCleaner.xcscheme` heredoc inside `scripts/generate_project.rb`.
- Verified comment- and string-aware delimiter balance (`{}`, `()`, `[]`) across all 40 `.swift` files.
- Verified `1024×1024` AppIcons (`AppIcon-Light-1024.png` and `AppIcon-Dark-1024.png` in pure `RGB` without alpha; `AppIcon-Tinted-1024.png` `1024×1024`).
- Confirmed zero `Dictionary(uniqueKeysWithValues:)`, zero `String(localized:)` outside `Shared/L10n.swift`, zero `CGFloat`/UIKit imports in `Shared/`, zero deprecated 1-arg `.onChange`, zero iOS 18-only APIs, and isolated named in-memory `ModelContainer`s in `Tests/CleanerReportServiceTests.swift`.
