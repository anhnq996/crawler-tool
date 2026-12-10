# App Store Compliance Audit Report — ShiftLedger (`work-hours-tracker-ios`)

- **Scope:** Pre-submission App Store Review Guidelines, Privacy Manifest (`PrivacyInfo.xcprivacy`), StoreKit 2 In-App Purchase disclosures (Guideline `3.1.2`), CoreLocation / Notification permissions (`5.1.1` / `2.5.4`), Entitlements (`com.apple.security.application-groups`), Accessibility (`VoiceOver`, `Dynamic Type`, `Reduce Motion`, `Color Contrast`), and HelpfulBench portfolio conventions.
- **Host Environment Note:** Code-level audit and static compliance tooling executed on Linux; final Archive, StoreKit Configuration sandbox verification, VoiceOver device check, and App Store Connect metadata/age-rating submission are performed on macOS/App Store Connect.

---

## Automated Tooling Results (Post-Final-Edit)

1. **Compliance Guard (`tools/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh work-hours-tracker-ios`)**
   - **Result:** `Summary. critical=0 high=1 medium=1` — **`CLEAR. 0 critical risks in the code scan.`**
   - **Finding Review & Rationale:**
     - `[HIGH] BOTH-UNSAFE-DEEPLINK`: `shiftledger://` custom URL scheme handles Widget deep links (`shiftledger://clock`, `shiftledger://timesheets`, `shiftledger://paywall`). Per HelpfulBench policy, `WorkHoursTracker.entitlements` intentionally omits `com.apple.developer.associated-domains` because ShiftLedger operates zero backend servers or web universal links; custom-scheme deep links are sanitized through explicit `AppRouter` route matching (`shiftledger` host whitelist, no URL parameters executed or opened externally).
     - `[MEDIUM] APPLE-2.3-AGE-RATING-2026`: Manual App Store Connect release prerequisite (complete updated 2026 App Store Connect age rating questionnaire before submission; all age-rating categories remain **None** for ShiftLedger).

2. **Privacy Manifest Validator (`tools/app-store-compliance/scripts/validate-privacy-manifest.py`)**
   - **Result:** Exit code **`0`** on both `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy`.
   - **Target Separation:** `App/Resources/PrivacyInfo.xcprivacy` is included **only** in the `WorkHoursTracker` app target `PBXResourcesBuildPhase`, and `WidgetExtension/PrivacyInfo.xcprivacy` is included **only** in the `WorkHoursTrackerWidget` extension target `PBXResourcesBuildPhase`.

3. **Accessibility Audit (`tools/app-store-compliance/scripts/accessibility-audit.py work-hours-tracker-ios`)**
   - **Result:** `Summary. critical=0 high=0 medium=24 low=11` (down from `medium=49` pre-remediation).
   - **Remediation Completed:**
     - Added explicit localized `.accessibilityLabel(...)` across `TimeClockView` (1), `JobEditorSheetView` (1 for color swatches), `PayrollInsightsView` (5), and `TimesheetsView` (4) (`11` source `.accessibilityLabel` calls total).
     - Replaced all SwiftUI fixed `.system(size:)` font calls across `Typography.swift`, `PaywallView.swift`, `OnboardingFlowView.swift`, and `ShiftSummaryWidget.swift` with semantic Dynamic Type styles (`.largeTitle`, `.title`, `.headline`, `.subheadline`, `.caption`, etc.).
     - Added `@Environment(\.accessibilityReduceMotion)` guards around animated transitions in `OnboardingFlowView.swift`, and `HapticEngine` respects user haptics preferences (`11 low` findings are advisory `HapticEngine` calls).
     - Added `traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled` dynamic contrast support inside `UIColor` dynamic providers in `ThemeColors.swift`.
   - **Remaining `medium=24` Explanation:** All `24` remaining medium items are fixed US Letter (`612x792` pt) `UIFont`/`UIColor` constants inside `App/Sources/Core/Services/PayrollExportService.swift` for print/PDF generation (`UIGraphicsPDFRenderer`), where fixed print point sizes and high-contrast ink-on-white RGB colors are required by paper PDF layout rather than dynamic UI views.

---

## Detailed Guideline Audit Breakdown

### 1. Privacy Manifests & On-Device Data (`Guideline 5.1.1`, `5.1.2`, Required Reason API)
- **No Tracking & No Collection:** Both `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy` declare:
  - `NSPrivacyTracking = false`
  - `NSPrivacyTrackingDomains = []`
  - `NSPrivacyCollectedDataTypes = []`
- **Declared Required Reason API (`NSPrivacyAccessedAPITypes`):**
  - `NSPrivacyAccessedAPICategoryUserDefaults`:
    - `CA92.1` — App/Widget `UserDefaults.standard` preferences (`selectedLanguageCode`, payroll toggles, onboarding flags).
    - `1C8F.1` — App Group shared `UserDefaults(suiteName: "group.com.helpfulbench.workhours")` for widget snapshots and shared language selection between App and Widget Extension.
- **Zero Third-Party Analytics / Ads / Network SDKs:** Verified 0 external SPM packages (`Foundation`, `SwiftUI`, `SwiftData`, `StoreKit`, `WidgetKit`, `CoreLocation`, `UserNotifications`, `Charts`, `PDFKit` only). `LocalPrivacySheetView` renders the full on-device privacy notice offline/in-app, while `SettingsView.swift` also opens live HelpfulBench URLs via `SafariView`: `AppConstants.privacyPolicyURL` (`https://helpfulbench.com/apps/shiftledger/privacy`), `AppConstants.supportURL` (`https://helpfulbench.com/apps/shiftledger/support`), and `AppConstants.appleStandardEULAURL`, alongside Contact Support `mailto:` (`AppConstants.supportEmail`) and `23`-locale `Localizable.xcstrings` (`370` keys × `23` locales).

### 2. In-App Purchases & Guideline `3.1.2` (`subscriptions-and-in-app-purchase.md`)
- **Native StoreKit 2 (`App/Sources/Core/Services/SLStoreManager.swift`, `App/Configuration.storekit`):**
  - `pro_lifetime_v1` (`$12.99` non-consumable, Family Sharing eligible) and `pro_annual_v1` (`$5.99/year` auto-renewable subscription).
- **Dynamic Localized Pricing & Clear Disclosures (`PaywallView.swift`):**
  - Retries `storeManager.loadProducts()` when `!storeManager.hasLoadedProducts` so deterministic fallback packages never block live App Store localized price loading after a transient offline launch.
  - Replaced all static hardcoded USD strings in disclosures with dynamic `pkg.localizedPriceString` formatted through localized templates (`%@ (%@ / 1 year)...` and `%@ (%@) is a one-time non-consumable purchase...`). Shows the annual auto-renewal & 24-hour cancellation notice unconditionally whenever the annual package is present (alongside one-time non-consumable Lifetime terms when selected).
  - Removed misleading `"Free Trial"` claims; Pro features clearly state one-time vs annual terms alongside the free 1-job tier.
  - Included working **Restore Purchases** (`AppStore.sync()`), **Manage Subscriptions** (`openURL(AppConstants.appleSubscriptionsManageURL)`), in-app **Privacy Policy** (`LocalPrivacySheetView`), and Apple Standard **Terms (EULA)** link (`AppConstants.appleStandardEULAURL`) on the Paywall screen.

### 3. Location Permissions & Background Modes (`Guideline 5.1.1`, `2.5.4`)
- **Two-Step Permission Flow (`GeofenceReminderService.swift`, `JobEditorSheetView.swift`):**
  - Requests `WhenInUse` first when pinning a workplace or enabling alerts, then offers upgrading to `Always` for circular `CLCircularRegion` entry/exit monitoring without synchronous double-prompting.
  - Provides explicit `Open iOS Settings` recovery UI when authorization is `.denied` or `.restricted`, avoiding misleading `"Allow..."` button phrasing (`4.0` / `5.1.1`).
- **`UIBackgroundModes` Omission (`App/Info.plist`):**
  - Intentionally does **not** request `UIBackgroundModes: ["location"]` because `CLCircularRegion` geofencing triggers system wake events without continuous GPS background updates (`2.5.4`).
- **Truthful Localized Usage Strings (`App/Resources/InfoPlist.xcstrings`):**
  - `NSLocationWhenInUseUsageDescription` and `NSLocationAlwaysAndWhenInUseUsageDescription` are localized across all `23` supported languages and truthfully describe on-device coordinate pinning and optional arrival/departure clock reminders with zero GPS history tracking or upload.

### 4. Entitlements & App Extensions (`entitlements.md`)
- `App/WorkHoursTracker.entitlements` and `WidgetExtension/WidgetExtension.entitlements` contain **only** `com.apple.security.application-groups = ["group.com.helpfulbench.workhours"]`.
- App Store encryption exemption `ITSAppUsesNonExemptEncryption = false` is declared in `App/Info.plist`.
- HelpfulBench metadata verified: `com.helpfulbench.workhours`, `com.helpfulbench.workhours.widgets`, `com.helpfulbench.workhours.tests`, Team `9S62582432`, `SWIFT_VERSION = 5.0`, `IPHONEOS_DEPLOYMENT_TARGET = 17.0`, unique storage key `shiftledger.selectedLanguageCode`.

---

## Remaining Manual App Store Connect / macOS Actions
1. Run `xcodebuild test -project work-hours-tracker-ios/WorkHoursTracker.xcodeproj -scheme WorkHoursTracker` on macOS (or `ruby scripts/generate_project.rb` first if regenerating).
2. Verify IAP product IDs (`pro_lifetime_v1` & `pro_annual_v1`) and StoreKit sandbox purchases/restores in App Store Connect.
3. Complete the App Store Connect Privacy Nutrition Label (Data Not Collected / App Functionality) and updated 2026 Age Rating responses before submitting for review.
