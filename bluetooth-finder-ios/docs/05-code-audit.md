# Static Code Audit Report — SignalPing (`bluetooth-finder-ios`)

- **Scope:** Full static audit across all `41` Swift source/test files (`4` `Shared/`, `31` `App/Sources/`, `2` `WidgetExtension/Sources/`, `4` `Tests/`), `App/Info.plist`, `WidgetExtension/Info.plist`, entitlements, `App/Configuration.storekit`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/PrivacyInfo.xcprivacy`, `App/Resources/Localizable.xcstrings` (`248` keys × `23` locales), `App/Resources/InfoPlist.xcstrings` (`3` keys × `23` locales), `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Authored and audited on Ubuntu Linux without Xcode, `swiftc`, or `ruby` installed; `ruby -c scripts/generate_project.rb`, `ruby scripts/generate_project.rb`, and `xcodebuild test` must execute on macOS.

---

## Summary of P0 / P1 / P2 Issues Found & Resolved

### 1. CoreBluetooth `CBCentralManager` State Machine Edge Case (`App/Sources/Core/Services/BLEScannerService.swift`)
- **Finding:** `startScanning()` handled `.poweredOn`, `.unsupported`, and `.unauthorized`, but fell through to `isScanning = true` if `centralManager` already existed in `.poweredOff` or `.resetting`, leaving the UI claiming to scan without an error banner. Also added `refreshLocalizedMessages(locale:)` so active error banners re-render immediately upon in-app language changes.
- **Fix:** Routed all existing non-`.poweredOn`/non-`.unknown` manager states in `startScanning()` through `handleBluetoothStateUpdate(manager.state)`, keeping `isScanning = false` and displaying the localized Bluetooth state notice.

### 2. StoreKit 2 `hasLoadedProducts` Guard, Dynamic Pricing & Guideline `3.1.2` (`BLEStoreManager.swift`, `PaywallView.swift`)
- **Finding:** `BLEStoreManager` lacked a `hasLoadedProducts` flag, causing `PaywallView.task` (`if storeManager.packages.isEmpty`) to never retry loading live StoreKit 2 products after an offline launch (because `init` pre-populates deterministic fallback packages). Additionally, `PaywallView.legalSection` omitted the Annual Pro duration (`1 Year`), localized price, auto-renewal notice, and 24-hour cancellation deadline required by App Review Guideline `3.1.2`, and `restorePurchases()` did not clear a prior transient `errorMessage` after entitlements refreshed to `isPro == true`.
- **Fix:** Added `hasLoadedProducts` + `loadProducts(force:)`, `lifetimePriceDisplay` / `annualPriceDisplay` using `pkg.localizedPriceString`, localized `refreshLocalizedCopy(locale:)`, cleared stale `errorMessage` on successful restore, updated the annual package subtitle to `"1 Year · Auto-renewable · Cancel anytime"`, added `"Included Features"` / `"Free"` / `"Pro"` headers, and added full Guideline `3.1.2` auto-renewal & 24-hour cancellation copy in `PaywallView.swift`.

### 3. 23-Language Live L10n & HelpfulBench URLs (`Shared/L10n.swift`, `AppConstants.swift`, `LanguagePickerView.swift`, `SettingsView.swift`, all UI views)
- **Finding:** `L10n.swift` previously supported only `en` and `vi` with no `"no" -> "nb"` fallback, `SettingsView.swift` used a simple inline `Picker`, and `AppConstants.swift` pointed `privacyPolicyURL` at a GitHub markdown file without a dedicated online `supportURL`.
- **Fix:**
  - Expanded `Shared/L10n.swift` to `24` `AppLanguages.all` entries (`"system"` + `23` locales: `en`, `en-GB`, `vi`, `ja`, `ko`, `de`, `fr`, `es`, `it`, `pt-BR`, `pt-PT`, `nl`, `pl`, `sv`, `da`, `nb`, `fi`, `cs`, `tr`, `zh-Hans`, `zh-Hant`, `th`, `id`), preserving `"signalping.selectedLanguageCode"`, `"system"` default, and `"no" -> "nb"` fallback.
  - Added searchable `LanguagePickerView.swift` (`L10n.tr(..., locale: locale)` for all text) and wired it into `SettingsView.swift`, plus `@Environment(\.locale)` propagation across all views, `BLEDeviceCategory`, `ProximityZone`, `DistanceUnit`, `TrendDirection`, and `WidgetSnapshot`.
  - Translated `100%` of `App/Resources/Localizable.xcstrings` (`248` keys) and `App/Resources/InfoPlist.xcstrings` (`3` keys) across all `23` locales with exact format-specifier parity.
  - Updated `Shared/AppConstants.swift` to `privacyPolicyURL = https://helpfulbench.com/apps/signalping/privacy`, `supportURL = https://helpfulbench.com/apps/signalping/support`, `appleStandardEULAURL = https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`, and `supportEmail = "support@helpfulbench.com"`, wiring online Privacy Policy, Support, and EULA links in both `SettingsView` and `PaywallView` while keeping the offline `PrivacyInfoSheetView` intact.
  - Added `cleanupTempShareFile()` and `UIPasteboard` clipboard fallback in `SettingsView.swift`.

### 4. Accessibility & Privacy Manifest Compliance (`ThemeColors.swift`, `Typography.swift`, `PrivacyInfo.xcprivacy`, `scripts/generate_project.rb`)
- **Finding:** Baseline `accessibility-audit.py` flagged `16` medium findings (`7` high-contrast color checks in `ThemeColors.swift`, `6` fixed `.system(size:)` usages across `Typography.swift`, `OnboardingFlowView.swift`, `PaywallView.swift`, and `DeviceFinderView.swift`, and `3` unguarded `withAnimation`/`.animation` usages in `DeviceInspectorView.swift`, `OnboardingFlowView.swift`, and `DeviceFinderView.swift`). Both `App` and `WidgetExtension` also needed `PrivacyInfo.xcprivacy` manifests (`NSPrivacyAccessedAPICategoryUserDefaults`: `CA92.1`, `1C8F.1`).
- **Fix:** Remediated all `16` medium accessibility findings (`isDarkerSystemColorsEnabled` / `accessibilityContrast == .high`, relative Dynamic Type text styles, `@Environment(\.accessibilityReduceMotion)` including `RadarSweepCanvas.swift`, and VoiceOver attributes), added valid XML `App/Resources/PrivacyInfo.xcprivacy` + `WidgetExtension/PrivacyInfo.xcprivacy`, and updated `scripts/generate_project.rb` with `24` `KNOWN_REGIONS` and separate App/Widget privacy manifest embedding.

### 5. Previously Verified Core Reliability Fixes (Retained)
- Coalesced 4 Hz (`0.25s`) `BLEScannerService` state rebuilds via `scheduleRebuild(immediate:)` and clean task cancellation in `stopScanning()` / `clearDiscovered()`.
- `SimulatedBLEScanner` lifecycle scoping (`didStartLocalSimulator`) in `DeviceFinderView.swift`.
- Free-tier cap validation in `DeviceFinderView.dropLastSeenPin()` before requesting `LocationPinService` authorization or coordinates.
- Stale geocoding callback race protection (`activeRequestID`) in `LocationPinService.swift`.

---

## Static Verification Checklist (Post-Final-Edit)

All checks verified on Ubuntu Linux after the final edits:
- `App/Resources/Localizable.xcstrings`: `248` keys × `23` locales (`0` missing, `0` unused, `100%` `"translated"` state, `0` format-specifier mismatches).
- `App/Resources/InfoPlist.xcstrings`: `3` keys (`CFBundleDisplayName`, `NSBluetoothAlwaysUsageDescription`, `NSLocationWhenInUseUsageDescription`) × `23` locales (`100%` `"translated"` state).
- XML/Plist validation via Python `plistlib`: `App/Info.plist`, `App/BluetoothFinder.entitlements`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, and `WidgetExtension/PrivacyInfo.xcprivacy` all parsed cleanly.
- `validate-privacy-manifest.py` on both `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy`: exited `0`.
- `app-store-compliance-guard.sh bluetooth-finder-ios`: **`CLEAR. 0 critical risks in the code scan.`** (`critical=0 high=1 medium=1`).
- `accessibility-audit.py bluetooth-finder-ios`: **`Summary. critical=0 high=0 medium=0 low=9`**.
- Comment- and string-aware delimiter balance across all `41` `.swift` files (`4` `Shared`, `31` `App`, `2` `Widget`, `4` `Tests`): `0` errors.
- Confirmed zero `Dictionary(uniqueKeysWithValues:)`, zero `String(localized:)` outside `Shared/L10n.swift`, zero 1-arg `.onChange`, zero legacy non-HelpfulBench strings or `.app` domains, zero temp `.py` scripts, zero `RELEASE-READINESS-REPORT.md`, and clean Widget target isolation (`WidgetExtension/` references only Apple frameworks and `Shared/`).
