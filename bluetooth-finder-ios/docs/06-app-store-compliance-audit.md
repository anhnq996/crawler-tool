# App Store Compliance Audit — SignalPing (`bluetooth-finder-ios`)

- **App / Bundle ID:** `SignalPing` / `com.helpfulbench.bluetoothfinder` (Widget: `com.helpfulbench.bluetoothfinder.widgets`, Tests: `com.helpfulbench.bluetoothfinder.tests`, App Group: `group.com.helpfulbench.bluetoothfinder`)
- **Audit Environment:** Code-level audit on Ubuntu Linux against `tools/app-store-compliance` (`v2.5.7`) rules (`privacy.md`, `payments.md`, `entitlements.md`, `export.md`, `design.md`, `metadata.md`, `universal-every-app.md`, `subscriptions-and-in-app-purchase.md`). `ruby` and macOS `xcodebuild` are not installed on this Linux host, so Xcode project generation and runtime test execution must run on macOS.

---

## 1. Privacy Manifests (`PrivacyInfo.xcprivacy`) & Required Reason APIs

- **Files Added & Embedded:**
  - `App/Resources/PrivacyInfo.xcprivacy` -> embedded exclusively in `BluetoothFinder` (`app_target`) `Resources` build phase in `scripts/generate_project.rb`.
  - `WidgetExtension/PrivacyInfo.xcprivacy` -> embedded exclusively in `BluetoothFinderWidget` (`widget_target`) `Resources` build phase in `scripts/generate_project.rb` (separate path prevents bundle output filename collisions).
- **Declared Contents (App and Widget):**
  - `NSPrivacyTracking`: `false`
  - `NSPrivacyTrackingDomains`: `[]`
  - `NSPrivacyCollectedDataTypes`: `[]` (zero analytics SDKs, zero advertising SDKs, zero cloud servers; BLE scanning, RSSI Kalman filtering, SwiftData records, and optional user-initiated Last-Seen Map Pins remain strictly on-device).
  - `NSPrivacyAccessedAPITypes`:
    - `NSPrivacyAccessedAPICategoryUserDefaults`:
      - `CA92.1` — `UserDefaults.standard` in `Shared/L10n.swift` and `App/Sources/Core/State/AppPreferences.swift` (in-app language storage and standard defaults fallback).
      - `1C8F.1` — App Group `UserDefaults(suiteName: "group.com.helpfulbench.bluetoothfinder")` in `Shared/L10n.swift`, `Shared/WidgetSnapshot.swift`, `App/Sources/Core/State/AppPreferences.swift`, and `App/Sources/Core/Services/BLEStoreManager.swift` (sharing selected language, cached Pro entitlement state, and widget snapshots between App and WidgetExtension).
- **Other Required Reason APIs:** Audited all `41` Swift files and confirmed `0` usages of `systemUptime`, `mach_absolute_time`, `volumeAvailableCapacity*`, `activeInputModes`, or `FileManager.attributesOfItem` timestamp/disk-space APIs (`ProcessInfo.processInfo.arguments` in `SignalPingApp.swift` reads launch flags only).
- **Validator Output (`validate-privacy-manifest.py`):** Exited `0` (clean) for both `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy`.

---

## 2. CoreBluetooth & Optional Local Location Privacy (`5.1.1` / `5.1.5`)

- **CoreBluetooth Without Location:** `BLEScannerService` uses `CBCentralManager` solely to scan nearby BLE peripherals and measure RSSI signal strength without requesting or reading GPS coordinates.
- **Strictly Opt-In Last-Seen Map Pins:** `LocationPinService` lazily allocates `CLLocationManager` only when the user explicitly taps **Drop Pin** in `DeviceFinderView` (and after checking free-tier saved-device capacity first), using `requestWhenInUseAuthorization()` (`NSLocationWhenInUseUsageDescription`) with an offline coordinate fallback in `CLGeocoder`. Pin coordinates are stored solely in local SwiftData (`SavedBLEDevice`, `SightingRecord`) and optional local CSV/JSON exports; they are never uploaded to any developer or third-party server.

---

## 3. Payments, StoreKit 2 & Guideline `3.1.2` Compliance

- **Products (`App/Configuration.storekit`):**
  - `pro_lifetime_v1` — `NonConsumable` (`$7.99` reference price, Family Sharing enabled).
  - `pro_annual_v1` — `RecurringSubscription`, period `P1Y` (`1 Year`, `$3.99` reference price, Family Sharing enabled).
- **StoreKit 2 Lifecycle & Disclosures (`BLEStoreManager.swift` & `PaywallView.swift`):**
  - `SignalPingApp.init()` starts `Transaction.updates` at launch; `BLEStoreManager.refreshEntitlements()` checks `Transaction.currentEntitlements` (`revocationDate == nil`, expiration check); `restorePurchases()` runs `AppStore.sync()` and refreshes entitlements cleanly.
  - Added `hasLoadedProducts` reload guard so `PaywallView` retries `loadProducts()` whenever live StoreKit 2 products have not yet loaded.
  - `PaywallView` renders dynamic `pkg.localizedPriceString` and `storeManager.lifetimePriceDisplay` / `storeManager.annualPriceDisplay`, clearly states subscription duration (`1 Year`), auto-renewal terms, and 24-hour cancellation notice (`"automatically renews unless canceled at least 24 hours before the end of the current period"`), Apple Account Settings cancellation instructions, **Restore Purchases**, **Manage Subscriptions**, **Privacy Policy** (`https://helpfulbench.com/apps/signalping/privacy`), **Support** (`https://helpfulbench.com/apps/signalping/support`), and **Terms (EULA)** (`https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`).
- **Settings Links (`SettingsView.swift`):**
  - Keeps offline `PrivacyInfoSheetView` (`Local-Only Privacy Policy`) intact while wiring online **Privacy Policy**, **Support**, **Terms of Use (EULA)** via `SafariView`, **Manage Apple Subscriptions**, **Restore Purchases**, and **Contact Support** (`mailto:support@helpfulbench.com` with clipboard fallback).

---

## 4. Info.plist, Entitlements, Export Compliance & Deep Links

- **Usage Descriptions & Localization (`App/Info.plist`, `App/Resources/InfoPlist.xcstrings`):**
  - Declares only `NSBluetoothAlwaysUsageDescription` and `NSLocationWhenInUseUsageDescription` (plus `LSApplicationQueriesSchemes: ["mailto"]`).
  - `App/Resources/InfoPlist.xcstrings` localizes `CFBundleDisplayName`, `NSBluetoothAlwaysUsageDescription`, and `NSLocationWhenInUseUsageDescription` across all `23` supported locales.
- **Entitlements (`App/BluetoothFinder.entitlements`, `WidgetExtension/WidgetExtension.entitlements`):**
  - Declares strictly `com.apple.security.application-groups` = `["group.com.helpfulbench.bluetoothfinder"]`.
- **Export Compliance (`App/Info.plist`):**
  - Sets `ITSAppUsesNonExemptEncryption` = `false` (zero custom encryption or remote server calls; OS StoreKit 2 only).
- **Local URL Scheme Rationale (`BOTH-UNSAFE-DEEPLINK`):**
  - `App/Info.plist` declares `CFBundleURLSchemes: ["signalping"]` strictly for local WidgetKit deep linking (`signalping://radar`, `saved`, `inspector`, `paywall`, `device/<uuid>`). `AppRouter.handleDeepLink(_:)` strictly validates `url.scheme?.lowercased() == AppConstants.urlScheme`, allowlists host cases, parses `UUID(uuidString:)` safely, and triggers no destructive actions.

---

## 5. Accessibility Audit & Guard Verification

- **Accessibility Remediation (`accessibility-audit.py`):**
  - Baseline: `critical=0 high=0 medium=16 low=8`.
  - Remediated all `16` medium findings: added `isDarkerSystemColorsEnabled` / `accessibilityContrast == .high` support in `ThemeColors.swift`; replaced hardcoded `.system(size: ...)` calls with relative Dynamic Type text styles across `Typography.swift`, `OnboardingFlowView.swift`, `PaywallView.swift`, and `DeviceFinderView.swift`; honored `@Environment(\.accessibilityReduceMotion)` in `OnboardingFlowView.swift`, `DeviceInspectorView.swift`, `DeviceFinderView.swift`, and `RadarSweepCanvas.swift`; and added VoiceOver labels/combinations/traits across radar, finder, saved devices, inspector, paywall, onboarding, language picker, and widget views.
  - Post-fix `accessibility-audit.py`: **`Summary. critical=0 high=0 medium=0 low=9`** (the `9` low items are advisory heuristics scanning view files for literal `FeedbackGenerator` identifiers when haptics are routed through `@MainActor HapticEngine`).
- **Compliance Guard (`bash tools/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh bluetooth-finder-ios`):**
  - Post-fix verdict: **`CLEAR. 0 critical risks in the code scan.`** (`Summary. critical=0 high=1 medium=1`).
  - Remaining non-blocking heuristics for App Store Connect submission:
    1. `[HIGH] BOTH-UNSAFE-DEEPLINK` (`App/Info.plist:28`): Local-only `signalping://` WidgetKit scheme documented above (no remote Universal Links backend exists).
    2. `[MEDIUM] APPLE-2.3-AGE-RATING-2026`: Reminder to complete the 2026 age rating questionnaire in App Store Connect.
