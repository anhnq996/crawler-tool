# App Store Compliance Audit Report — CribNote (`baby-tracker-ios`)

- **App / Bundle IDs:** CribNote (`BabyTracker` — `com.helpfulbench.babytracker`, `com.helpfulbench.babytracker.widgets`, `com.helpfulbench.babytracker.tests`)
- **App Group:** `group.com.helpfulbench.babytracker`
- **Host Environment Note:** Automated compliance scans and static checks were run on Ubuntu Linux. Mac/Xcode runtime checks (StoreKit sandbox purchase flow, on-device Dynamic Type / VoiceOver layout inspection, and App Store Connect metadata/age-rating submission) must be completed on macOS / App Store Connect prior to release.

---

## 1. Privacy Manifests & Data Handling (`privacy.md`, `PrivacyInfo.xcprivacy`)

- **App Target (`App/Resources/PrivacyInfo.xcprivacy`):**
  - `NSPrivacyTracking = false`
  - `NSPrivacyTrackingDomains = []`
  - `NSPrivacyCollectedDataTypes = []` (zero analytics SDKs, zero ad networks, zero external servers; SwiftData & App Group storage only)
  - `NSPrivacyAccessedAPITypes`: `NSPrivacyAccessedAPICategoryUserDefaults` declaring `CA92.1` (app functionality / user preferences & timers) and `1C8F.1` (App Group shared `UserDefaults` access via `group.com.helpfulbench.babytracker`)
- **Widget Extension Target (`WidgetExtension/PrivacyInfo.xcprivacy`):**
  - Identical zero-tracking/zero-collection declarations plus `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1`, `1C8F.1`) for reading shared `WidgetSnapshot` and `L10n` App Group `UserDefaults`.
- **Target Isolation & Build Wiring:**
  - Verified with `python3 tools/app-store-compliance/scripts/validate-privacy-manifest.py baby-tracker-ios/App/Resources/PrivacyInfo.xcprivacy baby-tracker-ios/WidgetExtension/PrivacyInfo.xcprivacy` (exits `0`).
  - `scripts/generate_project.rb` and `BabyTracker.xcodeproj/project.pbxproj` attach `App/Resources/PrivacyInfo.xcprivacy` strictly to `BabyTracker` and `WidgetExtension/PrivacyInfo.xcprivacy` strictly to `BabyTrackerWidget` (never placing two `PrivacyInfo.xcprivacy` files in the same bundle phase).
- **Export Compliance (`export.md`):** `ITSAppUsesNonExemptEncryption = false` set in `App/Info.plist`.
- **No Unnecessary Usage Descriptions:** CribNote uses zero Camera, Photo Library, Location, Contacts, Microphone, or HealthKit APIs (`InfoPlist.xcstrings` localizes `CFBundleDisplayName` across all `23` locales).

---

## 2. Health, Fitness & Medical Guidelines (`health-fitness-and-medical.md`, Section `1.4` / `1.4.1`)

- Added clear, prominent, fully localized non-medical / informational-only disclaimers stating that WHO 0–24 month growth percentiles and wake-window guidance are informational reference metrics only and not medical advice or clinical diagnosis, advising caregivers to consult a pediatrician:
  - **Growth & Trends Screen (`App/Sources/UI/Screens/Trends/TrendsGrowthView.swift`):** Informational reference callout displayed directly beneath the WHO growth chart and legend.
  - **Growth Measurement Entry Sheet (`App/Sources/UI/Screens/Dashboard/QuickLogSheets.swift`):** Section footer inside `GrowthMeasurementSheet`.
  - **On-Device Privacy Sheet (`App/Sources/UI/DesignSystem/UIHelpers.swift`):** `CribNotePrivacySheetView` shared by both `PaywallView` and `SettingsView`, stating WHO percentiles and wake windows are informational only and never used for advertising, profiling, or diagnosis.
  - **Pediatrician Visit PDF (`App/Sources/Core/Services/BabyExportSyncService.swift`):** Dedicated disclaimer subtitle inside the `"WHO Growth Measurements"` section and footer on generated PDF pages, verified in `Tests/BabyExportSyncServiceTests.swift` and localized across all `23` languages.

---

## 3. Subscriptions & In-App Purchases (`payments.md`, `subscriptions-and-in-app-purchase.md`, Guideline `3.1.2`)

- **Dynamic Pricing & StoreKit 2 Verification (`CNStoreManager.swift`, `PaywallView.swift`, `OnboardingFlowView.swift`, `SettingsView.swift`):**
  - Replaced hardcoded `$12.99` text in `OnboardingFlowView` and `SettingsView` with dynamic product pricing (`pro_lifetime_v1`, fallback `$12.99`; `pro_annual_v1`, fallback `$5.99`).
  - Verified `CNStoreManager` checks `Transaction.currentEntitlements` (`revocationDate == nil` and non-expired) and listens to `Transaction.updates` at launch.
- **Guideline `3.1.2` Auto-Renewable Disclosures (`PaywallView.swift`):**
  - Annual plan subtitle explicitly notes `"Billed annually · Auto-renews · Cancel anytime"`.
  - `legalSection` presents dynamic pricing for Lifetime Pro (one-time non-consumable, Family Sharing eligible) and Annual Pro (auto-renewable subscription renewing automatically unless canceled at least `24` hours before the end of the current period), alongside active `Restore Purchases`, `Manage Subscriptions`, in-app `Privacy Policy` (`CribNotePrivacySheetView`), and `Terms (EULA)` (`SafariView` pointing to Apple's standard EULA) actions.
  - `Shared/AppConstants.swift` & `SettingsView.swift` unify `privacyPolicyURL` (`https://helpfulbench.com/apps/cribnote/privacy`) and `supportURL` (`https://helpfulbench.com/apps/cribnote/support`) opened via in-app `SafariView` (**Online Privacy Policy** & **Help & Support**, `347` keys × `23` locales) while preserving the offline `CribNotePrivacySheetView` sheet.

---

## 4. Accessibility Remediation (`design.md`, `accessibility-audit.py`)

- **Theme High Contrast (`ThemeColors.swift`):** Dynamic `UIColor` trait closures check `traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled`.
- **Dynamic Type (`Typography.swift`, `UIHelpers.swift`, `OnboardingFlowView.swift`, `PaywallView.swift`, `DashboardView.swift`, `QuickLogSheets.swift`, `CribNoteStatusWidget.swift`):** Replaced all SwiftUI `.system(size:)` fixed sizes with scalable semantic text styles (`.largeTitle`, `.callout`, `.subheadline`, `.caption`, etc.) across both App and Widget targets (`0` SwiftUI fixed font sizes remaining).
- **Reduce Motion (`OnboardingFlowView.swift`):** Guarded page transitions with `@Environment(\.accessibilityReduceMotion)`.
- **VoiceOver & Charts (`DashboardView.swift`, `MainTabView.swift`, `TrendsGrowthView.swift`, `BabyEnums.swift`, `CribNoteStatusWidget.swift`):** Added localized `.accessibilityLabel` values on icon-only controls (`Dismiss`, `Discard Timer`, `Delete`), profile theme color swatches (`BabyAvatarTheme.localizedTitle(locale:)`), widget badges (`.accessibilityHidden(true)` on decorative SF Symbols), and `.chartYAxisLabel` on WHO growth charts.

---

## 5. Automated Scan Results & Intentional / Manual Dispositions

1. **Compliance Guard (`bash tools/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh baby-tracker-ios`):**
   - Result: `CLEAR. 0 critical risks in the code scan.` (`Summary. critical=0 high=1 medium=1`).
   - `[HIGH] BOTH-UNSAFE-DEEPLINK` (`App/Info.plist:41`): CribNote declares `cribnote://` in `CFBundleURLSchemes` strictly for local WidgetKit `widgetURL` deep-linking handled offline in `CribNoteApp.onOpenURL`. CribNote operates zero web backend/domain, so `com.apple.developer.associated-domains` is intentionally omitted per `entitlements.md` (`no unused entitlements`).
   - `[MEDIUM] APPLE-2.3-AGE-RATING-2026`: Reminder to complete App Store Connect's updated 2026 age-rating questionnaire at submission time.
2. **Privacy Manifest Validator (`python3 tools/app-store-compliance/scripts/validate-privacy-manifest.py`):**
   - Result: **PASS** (exit code `0`) on both `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy`.
3. **Accessibility Audit (`python3 tools/app-store-compliance/scripts/accessibility-audit.py baby-tracker-ios`):**
   - Result: `Summary. critical=0 high=0 medium=26 low=11`.
   - All `medium=26` (`10` `APPLE-ACCESSIBILITY-COLORCONTRAST` + `16` `APPLE-ACCESSIBILITY-DYNAMICTYPE`) originate inside `BabyExportSyncService.swift`'s `UIGraphicsPDFRenderer` generator for fixed `612×792` pt US Letter printable clinic documents (`UIColor(red:...)` and `UIFont.systemFont(ofSize:)`), which require fixed print typography and light paper colors for legibility when printed — **0** UI views are affected.
   - All `low=11` `APPLE-ACCESSIBILITY-HAPTICS` advisories occur because UI files route haptic feedback through the centralized helper `HapticEngine` (`App/Sources/UI/DesignSystem/HapticEngine.swift`, wrapping `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` / `UISelectionFeedbackGenerator`) rather than instantiating generators inline per screen.
4. **HelpfulBench Portfolio Isolation Check (across all `14` `*-ios` apps):**
   - `0` collisions on bundle identifiers (`com.helpfulbench.babytracker*`), App Group (`group.com.helpfulbench.babytracker`), URL scheme (`cribnote`), or `AppLanguages.storageKey` (`cribnote.selectedLanguageCode`).
