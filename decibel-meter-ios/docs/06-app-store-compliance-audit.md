# App Store Compliance Audit — DecibelLab (`decibel-meter-ios`)

- **App / Bundle IDs:** `DecibelLab` / `com.helpfulbench.decibelmeter` (Widget: `com.helpfulbench.decibelmeter.widgets`, Tests: `com.helpfulbench.decibelmeter.tests`, App Group: `group.com.helpfulbench.decibelmeter`, URL Scheme: `decibellab://`)
- **Audit Environment:** Code-level audit on Linux against `tools/app-store-compliance` (`v2.5.7`) guidelines (`privacy.md`, `payments.md`, `entitlements.md`, `export.md`, `design.md`, `metadata.md`, `universal-every-app.md`, `subscriptions-and-in-app-purchase.md`). No macOS `xcodebuild` or `ruby` runtime execution was performed on this Linux host; run `ruby -c scripts/generate_project.rb && ruby scripts/generate_project.rb` and `xcodebuild test` on macOS before archiving.

---

## 1. Privacy Manifests (`PrivacyInfo.xcprivacy`) & Required Reason APIs

- **Separate Target Resources (No Bundle Collision):**
  - `App/Resources/PrivacyInfo.xcprivacy` -> embedded in `DecibelMeter` (`app_target`) `Resources` phase ONLY via `scripts/generate_project.rb`.
  - `WidgetExtension/PrivacyInfo.xcprivacy` -> embedded in `DecibelMeterWidget` (`widget_target`) `Resources` phase ONLY via `scripts/generate_project.rb`.
- **Declared Manifest Contents (identical accurate footprint for App and Widget):**
  - `NSPrivacyTracking`: `false`
  - `NSPrivacyTrackingDomains`: `[]`
  - `NSPrivacyCollectedDataTypes`: `[]` (zero analytics SDKs, zero ads, zero external servers; all `AVAudioEngine` / `Accelerate` DSP processing and `SwiftData` session persistence execute 100% on-device, and audio PCM buffers exist solely in transient memory).
  - `NSPrivacyAccessedAPITypes`:
    - `NSPrivacyAccessedAPICategoryUserDefaults`:
      - `CA92.1` — `UserDefaults.standard` usage in `Shared/L10n.swift` (`decibellab.selectedLanguageCode`, `AppleLanguages` override).
      - `1C8F.1` — App Group `UserDefaults(suiteName: "group.com.helpfulbench.decibelmeter")` usage in `Shared/L10n.swift`, `Shared/WidgetSnapshot.swift`, `App/Sources/Core/State/AppPreferences.swift`, and `App/Sources/Core/Services/DMStoreManager.swift` (sharing language preference, cached Pro entitlement state, acoustic preferences, and `WidgetSnapshot` with the widget extension).
- **Other Required Reason APIs:** Verified `0` calls to FileTimestamp, DiskSpace, SystemBootTime, or ActiveKeyboards APIs across `decibel-meter-ios/`.
- **Validator Output (`validate-privacy-manifest.py`):** Exit code **`0`** on both `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy`.

---

## 2. Payments, StoreKit 2 & Guideline `3.1.2` Compliance

- **Products (`App/Configuration.storekit`, `Shared/AppConstants.swift`):**
  - `pro_lifetime_v1` — `NonConsumable` (`$8.99` reference price, Family Sharing enabled).
  - `pro_annual_v1` — `RecurringSubscription`, period `P1Y` (`1 Year`, `$4.99` reference price, Family Sharing enabled).
- **Dynamic Localized Pricing & Disclosures (`DMStoreManager.swift`, `PaywallView.swift`, `LiveMeterView.swift`, `RoomMonitorView.swift`, `OnboardingFlowView.swift`):**
  - Added `hasLoadedProducts` reload guard so offline cold launches retry `Product.products(for:)` when opening `PaywallView`.
  - Removed all hardcoded USD prices (`"$8.99"`, `"$4.99"`) from UI copy, replacing them with dynamic `pkg.localizedPriceString` (`lifetimePriceDisplay`, `annualPriceDisplay`).
  - `PaywallView` displays Lifetime Pro (one-time non-consumable, Family Sharing eligible) and Annual Pro (`1 Year`, localized billed price, `"automatically renews unless canceled at least 24 hours before the end of the current period"`, Apple Account Settings cancellation instructions), working **Restore Purchases** (`AppStore.sync()` + `Transaction.currentEntitlements`), **Manage Subscriptions**, **Terms (EULA)** (`https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`), **Privacy Policy** (`https://helpfulbench.com/apps/decibellab/privacy`), **Support** (`https://helpfulbench.com/apps/decibellab/support`), and offline **Local Acoustic Privacy Policy** (`LocalPrivacySheetView`).
- **Settings (`App/Sources/UI/Screens/Settings/SettingsView.swift`):**
  - Provides **Restore Purchases**, **Manage Apple Subscriptions**, offline **Local Acoustic Privacy Policy** (`LocalPrivacySheetView`), online **Privacy Policy (Online)**, **Help & Support** (`supportURL`), **Contact Support** (`mailto:support@helpfulbench.com` with clipboard fallback), and **Terms of Use (EULA)**.

---

## 3. Non-Calibrated / Non-Occupational-Safety / Non-Medical Disclaimer

- Added visible, localized informational disclaimers (`L10n.tr(..., locale: locale)` across all `23` locales) stating that iPhone microphone readings are indicative estimates only — **not** a certified Type 1 or Type 2 sound level meter, an official NIOSH/OSHA occupational safety compliance instrument, or a medical hearing device:
  - `App/Sources/UI/Screens/Meter/LiveMeterView.swift` (`informationalDisclaimerCard`)
  - `App/Sources/UI/Screens/Monitor/RoomMonitorView.swift` (footer inside `dosimeterCard`)
  - `App/Sources/UI/Screens/Onboarding/OnboardingFlowView.swift` (`microphonePrivacyPage`)
  - `App/Sources/UI/Screens/Settings/SettingsView.swift` (`Meter & Calibration` section footer)
  - `App/Sources/UI/DesignSystem/UIHelpers.swift` (`LocalPrivacySheetView`)
  - `App/Sources/Core/Services/NoiseReportPDFService.swift` (PDF page footer and `"Acoustic Calibration Notice"` box)

---

## 4. Permissions, Entitlements, Export Compliance & Deep Links

- **Microphone Permission (`App/Info.plist`, `App/Resources/InfoPlist.xcstrings`):**
  - `NSMicrophoneUsageDescription` localized genuinely across all `23` locales, clearly stating microphone access computes live on-device sound pressure levels in RAM without recording, storing, or transmitting audio. Simulator / permission-denied fallback (`Demo Audio Signal`) works without requiring microphone access.
- **Entitlements (`App/DecibelMeter.entitlements`, `WidgetExtension/WidgetExtension.entitlements`):**
  - Strictly `com.apple.security.application-groups` = `["group.com.helpfulbench.decibelmeter"]` (zero unused entitlements).
- **Export Compliance (`App/Info.plist`):**
  - `ITSAppUsesNonExemptEncryption` = `false` (zero custom cryptography; standard Apple StoreKit 2 only).
- **Local Deep Link Rationale (`[HIGH] BOTH-UNSAFE-DEEPLINK`):**
  - `App/Info.plist` declares `CFBundleURLSchemes: ["decibellab"]` strictly for local WidgetKit `widgetURL`/`Link` navigation (`decibellab://meter`, `monitor`, `history`, `settings`, `paywall`, `session/<uuid>`). `AppRouter.handleDeepLink(_:)` enforces an allowlisted host switch and safe `UUID(uuidString:)` parsing; `com.apple.developer.associated-domains` is omitted because no web universal-links association is used.

---

## 5. Automated Tooling Results (Post-Final-Edit)

1. **Compliance Guard (`bash tools/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh decibel-meter-ios`):**
   - Result: **`CLEAR. 0 critical risks in the code scan.`** (`Summary. critical=0 high=1 medium=1`).
   - Remaining non-blocking findings: `[HIGH] BOTH-UNSAFE-DEEPLINK` (`App/Info.plist:28`, local-only WidgetKit scheme documented above) and `[MEDIUM] APPLE-2.3-AGE-RATING-2026` (App Store Connect age-rating questionnaire reminder).
2. **Privacy Manifest Validator (`python3 tools/app-store-compliance/scripts/validate-privacy-manifest.py`):**
   - Result: Exit code **`0`** for both `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy`.
3. **Accessibility Audit (`python3 tools/app-store-compliance/scripts/accessibility-audit.py decibel-meter-ios`):**
   - Result: `Summary. critical=0 high=0 medium=42 low=9` (down from `medium=58` pre-remediation).
   - **0** UI or Widget medium findings remain: all `42` medium findings (`22` `APPLE-ACCESSIBILITY-COLORCONTRAST` + `20` `APPLE-ACCESSIBILITY-DYNAMICTYPE`) are fixed `612x792` pt US-Letter print constants inside `App/Sources/Core/Services/NoiseReportPDFService.swift` (`UIGraphicsPDFRenderer`). All `9` low items are `APPLE-ACCESSIBILITY-HAPTICS` advisories because views call the centralized `@MainActor HapticEngine` helper rather than instantiating feedback generators inline.
