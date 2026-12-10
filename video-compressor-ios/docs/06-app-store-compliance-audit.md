# App Store Compliance Audit — ClipSlim (`video-compressor-ios`)

- **App / Bundle ID:** `ClipSlim` / `com.helpfulbench.videocompressor` (Widget: `com.helpfulbench.videocompressor.widgets`, Tests: `com.helpfulbench.videocompressor.tests`, App Group: `group.com.helpfulbench.videocompressor`)
- **Audit Environment:** Code-level audit executed on Linux against `mjmirza/app-store-compliance` (`v2.5.7`) rules (`privacy.md`, `payments.md`, `entitlements.md`, `export.md`, `design.md`, `metadata.md`, `universal-every-app.md`, `subscriptions-and-in-app-purchase.md`). `xcodebuild` and `ruby` were not executed on Linux; macOS Xcode archive, Simulator/device compression tests, and StoreKit sandbox verification remain for release sign-off.

---

## Automated Tooling Results (Post-Final-Edit)

1. **Compliance Guard (`bash tools/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh video-compressor-ios`)**
   - **Result:** `Summary. critical=0 high=1 medium=1` — **`CLEAR. 0 critical risks in the code scan.`**
   - **Remaining Findings Review & Rationale:**
     - `[HIGH] BOTH-UNSAFE-DEEPLINK` (`App/Info.plist:28`): `clipslim://` custom URL scheme handles local WidgetKit navigation (`clipslim://compress`, `batch`, `history`, `settings`, `paywall`, `preset/<rawValue>`). Per HelpfulBench architecture, `VideoCompressor.entitlements` intentionally omits `com.apple.developer.associated-domains` because ClipSlim operates zero backend servers or web universal links; `AppRouter.handleDeepLink(_:)` enforces an exact `clipslim` scheme match and a strict host/preset enum whitelist without forwarding arbitrary URL payloads.
     - `[MEDIUM] APPLE-2.3-AGE-RATING-2026`: Manual App Store Connect release prerequisite (complete the updated 2026 Age Rating questionnaire in App Store Connect prior to submission; all content descriptors remain **None**).

2. **Privacy Manifest Validator (`python3 tools/app-store-compliance/scripts/validate-privacy-manifest.py`)**
   - **Result:** Exit code **`0`** on both `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy`.
   - **Target Isolation (`scripts/generate_project.rb`):** `App/Resources/PrivacyInfo.xcprivacy` is included only in `app_target` (`VideoCompressor`) `resources_build_phase`, and `WidgetExtension/PrivacyInfo.xcprivacy` is included only in `widget_target` (`VideoCompressorWidget`) `resources_build_phase`.

3. **Accessibility Audit (`python3 tools/app-store-compliance/scripts/accessibility-audit.py video-compressor-ios`)**
   - **Result:** `Summary. critical=0 high=0 medium=0 low=8` (remediated down from baseline `medium=16`).
   - **Remediation Summary:**
     - **Color Contrast (`ThemeColors.swift`):** Added `traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled` dynamic contrast support across `appBackground`, `cardBackground`, `elevatedSurface`, and `subtleBorder`.
     - **Dynamic Type (`OnboardingFlowView.swift`, `PaywallView.swift`, `BatchCompressView.swift`, `CompressionHistoryView.swift`, `StorageSavingsWidget.swift`):** Replaced all 7 hardcoded `.font(.system(size: ...))` calls with relative Dynamic Type styles (`.largeTitle`, `AppTypography.badge`, `.caption2`).
     - **Reduce Motion (`OnboardingFlowView.swift`):** Added `@Environment(\.accessibilityReduceMotion)` guard around `withAnimation` page transitions.
     - **VoiceOver (`SingleCompressView.swift`, `BatchCompressView.swift`, `LanguagePickerView.swift`, `PaywallView.swift`):** Added localized `.accessibilityLabel` values (`"Share compressed video"`, `"Dismiss notice"`) to icon-only buttons and `.accessibilityAddTraits(isSelected ? [.isSelected] : [])` to selectable cards/rows.
     - **Haptics (`low=8`):** All 8 interactive views route feedback cleanly through `@MainActor HapticEngine` (`UIImpactFeedbackGenerator`, `UINotificationFeedbackGenerator`, `UISelectionFeedbackGenerator`), which also respects `AppPreferences.hapticsEnabled`.

---

## Detailed Guideline Audit Breakdown

### 1. Privacy Manifests, Required Reason APIs & On-Device Privacy (`5.1.1`, `5.1.2`)
- **Truthful Manifests (`App/Resources/PrivacyInfo.xcprivacy` & `WidgetExtension/PrivacyInfo.xcprivacy`):**
  - `NSPrivacyTracking`: `false`
  - `NSPrivacyTrackingDomains`: `[]`
  - `NSPrivacyCollectedDataTypes`: `[]`
  - `NSPrivacyAccessedAPITypes`:
    - `NSPrivacyAccessedAPICategoryUserDefaults`:
      - `CA92.1` — `UserDefaults.standard` usage in `Shared/L10n.swift` and fallback storage in `AppPreferences` / `VCStoreManager`.
      - `1C8F.1` — App Group `UserDefaults(suiteName: "group.com.helpfulbench.videocompressor")` usage in `Shared/L10n.swift`, `Shared/WidgetSnapshot.swift`, `AppPreferences.swift`, and `VCStoreManager.swift`.
- **Eliminated `FileTimestamp` API Usage (`VideoCompressionEngine.fileSizeBytes(at:)`):**
  - Removed the `FileManager.default.attributesOfItem(atPath:)` fallback that only queried `.size`; `fileSizeBytes(at:)` now clears cached resource values and reads `URL.resourceValues(forKeys: [.fileSizeKey])` / `.totalFileSizeKey`. Confirmed `0` calls to `systemUptime`, `volumeAvailableCapacity*`, `activeInputModes`, or filesystem timestamp APIs across the entire repository.
- **HelpfulBench Online & Offline Privacy/Support Links (`Shared/AppConstants.swift`, `SettingsView.swift`, `PaywallView.swift`, `MainTabView.swift`):**
  - Updated `privacyPolicyURL` to `https://helpfulbench.com/apps/clipslim/privacy`, added `supportURL = https://helpfulbench.com/apps/clipslim/support`, retained `appleStandardEULAURL = https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`, and updated `supportEmail` to `support@helpfulbench.com`.
  - Wired online **Privacy Policy** / **Online Privacy Policy**, **Support**, and **Terms of Use (EULA)** links via in-app `SafariView` in both `SettingsView.swift` and `PaywallView.swift` while keeping the offline `PrivacyInfoSheetView` sheet intact.

### 2. StoreKit 2 Monetization & Guideline `3.1.2` (`payments.md`, `subscriptions-and-in-app-purchase.md`)
- **Products (`App/Configuration.storekit`, `VCStoreManager.swift`):**
  - `pro_lifetime_v1` — Non-consumable Lifetime Pro (`$8.99` reference price, Family Sharing enabled).
  - `pro_annual_v1` — Auto-renewable Annual Pro (`$4.99`, `P1Y`, Family Sharing enabled).
- **Reload Guard, Dynamic Pricing & Disclosures (`VCStoreManager.swift`, `PaywallView.swift`, `OnboardingFlowView.swift`, `SettingsView.swift`, `SingleCompressView.swift`, `BatchCompressView.swift`):**
  - Added `hasLoadedProducts` to `VCStoreManager` so `PaywallView` retries `loadProducts()` after offline cold starts instead of short-circuiting on fallback packages.
  - Replaced all hardcoded `$8.99` UI copy across `OnboardingFlowView`, `SettingsView`, `SingleCompressView`, and `BatchCompressView` with dynamic `storeManager.lifetimePriceDisplay`.
  - `PaywallView` renders dynamic `pkg.localizedPriceString` with `"One-time"` / `"Per year"` labels, displays the Lifetime one-time purchase terms when selected, unconditionally presents the Annual auto-renewal + 24-hour cancellation notice + Apple Account Settings management instructions when the annual plan is available, and includes working **Restore Purchases** (`AppStore.sync()` + `Transaction.currentEntitlements` filtering `!transaction.isUpgraded`) and **Manage Subscriptions**.

### 3. Permissions, Entitlements & Export Compliance (`Info.plist`, `.entitlements`, `export.md`)
- **Photo Library Usage Strings (`App/Info.plist`, `App/Resources/InfoPlist.xcstrings`):**
  - `NSPhotoLibraryUsageDescription` and `NSPhotoLibraryAddUsageDescription` (plus `CFBundleDisplayName`) are localized across all 23 supported languages (`InfoPlist.xcstrings`), accurately describing local-only video import via `PhotosPicker` and user-initiated Add-Only saving back to Photos.
- **Entitlements & Export Compliance:**
  - Both `App/VideoCompressor.entitlements` and `WidgetExtension/WidgetExtension.entitlements` declare only `com.apple.security.application-groups = ["group.com.helpfulbench.videocompressor"]`.
  - `ITSAppUsesNonExemptEncryption` in `App/Info.plist` is `false` (accurate: zero custom encryption, zero network transmission; uses native `AVFoundation`/`VideoToolbox` and OS `StoreKit` only).
- **Build Baseline (`scripts/generate_project.rb`):**
  - `KNOWN_REGIONS` includes all 24 regions (`Base` + 23 locales), `SWIFT_VERSION = '5.0'`, `IPHONEOS_DEPLOYMENT_TARGET = '17.0'`, `DEVELOPMENT_TEAM = '9S62582432'`, zero external SPM dependencies, and separate App/Widget privacy manifests.

---

## Remaining Manual macOS / App Store Connect Actions
1. Run `ruby scripts/generate_project.rb` and `xcodebuild test -project VideoCompressor.xcodeproj -scheme VideoCompressor -destination 'platform=iOS Simulator,name=iPhone 16 Pro' CODE_SIGNING_ALLOWED=NO` on macOS.
2. Verify HDR/orientation transcoding on a physical iPhone (`PhotosPicker` -> `VideoCompressionEngine` -> `Save to Photos`) and test StoreKit 2 purchases/restores against `App/Configuration.storekit`.
3. Complete the App Store Connect Privacy Nutrition Label (`Data Not Collected`) and updated 2026 Age Rating questionnaire before submission.
