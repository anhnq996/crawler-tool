# Kanso (`subscription-tracker-ios`) — App Store Compliance Audit (`06-app-store-compliance-audit.md`)

**Date:** December 10, 2026  
**App Identity:** Kanso (`com.helpfulbench.subtracker`), Widget Extension (`com.helpfulbench.subtracker.widgets`), Unit Tests (`com.helpfulbench.subtracker.tests`), App Group (`group.com.helpfulbench.subtracker`), Development Team `9S62582432`.  
**Audit Environment:** Code-level static audit on Linux host (`xcodebuild`, iOS Simulator, physical device testing, and `ruby -c` were **not** run on this Linux host).

---

## 1. Automated Verification Summary

| Check | Command | Outcome | Notes |
| --- | --- | --- | --- |
| App Store Compliance Guard | `bash tools/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh subscription-tracker-ios` | **PASS (`CLEAR.`)** | `critical=0`, `high=2`, `medium=3` (all documented below) |
| App Privacy Manifest | `python3 tools/app-store-compliance/scripts/validate-privacy-manifest.py subscription-tracker-ios/App/Resources/PrivacyInfo.xcprivacy` | **PASS (`exit 0`)** | Valid XML plist; `CA92.1`, `1C8F.1` |
| Widget Privacy Manifest | `python3 tools/app-store-compliance/scripts/validate-privacy-manifest.py subscription-tracker-ios/WidgetExtension/PrivacyInfo.xcprivacy` | **PASS (`exit 0`)** | Isolated Widget manifest; `CA92.1`, `1C8F.1` |
| Accessibility Audit | `python3 tools/app-store-compliance/scripts/accessibility-audit.py subscription-tracker-ios` | **PASS (`critical=0 high=0`)** | `critical=0`, `high=0`, `medium=26`, `low=14` |
| Localization Catalogs | `App/Resources/Localizable.xcstrings` & `InfoPlist.xcstrings` | **PASS (`100%`)** | `479` UI keys + `2` InfoPlist keys × `23` locales (`0` missing); `212` `L10n.tr` keys verified present |
| Xcode Project Integrity | `SubscriptionTracker.xcodeproj/project.pbxproj` | **Verified** | `24` `knownRegions` (`Base` + 23 locales), isolated App/Widget `PrivacyInfo.xcprivacy` refs (`12` references, `0` cross-target leaks) |

---

## 2. Finding-by-Finding Triage (`guard.sh` & `accessibility-audit.py`)

### 2.1 `[HIGH] BOTH-SECURE-STORAGE` (`PrivacyPolicySheetView.swift:51`) — **False Positive (Verified Safe)**
- **Why triggered:** Static scanner rule pairs any occurrence of `UserDefaults` with policy/security prose keywords (`"credentials"`, `"tokens"`, `"bank"`).
- **Verification:** `App/Sources/UI/Screens/Settings/PrivacyPolicySheetView.swift` states Kanso's privacy pledge that users never enter bank or Plaid credentials and nothing is transmitted off-device. Across all targets, `UserDefaults` stores only non-sensitive UI/preference state (`kanso.selectedLanguageCode`, display currency preference, notification reminder offset, demo-seed flag, and non-sensitive widget display snapshots in `group.com.helpfulbench.subtracker`). Zero access tokens, passwords, private keys, or credentials are stored in `UserDefaults`.

### 2.2 `[HIGH] BOTH-UNSAFE-DEEPLINK` (`App/Info.plist:28`) — **Intentional Widget Deep Link (Safe Without Server)**
- **Why triggered:** `App/Info.plist` declares custom URL scheme `kanso` (`CFBundleURLName = com.helpfulbench.subtracker`) without `associated-domains`.
- **Verification:** `kanso://` is used exclusively for local WidgetKit deep-link routing from `UpcomingRenewalsWidget` into subscription details/radar tabs inside the app (`SubscriptionTrackerApp.swift`). Kanso has zero backend server and accepts no sensitive tokens or authentication callbacks via URL parameters, so Universal Links (`associated-domains`) are not applicable.

### 2.3 `[MEDIUM] APPLE-5.1.2-AI-NO-CONSENT-MODAL` (`ServiceCatalog.swift:247`) — **False Positive (Catalog Metadata Only)**
- **Why triggered:** `ServiceCatalog.swift` contains the `"anthropic"` string inside a static URL/catalog entry (`Claude` subscription tracking template) alongside other software subscription templates.
- **Verification:** Kanso makes zero calls to Anthropic, OpenAI, or any third-party AI inference API. All text parsing (receipt OCR via Vision / `ReceiptOCRService.swift` + `ReceiptParser.swift`) executes 100% on-device.

### 2.4 `[MEDIUM] APPLE-ACCESSIBILITY-DYNAMICTYPE` (`WidgetExtension/Sources/UpcomingRenewalsWidget.swift:452`)
- **Context:** `WidgetAvatar` renders an SF Symbol inside a fixed-dimension square avatar container (`frame(width: size, height: size)`), where `WidgetKit` fixes overall widget bounds. All text labels inside `UpcomingRenewalsWidget.swift` were converted to Dynamic Type SwiftUI text styles (`headline`, `subheadline`, `caption`, `caption2`) and `L10n.tr(..., locale: activeLocale)`.

### 2.5 `[MEDIUM] APPLE-2.3-AGE-RATING-2026` — **App Store Connect Action**
- Complete Apple's updated 2026 age rating questionnaire (`13+`, `16+`, `18+`) in App Store Connect prior to submission (Kanso is a personal finance utility with zero user-generated content, social feeds, or mature themes; expected rating `4+`).

### 2.6 Accessibility Audit Breakdown (`critical=0`, `high=0`, `medium=26`, `low=14`)
- **`critical` & `high`:** `0` remaining after UI remediations (`ThemeColors.swift` high-contrast awareness via `accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled`, `Typography.swift`, `LanguagePickerView.swift`, `RadarDashboardView.swift`, `PaywallView.swift`, `HeroSpendCard.swift`, `InsightsView.swift`, `OnboardingFlowView.swift`, `QuickAddSheetView.swift`, `RenewalCalendarView.swift`, `SubscriptionDetailView.swift`, `CancelGuideSheetView.swift`, and `UpcomingRenewalsWidget.swift`).
- **`medium=26`:** All remaining medium items reside in `App/Sources/Core/Services/ExportService.swift` fixed-page US Letter (`612x792`) `UIGraphicsPDFRenderer` print-layout coordinate/font constants (intentional fixed PDF document typography, not interactive SwiftUI views).
- **`low=14`:** Interactive tap/button checks in SwiftUI view files that delegate haptic feedback through `HapticEngine` rather than calling `UIImpactFeedbackGenerator` directly inside the view file.

---

## 3. StoreKit 2, Guideline 3.1.2 & Security Audit

1. **Product Loading & Reload Guard (`App/Sources/Core/Services/RevenueCatManager.swift`):**
   - Added `hasLoadedStoreProducts` flag and `.task { if !revenueCat.hasLoadedStoreProducts { await revenueCat.loadOfferings() } }` guard in `PaywallView.swift`.
   - Added `startListeningForTransactions()` (`Transaction.updates` task) and `refreshLocalStoreKitEntitlements()` validating `Transaction.currentEntitlements` with explicit `revocationDate == nil` and future `expirationDate` checks.
   - Removed unsafe fallback auto-unlock paths so purchases never unlock `isPro` without a verified StoreKit 2 / RevenueCat transaction (including lazy `Product.products(for:)` fetch when cached package products are nil).
2. **Guideline 3.1.2 Subscription Disclosures (`PaywallView.swift`):**
   - Localized pricing uses StoreKit 2 `pkg.localizedPriceString` directly rather than hardcoded USD strings.
   - Displays unconditional, localized auto-renewal and 24-hour cancellation disclosures beneath purchase controls alongside working **Restore Purchases**, **Manage Subscriptions** (`appleSubscriptionsManageURL`), **Terms of Use (EULA)** (`appleStandardEULAURL`), **Online Privacy Policy** (`privacyPolicyURL`), **Help & Support** (`supportURL`), and offline **Privacy Policy** (`PrivacyPolicySheetView`).
   - Updated `App/Sources/Core/Services/RevenueCatManager.swift` package subtitle fallback copy via `refreshLocalizedCopy(locale:)`.
3. **HelpfulBench URLs (`Shared/AppConstants.swift`, `SettingsView.swift`, `PaywallView.swift`, `PrivacyPolicySheetView.swift`, `AppStoreMetadata/metadata/en-US/description.txt`):**
   - `privacyPolicyURL`: `https://helpfulbench.com/apps/kanso/privacy`
   - `supportURL`: `https://helpfulbench.com/apps/kanso/support`
   - `appleStandardEULAURL`: `https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`
   - `supportEmail`: `support@helpfulbench.com`
   - All external URL links open via in-app `SafariView`, while the offline `PrivacyPolicySheetView` remains intact so reviewers can inspect privacy guarantees even offline.
4. **Encryption & Widget Target Isolation:**
   - `App/Info.plist` sets `ITSAppUsesNonExemptEncryption = false`.
   - `WidgetExtension/` imports Apple frameworks (`SwiftUI`, `UIKit`, `WidgetKit`) and `Shared/` symbols only — zero RevenueCat/app-service imports.
   - Zero banned patterns across Swift targets (`0` `Dictionary(uniqueKeysWithValues:)`, `0` 1-arg `.onChange`, `0` `String(localized:)` outside `Shared/L10n.swift`).

---

## 4. Privacy Manifests (`PrivacyInfo.xcprivacy`) & Localization (`L10n`)

- **App Manifest (`App/Resources/PrivacyInfo.xcprivacy`) & Widget Manifest (`WidgetExtension/PrivacyInfo.xcprivacy`):**
  - `NSPrivacyTracking`: `false`
  - `NSPrivacyTrackingDomains`: `[]`
  - `NSPrivacyCollectedDataTypes`: `[]`
  - `NSPrivacyAccessedAPITypes`: `NSPrivacyAccessedAPICategoryUserDefaults` with reasons `CA92.1` (app target UserDefaults access) and `1C8F.1` (App Group `group.com.helpfulbench.subtracker` UserDefaults access).
  - Source audit confirmed zero `FileTimestamp`, `DiskSpace`, `SystemBootTime`, or `ActiveKeyboards` Required Reason API usage in `subscription-tracker-ios`.
  - Updated `scripts/generate_project.rb` and `SubscriptionTracker.xcodeproj/project.pbxproj` so the App target embeds only `App/Resources/PrivacyInfo.xcprivacy` and the Widget target embeds only `WidgetExtension/PrivacyInfo.xcprivacy`.
- **23-Language Localization:**
  - `Shared/L10n.swift` supports `"system"` + 23 locales (`en`, `en-GB`, `vi`, `ja`, `ko`, `de`, `fr`, `es`, `it`, `pt-BR`, `pt-PT`, `nl`, `pl`, `sv`, `da`, `nb`, `fi`, `cs`, `tr`, `zh-Hans`, `zh-Hant`, `th`, `id`), `storageKey = "kanso.selectedLanguageCode"`, and `"no" -> "nb"` normalization fallback.
  - `App/Resources/Localizable.xcstrings` (`479` keys × `23` locales = `0` missing values) and `App/Resources/InfoPlist.xcstrings` (`CFBundleDisplayName`, `NSCameraUsageDescription` × `23` locales = `0` missing values).
  - `LanguagePickerView.swift` routes all UI strings (`Select Language`, search placeholder, System Default title/subtitle, Done/Cancel, section headers) through `L10n.tr(..., locale: locale)` and refreshes `RevenueCatManager.refreshLocalizedCopy(locale:)`.
  - `Tests/L10nTests.swift` verifies `no -> nb` fallback, all 23 locales across new UI keys, HelpfulBench `privacyPolicyURL`/`supportURL`/`appleStandardEULAURL`, and `RevenueCatManager.hasLoadedStoreProducts` initial state.
