# App Store Compliance Audit — CleanRoll (`photo-cleaner-ios`)

- **App / Bundle ID:** `CleanRoll` / `com.helpfulbench.photocleaner` (Widget: `com.helpfulbench.photocleaner.widgets`, Tests: `com.helpfulbench.photocleaner.tests`, App Group: `group.com.helpfulbench.photocleaner`)
- **Audit Environment:** Code-level audit on Ubuntu Linux against `mjmirza/app-store-compliance` (`v2.5.7`) rules (`privacy.md`, `payments.md`, `entitlements.md`, `export.md`, `design.md`, `metadata.md`, `universal-every-app.md`, `subscriptions-and-in-app-purchase.md`). No macOS `xcodebuild` runtime execution was performed.

---

## 1. Privacy Manifests (`PrivacyInfo.xcprivacy`) & Required Reason APIs

- **Files Added & Embedded (`scripts/generate_project.rb`):**
  - `App/Resources/PrivacyInfo.xcprivacy` -> embedded in `PhotoCleaner` (`app_target`) `Resources` build phase ONLY.
  - `WidgetExtension/PrivacyInfo.xcprivacy` -> embedded in `PhotoCleanerWidget` (`widget_target`) `Resources` build phase ONLY (separate path prevents bundle filename collisions while keeping both binaries compliant).
- **Exact Required Reason API Verification Across All 42 Swift Files:**
  - **`NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1` + `1C8F.1` — App & Widget):**
    - `CA92.1`: `Shared/L10n.swift` reads/writes `cleanroll.selectedLanguageCode` and `"AppleLanguages"` in `UserDefaults.standard`.
    - `1C8F.1`: `Shared/L10n.swift`, `Shared/WidgetSnapshot.swift`, `App/Sources/Core/State/AppPreferences.swift`, and `App/Sources/Core/Services/CleanerStoreManager.swift` share preferences, language selection, Pro status cache, daily quota, and widget snapshots via App Group `UserDefaults(suiteName: "group.com.helpfulbench.photocleaner")`.
  - **`NSPrivacyAccessedAPICategoryDiskSpace` (`85F4.1` — App target ONLY):**
    - `App/Sources/Core/Services/DeviceStorageService.swift` queries `.volumeTotalCapacityKey`, `.volumeAvailableCapacityForImportantUsageKey`, and `.volumeAvailableCapacityKey` to display device storage usage percentage, available capacity, and reclaimable space in `StorageDashboardView` and `StorageCleanerWidget` (`85F4.1` — display disk space information to the user). `E174.1` is omitted because disk space is not checked prior to writing files or purging caches.
    - `WidgetExtension` does not compile `DeviceStorageService.swift`, so `WidgetExtension/PrivacyInfo.xcprivacy` declares only `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1`, `1C8F.1`).
  - **`NSPrivacyAccessedAPICategoryFileTimestamp` (Eliminated):**
    - Previously, `App/Sources/Core/Services/VideoCompressorService.swift:110` called `FileManager.default.attributesOfItem(atPath: outputURL.path)` solely to read `[.size]`. Migrated to `outputURL.resourceValues(forKeys: [.fileSizeKey]).fileSize`, eliminating all `FileTimestamp` Required Reason API usage across `photo-cleaner-ios/` (`0` calls to `attributesOfItem`, `attributesOfFileSystem`, `stat*`, `creationDateKey`, `contentModificationDateKey`, `systemUptime`, or `activeInputModes`). `PHAsset.creationDate` is a PhotoKit asset metadata property, not a file-system timestamp API.
- **Data Collection & Tracking:**
  - `NSPrivacyTracking`: `false`
  - `NSPrivacyTrackingDomains`: `[]`
  - `NSPrivacyCollectedDataTypes`: `[]` (zero analytics SDKs, zero ad networks, zero cloud uploads; perceptual hashing, Vision feature prints, Laplacian blur detection, and video compression run 100% on-device).
- **Validator Output (`validate-privacy-manifest.py`):** Exited `0` (clean) for both `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy`.

---

## 2. Payments, StoreKit 2 & Guideline `3.1.2` Compliance

- **Products (`App/Configuration.storekit`, `_developerTeamID = "9S62582432"`):**
  - `pro_lifetime_v1` — `NonConsumable` (`$12.99` reference price, Family Sharing enabled).
  - `pro_annual_v1` — `RecurringSubscription`, period `P1Y` (`1 Year`, `$5.99` reference price, Family Sharing enabled).
- **Paywall Disclosures (`App/Sources/UI/Screens/Paywall/PaywallView.swift` & `CleanerStoreManager.swift`):**
  - Fixed `PaywallView.task` reload guard to check `!storeManager.hasLoadedProducts` rather than `packages.isEmpty` (which was always false due to deterministic fallback packages).
  - Uses dynamic `pkg.localizedPriceString` (`storeManager.lifetimePriceDisplay`, `storeManager.annualPriceDisplay`) from StoreKit 2 `Product.displayPrice`.
  - Displays clear Free vs. Pro comparison columns, subscription title (`Annual Pro`), explicit duration (`1 Year`), localized billed price, auto-renewal and 24-hour cancellation notice (`"automatically renews unless canceled at least 24 hours before the end of the current period"`), Apple Account Settings cancellation instructions, working **Restore Purchases** (`AppStore.sync()` + `Transaction.currentEntitlements`), **Manage Subscriptions**, **Privacy Policy** (`https://helpfulbench.com/apps/cleanroll/privacy`), **Terms (EULA)** (`https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`), and **Help & Support** (`https://helpfulbench.com/apps/cleanroll/support`).
- **Settings Links (`App/Sources/UI/Screens/Settings/SettingsView.swift`):**
  - Wires **Restore Purchases**, **Manage Apple Subscriptions**, offline **100% On-Device Privacy Policy** (`PrivacyInfoSheetView`), **Online Privacy Policy** (`AppConstants.privacyPolicyURL`), **Help & Support** (`AppConstants.supportURL`), **Terms of Use (EULA)** (`AppConstants.appleStandardEULAURL`), and **Contact Support** (`mailto:support@helpfulbench.com` with clipboard fallback).

---

## 3. Info.plist, Entitlements, Export Compliance & Deep Links

- **Usage Descriptions & Localization (`App/Info.plist`, `WidgetExtension/Info.plist`, `App/Resources/InfoPlist.xcstrings`):**
  - Declares only `NSPhotoLibraryUsageDescription` (required for `PHPhotoLibrary.requestAuthorization(for: .readWrite)` scanning and saving compressed videos/confirming deletions to Recently Deleted). Zero unused camera, microphone, location, contacts, health, or ATT keys are declared.
  - `App/Resources/InfoPlist.xcstrings` translates both `CFBundleDisplayName` (`"CleanRoll"`) and `NSPhotoLibraryUsageDescription` across all 23 locales.
- **Entitlements (`App/PhotoCleaner.entitlements`, `WidgetExtension/WidgetExtension.entitlements`):**
  - Strictly `com.apple.security.application-groups` = `["group.com.helpfulbench.photocleaner"]`. No unused `associated-domains` entitlement added.
- **Export Compliance (`App/Info.plist`):**
  - `ITSAppUsesNonExemptEncryption` = `false` (accurate: zero custom cryptography, zero network calls; uses standard Apple OS StoreKit 2 and local PhotoKit/AVFoundation/Vision frameworks only).
- **Local URL Scheme Rationale (`BOTH-UNSAFE-DEEPLINK`):**
  - `App/Info.plist` declares `CFBundleURLSchemes: ["cleanroll"]` strictly for local WidgetKit `widgetURL` / `Link` navigation (`cleanroll://dashboard`, `clean`, `swipe`, `bin`, `paywall`, `settings`). `AppRouter.handleDeepLink(_:)` checks exact scheme equality and maps only allowlisted tab/sheet hosts with zero destructive or privileged side effects.

---

## 4. Accessibility Audit & Compliance Guard Verification

- **Accessibility Remediation (`accessibility-audit.py`):**
  - Baseline: `critical=0 high=0 medium=29 low=10`.
  - Remediated all `29` medium findings:
    - **VoiceOver:** Added `.accessibilityLabel` to icon-only buttons (`SwipeDeclutterView`, `FullResComparisonSheetView`, `SmartCleanView`, `PaywallView`) and `.accessibilityLabel(item.title)` / `.accessibilityHidden(true)` across `UIHelpers.AssetThumbnailView`, `StorageCleanerWidget`, `OnboardingFlowView`, `ReviewBinSheetView`, and `VideoCompressionSheetView`.
    - **Dynamic Type:** Replaced all hardcoded `.system(size: <digits>)` calls with SwiftUI relative text styles across `Typography.swift`, `OnboardingFlowView.swift`, `PaywallView.swift`, `ReviewBinSheetView.swift`, `SmartCleanView.swift`, and `SwipeDeclutterView.swift`.
    - **Reduce Motion:** Checked `@Environment(\.accessibilityReduceMotion)` before animations and card tilt effects in `MainTabView.swift`, `OnboardingFlowView.swift`, `FullResComparisonSheetView.swift`, and `SwipeDeclutterView.swift`.
    - **Color Contrast:** Added `traits.accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled` dynamic palettes in `ThemeColors.swift` and migrated synthetic CoreGraphics demo fills in `DemoPhotoLibraryProvider.swift` to `CGColor(srgbRed:...)`.
  - Post-fix `accessibility-audit.py`: **`Summary. critical=0 high=0 medium=0 low=11`** (remaining 11 low items are advisory heuristics on SwiftUI view files that route haptics through `@MainActor HapticEngine`).
- **Compliance Guard (`bash tools/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh photo-cleaner-ios`):**
  - Post-fix verdict: **`CLEAR. 0 critical risks in the code scan.`** (`Summary. critical=0 high=1 medium=1`).
  - Remaining non-blocking items documented for App Store Connect submission:
    1. `[HIGH] BOTH-UNSAFE-DEEPLINK` (`App/Info.plist:28`): Local-only `cleanroll://` WidgetKit deep-link scheme documented above (no Universal Links server needed for local widget routing).
    2. `[MEDIUM] APPLE-2.3-AGE-RATING-2026`: Reminder to complete the 2026 age rating questionnaire in App Store Connect.
