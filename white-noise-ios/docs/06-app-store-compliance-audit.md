# App Store Compliance Audit — HushDrift (`white-noise-ios`)

- **App / Bundle ID:** `HushDrift` / `com.helpfulbench.whitenoise` (Widget: `com.helpfulbench.whitenoise.widgets`, App Group: `group.com.helpfulbench.whitenoise`)
- **Audit Environment:** Code-level audit on Linux against `mjmirza/app-store-compliance` (`v2.5.7`) rules (`privacy.md`, `payments.md`, `entitlements.md`, `export.md`, `design.md`, `metadata.md`, `universal-every-app.md`, `subscriptions-and-in-app-purchase.md`). No macOS `xcodebuild` runtime execution was performed.

---

## 1. Privacy Manifests (`PrivacyInfo.xcprivacy`) & Required Reason APIs

- **Files Added & Embedded:**
  - `App/Resources/PrivacyInfo.xcprivacy` -> embedded in `WhiteNoise` (`app_target`) `Resources` build phase ONLY (`scripts/generate_project.rb` and `WhiteNoise.xcodeproj/project.pbxproj`).
  - `WidgetExtension/PrivacyInfo.xcprivacy` -> embedded in `WhiteNoiseWidget` (`widget_target`) `Resources` build phase ONLY (separate path avoids bundle filename collisions while keeping each binary compliant).
- **Declared Contents (identical accurate footprint for App and Widget):**
  - `NSPrivacyTracking`: `false`
  - `NSPrivacyTrackingDomains`: `[]`
  - `NSPrivacyCollectedDataTypes`: `[]` (zero analytics SDKs, zero ads, zero network collection; all procedural audio synthesis and SwiftData persistence run 100% on-device).
  - `NSPrivacyAccessedAPITypes`:
    - `NSPrivacyAccessedAPICategoryUserDefaults`:
      - `CA92.1` — `UserDefaults.standard` usage in `Shared/L10n.swift` and `App/Sources/Core/State/AppPreferences.swift` (in-app language persistence and app-scoped defaults).
      - `1C8F.1` — App Group `UserDefaults(suiteName: "group.com.helpfulbench.whitenoise")` usage in `Shared/L10n.swift`, `Shared/WidgetSnapshot.swift`, `App/Sources/Core/State/AppPreferences.swift`, and `App/Sources/Core/Services/HDStoreManager.swift` (sharing selected language, Pro entitlement cache, and widget snapshots between App and WidgetExtension).
- **Other Required Reason APIs:** Verified `0` usages of `systemUptime`, `volumeAvailableCapacity*`, `activeInputModes`, or `FileManager.attributesOfItem` timestamp/disk-space APIs across `white-noise-ios/`.
- **Validator Output (`validate-privacy-manifest.py`):** Exited `0` (clean) for both `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy`.

---

## 2. Payments, StoreKit 2 & Guideline `3.1.2` Compliance

- **Products (`App/Configuration.storekit`):**
  - `pro_lifetime_v1` — `NonConsumable` (`$9.99` reference price, Family Sharing enabled).
  - `pro_annual_v1` — `RecurringSubscription`, period `P1Y` (`1 Year`, `$4.99` reference price, Family Sharing enabled).
- **Paywall Disclosures (`App/Sources/UI/Screens/Paywall/PaywallView.swift` & `HDStoreManager.swift`):**
  - Removed all hardcoded USD `$9.99` / `$4.99` strings from `PaywallView.swift` and `OnboardingFlowView.swift`, replacing them with dynamic `storeManager.lifetimePriceDisplay` and `storeManager.annualPriceDisplay` (`pkg.localizedPriceString` from StoreKit 2).
  - Displays subscription title (`Annual Pro`), explicit duration (`1 Year`), localized billed price (never emphasizing a smaller per-month figure over the annual total), auto-renewal and 24-hour cancellation notice (`"automatically renews unless canceled at least 24 hours before the end of the current period"`), Apple Account Settings cancellation instructions, working **Restore Purchases** (`AppStore.sync()` + `Transaction.currentEntitlements`), **Manage Subscriptions**, **Terms (EULA)** (`appleStandardEULAURL`), and offline **Privacy Policy** (in-app localized `LocalAudioPrivacySheetView`).
- **Settings & HelpfulBench URL Unification (`Shared/AppConstants.swift`, `App/Sources/UI/Screens/Settings/SettingsView.swift`, `Localizable.xcstrings`):**
  - Updated `AppConstants.privacyPolicyURL` to `https://helpfulbench.com/apps/hushdrift/privacy` and added `AppConstants.supportURL` (`https://helpfulbench.com/apps/hushdrift/support`), alongside `appleStandardEULAURL` (`https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`) and `supportEmail` (`support@helpfulbench.com`).
  - Includes **Restore Purchases**, **Manage Apple Subscriptions**, offline **Privacy Policy** (`LocalAudioPrivacySheetView`), **Online Privacy Policy** (`AppConstants.privacyPolicyURL` via `SafariView`), **Terms of Use (EULA)** (`AppConstants.appleStandardEULAURL`), **Help & Support** (`AppConstants.supportURL` via `SafariView`), and **Contact Support** (`mailto:support@helpfulbench.com` with clipboard fallback), with all UI strings translated across `23` locales (`248` keys × `23` locales).

---

## 3. Info.plist, Entitlements, Export Compliance & Deep Links

- **Usage Descriptions & Localization (`App/Info.plist`, `WidgetExtension/Info.plist`, `App/Resources/InfoPlist.xcstrings`):**
  - HushDrift uses `AVAudioEngine` / `AVAudioSourceNode` output playback only (`UIBackgroundModes: ["audio"]`) with zero Microphone, Camera, Photo Library, Location, Contacts, HealthKit, or ATT tracking usage. No unused `NS*UsageDescription` keys or unused capabilities are declared.
  - `App/Resources/InfoPlist.xcstrings` localizes `CFBundleDisplayName` across all 23 locales (`"HushDrift"`).
- **Entitlements (`App/WhiteNoise.entitlements`, `WidgetExtension/WidgetExtension.entitlements`):**
  - Declares strictly `com.apple.security.application-groups` = `["group.com.helpfulbench.whitenoise"]`. Does NOT add unused `com.apple.developer.associated-domains`.
- **Export Compliance (`App/Info.plist`):**
  - Sets `ITSAppUsesNonExemptEncryption` = `false` (accurate: zero custom cryptography, zero network audio/license calls; standard OS StoreKit 2 only).
- **Local URL Scheme Rationale (`BOTH-UNSAFE-DEEPLINK`):**
  - `App/Info.plist` declares `CFBundleURLSchemes: ["hushdrift"]` strictly for local WidgetKit `widgetURL` / `Link` navigation (`hushdrift://mixer`, `presets`, `timer`, `settings`, `paywall`, `play/<sound>`, `preset/<uuid>`). `AppRouter.handleDeepLink(_:)` validates the exact scheme, maps only allowlisted hosts, safely parses `ProceduralSoundType(rawValue:)` and `UUID(uuidString:)`, and executes zero privileged/destructive actions via deep links.

---

## 4. Accessibility Audit & Guard Verification

- **Accessibility Remediation (`accessibility-audit.py`):**
  - Baseline: `critical=0 high=0 medium=19 low=7`.
  - Remediated all `19` medium findings across VoiceOver (`.accessibilityLabel` on icon-only mute/remove/favorite/delete buttons), Dynamic Type (replaced hardcoded `.system(size: <digits>)` with relative text styles across `Typography.swift`, `SleepTimerView.swift`, `OnboardingFlowView.swift`, `PaywallView.swift`, and `QuickSoundscapeWidget.swift`), Reduce Motion (`@Environment(\.accessibilityReduceMotion)` in `MixerView.swift` and `OnboardingFlowView.swift`), and Color Contrast (`accessibilityContrast == .high` / `isDarkerSystemColorsEnabled` support in `ThemeColors.swift`).
  - Post-fix `accessibility-audit.py`: **`Summary. critical=0 high=0 medium=0 low=9`** (the remaining `9` low items are advisory heuristics scanning for literal `FeedbackGenerator` names in view files that delegate haptics cleanly to `@MainActor HapticEngine`).
- **Compliance Guard (`bash tools/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh white-noise-ios`):**
  - Post-fix verdict: **`CLEAR. 0 critical risks in the code scan.`** (`Summary. critical=0 high=1 medium=2`).
  - Remaining non-blocking heuristics documented for App Store Connect submission:
    1. `[HIGH] BOTH-UNSAFE-DEEPLINK` (`App/Info.plist:28`): Local-only `hushdrift://` WidgetKit scheme documented above (zero Universal Links server exists).
    2. `[MEDIUM] APPLE-2.3.6-SOCIAL-MEDIA-DECLARATION` (`SleepAudioEngine.swift:752`): Substring `"liveStream"` inside Apple's native `MPNowPlayingInfoPropertyIsLiveStream` Lock Screen Now Playing key; HushDrift has zero social feeds, chat, followers, or streaming.
    3. `[MEDIUM] APPLE-2.3-AGE-RATING-2026`: Reminder to complete the 2026 age rating questionnaire in App Store Connect.
