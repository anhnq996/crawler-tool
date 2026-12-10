# App Store Compliance Audit — CueLens (`teleprompter-ios`)

- **App / Bundle ID:** CueLens (`com.helpfulbench.teleprompter`)
- **Widget Extension Bundle ID:** `com.helpfulbench.teleprompter.widgets`
- **Test Bundle ID:** `com.helpfulbench.teleprompter.tests`
- **App Group:** `group.com.helpfulbench.teleprompter`
- **Audit Mode:** Static code & configuration audit on Linux host (`xcodebuild` runtime build/Simulator verification must still run on macOS before submission).

---

## 1. Automated Compliance Tool Results

| Check | Command | Outcome | Notes |
| :--- | :--- | :--- | :--- |
| Privacy Manifest Validator | `python3 tools/app-store-compliance/scripts/validate-privacy-manifest.py teleprompter-ios/App/Resources/PrivacyInfo.xcprivacy teleprompter-ios/WidgetExtension/PrivacyInfo.xcprivacy` | **PASS (`exit 0`, 0 issues)** | Both App and Widget targets include valid `PrivacyInfo.xcprivacy`. |
| Accessibility Audit | `python3 tools/app-store-compliance/scripts/accessibility-audit.py teleprompter-ios` | **PASS (`critical=0, high=0, medium=0, low=10`)** | 10 `[LOW]` `APPLE-ACCESSIBILITY-HAPTICS` advisories only (see §6). |
| Compliance Guard | `bash tools/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh teleprompter-ios` | **CLEAR (`critical=0, high=2, medium=2`)** | `0` critical findings; all `[HIGH]`/`[MEDIUM]` items triaged in §7. |

---

## 2. Privacy Manifests (`PrivacyInfo.xcprivacy`)

Added two separate Privacy Manifest files — each attached solely to its respective target's `Resources` build phase in `Teleprompter.xcodeproj/project.pbxproj` and `scripts/generate_project.rb`:
- `teleprompter-ios/App/Resources/PrivacyInfo.xcprivacy` → `Teleprompter` target (`Resources` phase).
- `teleprompter-ios/WidgetExtension/PrivacyInfo.xcprivacy` → `TeleprompterWidget` target (`Resources` phase).

Both manifests declare:
- `NSPrivacyTracking`: `<false/>`
- `NSPrivacyTrackingDomains`: `<array/>`
- `NSPrivacyCollectedDataTypes`: `<array/>`
- `NSPrivacyAccessedAPITypes`:
  - `NSPrivacyAccessedAPICategoryUserDefaults` with reasons:
    - `CA92.1`: Accessing `UserDefaults.standard` for user preferences (`AppPreferences`, selected language key `"cuelens.selectedLanguageCode"` in `L10n`).
    - `1C8F.1`: Accessing shared App Group `UserDefaults(suiteName: "group.com.helpfulbench.teleprompter")` across the main app and `TeleprompterWidget` (`AppPreferences`, `CLStoreManager`, `L10n`, `WidgetSnapshotStore`).

Static grep verified **zero** uses of FileTimestamp (`attributesOfItem`, `creationDate`, `modificationDate`), SystemBootTime (`systemUptime`, `mach_absolute_time`), DiskSpace (`volumeAvailableCapacity*`), or ActiveKeyboards (`activeInputModes`) — camera recording size reads use `url.resourceValues(forKeys: [.fileSizeKey])` in `CameraRecorderEngine.swift`.

---

## 3. In-App Purchases, Subscriptions & Guideline `3.1.2`

- **StoreKit 2 Configuration (`App/Configuration.storekit`, `CLStoreManager.swift`):**
  - `pro_lifetime_v1` (`NonConsumable`, fallback `$14.99`, Family Shareable).
  - `pro_annual_v1` (`Auto-Renewable Subscription`, `1 Year` / `P1Y`, fallback `$6.99`, Family Shareable).
  - Verified at launch and on updates via `Transaction.currentEntitlements` and `Transaction.updates`; includes working **Restore Purchases** (`AppStore.sync()`) and **Manage Subscriptions** (`https://apps.apple.com/account/subscriptions`).
- **Guideline 3.1.2 Disclosures (`PaywallView.swift` & `CLStoreManager.swift`):**
  - `CLStoreManager` tracks `hasLoadedStoreProducts` so `PaywallView` retries `loadProducts()` if initial offline launch failed, displaying dynamic localized StoreKit pricing (`pkg.localizedPriceString`).
  - Displays localized plan title (`Annual Pro` / `Lifetime Pro`), explicit duration (`"1 Year"` / `"One-time"`), unconditional annual auto-renewal terms whenever the annual package is present (`"%@ (%@ / 1 Year) automatically renews unless canceled at least 24 hours before the end of the current period. Payment is charged to your Apple ID account at confirmation and can be managed or canceled anytime in Apple Account Settings."`), and one-time Family Sharing terms for Lifetime Pro — localized across all 23 supported languages.
  - Footer includes accessible actions for **Privacy Policy** (bundled localized `PrivacyPolicySheetView`), **Terms (EULA)** (`AppConstants.appleStandardEULAURL` opened via `SFSafariViewController`), and **Manage Subscriptions**.
- **Core Functionality Without Payment (Guideline 3.1.1 / 3.2.2):** Recording 1080p HD video takes, saving takes locally, exporting takes to Photos, script creation (up to 5 free user scripts + sample scripts), file import, JSON/Markdown backup, and constant-WPM teleprompter scrolling work free with zero ads.

---

## 4. Permissions, Privacy UI, Export Compliance & Entitlements

- **`App/Info.plist` & Localized `InfoPlist.xcstrings` (23 locales):**
  - `NSCameraUsageDescription`: truthful on-device camera recording rationale.
  - `NSMicrophoneUsageDescription`: truthful audio recording + on-device Voice Sync rationale.
  - `NSSpeechRecognitionUsageDescription`: truthful on-device `Speech` scrolling rationale.
  - `NSPhotoLibraryAddUsageDescription`: add-only permission requested when exporting video takes to Photos.
  - `ITSAppUsesNonExemptEncryption`: `false` (no custom/non-exempt cryptography).
- **In-App Privacy Policy, HelpfulBench URLs & Support (`Shared/AppConstants.swift`, `SettingsView.swift`, `PrivacyPolicySheetView.swift`, `PaywallView.swift`):**
  - Offline-ready localized 6-section Privacy Policy modal (`PrivacyPolicySheetView`) accessible from both `SettingsView` and `PaywallView`.
  - `AppConstants.privacyPolicyURL` (`https://helpfulbench.com/apps/cuelens/privacy`), `AppConstants.supportURL` (`https://helpfulbench.com/apps/cuelens/support`), and `AppConstants.appleStandardEULAURL` (`https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`) open via in-app `SafariView` in `SettingsView` (**Online Privacy Policy**, **Terms (EULA)**, **Help & Support**; `270` `Localizable.xcstrings` keys × `23` locales), alongside **Contact Support** (`mailto:support@helpfulbench.com` with automatic clipboard copy fallback alert).
- **Minimal Entitlements (`App/Teleprompter.entitlements`, `WidgetExtension/WidgetExtension.entitlements`):**
  - Contains strictly `com.apple.security.application-groups` (`group.com.helpfulbench.teleprompter`) — zero unrequested Push/iCloud/HealthKit/Associated Domains entitlements.

---

## 5. Localization & App Languages

- `Shared/L10n.swift` supports `"system"` (System Default) + all `23` locales (`en`, `en-GB`, `vi`, `ja`, `ko`, `de`, `fr`, `es`, `it`, `pt-BR`, `pt-PT`, `nl`, `pl`, `sv`, `da`, `nb`, `fi`, `cs`, `tr`, `zh-Hans`, `zh-Hant`, `th`, `id`) with `"no" -> "nb"` fallback and persisted under `"cuelens.selectedLanguageCode"`.
- Both `App/Resources/Localizable.xcstrings` (`268` keys × `23` locales) and `App/Resources/InfoPlist.xcstrings` (`5` keys × `23` locales) have `100%` translated coverage with specifier parity; verified by `Tests/L10nTests.swift` and `Teleprompter.xcodeproj`'s `24` `KNOWN_REGIONS`.

---

## 6. Accessibility Remediation (`accessibility-audit.py`)

- Replaced hardcoded overlay/status font sizes in `OnboardingFlowView.swift`, `QuickPromptWidget.swift`, and `Typography.swift` (`largeTitle`/`caption`/semantic font styles) with Dynamic Type styles, added `UIAccessibility.isDarkerSystemColorsEnabled` / high-contrast support in `ThemeColors.swift`, added `accessibilityReduceMotion` checks in `PrompterStudioView.swift` & `OnboardingFlowView.swift`, and added descriptive localized accessibility labels to icon-only controls (`SettingsView`, `ScriptsLibraryView`, `PrompterStudioView`, `TakesLibraryView`, `TakeDetailView`).
- **Remaining `[LOW] APPLE-ACCESSIBILITY-HAPTICS` advisories (`10` views):** App triggers haptics cleanly through the centralized `HapticEngine` helper (`DesignSystem/HapticEngine.swift`) respecting the user's Settings `Haptic Feedback` toggle (`preferences.hapticsEnabled`), so individual views delegate rather than calling `UIImpactFeedbackGenerator` inline.

---

## 7. Compliance Guard Finding Triage (`app-store-compliance-guard.sh`)

- **`[HIGH] BOTH-SECURE-STORAGE` (`PrompterStudioView.swift:192`):** Confirmed **false positive**. Line `192` computes `cachedWordCount = max(1, VoiceSyncMatcher.tokenize(text).count)` (NLP teleprompter word count), while `UserDefaults` stores only non-sensitive UI preferences, `"cuelens.selectedLanguageCode"`, and non-authoritative widget/Pro cache flags (real IAP verification uses `StoreKit.Transaction.currentEntitlements`). Zero tokens, passwords, or API keys exist in `UserDefaults`.
- **`[HIGH] BOTH-UNSAFE-DEEPLINK` (`App/Info.plist:28`):** Local-only WidgetKit navigation scheme (`cuelens://scripts`, `cuelens://studio`, `cuelens://takes`, `cuelens://settings`, `cuelens://paywall`, `cuelens://script/<UUID>`). No backend server exists, no auth tokens or sensitive parameters cross URL routes, and unused `associated-domains` entitlements must not be added.
- **`[MEDIUM] APPLE-ACCESSIBILITY-DYNAMICTYPE` (`PrompterStudioView.swift:362`):** Intentional user-controlled teleprompter script font size (`20–72 pt` range, `minFontSize = 20.0`, `maxFontSize = 72.0`) for readable distance scrolling beside the camera lens. All UI chrome/labels use semantic Dynamic Type styles.
- **`[MEDIUM] APPLE-2.3-AGE-RATING-2026`:** Reminder for App Store Connect metadata submission: complete the 2026 age rating questionnaire (`13+`/`16+`/`18+` descriptors), copy the configured HelpfulBench URLs (`https://helpfulbench.com/apps/cuelens/privacy` and `/support`) into App Store Connect metadata, and upload screenshots before submitting the archive on macOS.
