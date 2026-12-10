# Static Code Audit Report — SignalPing (`bluetooth-finder-ios`)

- **Scope:** Full static audit across all 40 Swift source/test files (`Shared/`, `App/Sources/`, `WidgetExtension/Sources/`, `Tests/`), `App/Info.plist`, `WidgetExtension/Info.plist`, entitlements, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Authored and audited on Ubuntu Linux without Xcode/`swiftc`/`ruby`; project generation and runtime execution must run on macOS (`ruby scripts/generate_project.rb` then Xcode Build & Test).

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Blocking / Correctness Issues
- **None found** during independent audit (all SwiftData models, StoreKit 2 lifecycle, `nonisolated` CoreBluetooth/CoreLocation callbacks, Widget target isolation, XML plists/schemes, and 1024×1024 RGB icons passed on initial verification).

---

### P1 — High-Priority Reliability, Performance & UX Fixes

1. **Coalesced / Throttled `BLEScannerService` State Rebuilds (`App/Sources/Core/Services/BLEScannerService.swift`)**
   - **Finding:** `handleDiscovery(...)` previously called `rebuildSortedDevices()` synchronously on every incoming `didDiscover` advertisement while `CBCentralManagerScanOptionAllowDuplicatesKey: true` was active, causing excessive `@Observable` re-computations in crowded BLE environments.
   - **Fix:** Added `scheduleRebuild(immediate:)` coalescing updates via `pendingRebuildTask` and `lastRebuildAt` at a maximum 4 Hz (`0.25s`) refresh cadence, rebuilding immediately only when a brand-new `peripheralUUID` is first discovered. Cancelled `pendingRebuildTask` cleanly in `stopScanning()` and `clearDiscovered()`.

2. **`SimulatedBLEScanner` Lifecycle Leak When Opened from Saved Tab (`App/Sources/UI/Screens/Radar/DeviceFinderView.swift`)**
   - **Finding:** Opening a saved simulated device (`isSimulatedHint == true`) while `preferences.isDemoModeEnabled == false` started `SimulatedBLEScanner`'s 400ms timer loop in `.onAppear` without stopping it in `.onDisappear`.
   - **Fix:** Added `@State private var didStartLocalSimulator = false`, only starting `simulatedScanner` if it was not already running, and stopping it in `.onDisappear` whenever `!preferences.isDemoModeEnabled`.

3. **Pre-Location Free Tier Check Before GPS Capture (`App/Sources/UI/Screens/Radar/DeviceFinderView.swift`)**
   - **Finding:** `dropLastSeenPin()` invoked `locationPinService.requestCurrentLocationPin()` before verifying `storeManager.canSaveNewDevice(currentSavedCount:)` on unsaved devices, risking capturing a GPS pin only to discard it when presenting the paywall.
   - **Fix:** Enforced the free-tier saved device check at the top of `dropLastSeenPin()` before requesting location permission or coordinates, triggering `pendingPaywallAfterSheetDismiss` + `dismiss()` (when presented in a sheet) or `router.showPaywall = true` immediately.

4. **Stale Geocoding Callback Race in `LocationPinService` (`App/Sources/Core/Services/LocationPinService.swift`)**
   - **Finding:** `handleCoordinateUpdate(...)` resumed `pendingContinuation` after awaiting `CLGeocoder.reverseGeocodeLocation`, allowing an older in-flight geocode request to resolve a newer `requestCurrentLocationPin()` continuation if requests overlapped or timed out.
   - **Fix:** Added a per-request `activeRequestID: UUID?` token generated in `requestCurrentLocationPin()`, cleared in `finishPending(with:)`, and verified both in the 10-second timeout task and after `await Self.resolveFriendlyLabel(...)` before resuming the continuation.

5. **Widget Snapshot Sync After Finding/Telemetry Edits & Standard SF Symbol (`App/Sources/UI/Screens/Radar/DeviceFinderView.swift`, `RadarScanView.swift`)**
   - **Finding:** `markAsFound()` and `persistLiveTelemetryIfSaved()` updated `SavedBLEDevice` RSSI/distance fields without persisting pending telemetry on disappear or calling `SignalPingSyncService.syncAll(...)`; additionally, `RadarScanView.swift` used `"waveform.badge.magnifyingglass"`.
   - **Fix:** Tracked `hasUnsavedTelemetryChanges`, saved `ModelContext` and synced WidgetKit via `syncWidget()` in both `markAsFound()` and `.onDisappear`, and updated `RadarScanView.swift` to standard iOS SF Symbol `"waveform.and.magnifyingglass"`.

---

## Static Verification Checklist (Post-Final-Edit)

All checks verified via Python static analysis script on Ubuntu Linux (zero errors):
- Validated JSON syntax for `App/Resources/Localizable.xcstrings` (`237` keys, 100% EN+VI parity and matching `%@`/`%d`/`%.1f` format specifiers), `App/Resources/InfoPlist.xcstrings` (`CFBundleDisplayName`, `NSBluetoothAlwaysUsageDescription`, `NSLocationWhenInUseUsageDescription`), `App/Configuration.storekit`, and all `Assets.xcassets/**/Contents.json` catalogs.
- Validated XML well-formedness for `App/Info.plist`, `App/BluetoothFinder.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, and the `BluetoothFinder.xcscheme` heredoc inside `scripts/generate_project.rb`.
- Verified comment- and string-aware delimiter balance (`{}`, `()`, `[]`) across all `40` `.swift` files (`4` Shared, `30` App, `2` Widget, `4` Tests).
- Verified all 3 `1024×1024` RGB AppIcons (`AppIcon-Light-1024.png`, `AppIcon-Dark-1024.png`, `AppIcon-Tinted-1024.png`).
- Confirmed zero `Dictionary(uniqueKeysWithValues:)`, zero `String(localized:)` outside `Shared/L10n.swift`, zero deprecated 1-arg `.onChange`, zero `TODO`/`FIXME` placeholders, clean Widget target isolation (referencing only `Shared/` symbols with `Color.clear` accessory backgrounds), and exact identifier/StoreKit/AppGroup consistency (`com.helpfulbench.bluetoothfinder`, `group.com.helpfulbench.bluetoothfinder`, `9S62582432`, `pro_lifetime_v1` `$7.99`, `pro_annual_v1` `$3.99`, `_applicationInternalID = 500000001`, `signalping://`).
