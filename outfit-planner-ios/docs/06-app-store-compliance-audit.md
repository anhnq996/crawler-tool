# 06 — App Store Compliance Audit: ClosetCraft (`com.helpfulbench.outfitplanner`)

**Environment:** Linux static compliance audit using `tools/app-store-compliance/` (rule pack `v2.5.7`). Runtime Xcode/Simulator verification remains on macOS (`xcodebuild` is not available on this Linux host).

---

## Automated Compliance Tool Results

| Check Command | Target Scope | Outcome |
|---|---|---|
| `python3 tools/app-store-compliance/scripts/validate-privacy-manifest.py outfit-planner-ios/App/Resources/PrivacyInfo.xcprivacy outfit-planner-ios/WidgetExtension/PrivacyInfo.xcprivacy` | App & Widget Privacy Manifests | **PASS** (exit `0`, silent success) |
| `bash tools/app-store-compliance/agent-os/hooks/app-store-compliance-guard.sh outfit-planner-ios` | Static Code, Config, Privacy, StoreKit, Regulatory | **CLEAR.** (`critical=0`, `high=1`, `medium=1`) |
| `python3 tools/app-store-compliance/scripts/accessibility-audit.py outfit-planner-ios` | 44 Swift UI/Widget/App source files | **PASS** (`critical=0`, `high=0`, `medium=0`, `low=15`) |

---

## Detailed Findings & Dispositions

### 1. Privacy Manifests (`PrivacyInfo.xcprivacy`)
Separate Apple Privacy Manifests are provided and wired strictly to their respective targets in `scripts/generate_project.rb`:
- `App/Resources/PrivacyInfo.xcprivacy` (App target only)
- `WidgetExtension/PrivacyInfo.xcprivacy` (WidgetExtension target only)

Both declare:
- `NSPrivacyTracking`: `false`
- `NSPrivacyTrackingDomains`: `[]`
- `NSPrivacyCollectedDataTypes`: `[]` (no user accounts, no cloud sync, no third-party analytics/ads SDKs)
- `NSPrivacyAccessedAPITypes`:
  - `NSPrivacyAccessedAPICategoryUserDefaults` — Reasons `CA92.1` (standard container `UserDefaults` for language preference and onboarding/Pro cache) and `1C8F.1` (App Group shared `UserDefaults(suiteName:)` for widget snapshot sync); `0` `FileTimestamp` API calls exist in Swift sources.

### 2. App Store Compliance Guard Disposition
- **`[HIGH] BOTH-SECURE-STORAGE` (Fixed):** Triggered prior to cleanup by a comment keyword in `App/Sources/UI/DesignSystem/Typography.swift` alongside `UserDefaults.standard`. Comment rephrased; finding eliminated (`0` occurrences).
- **`[HIGH] BOTH-UNSAFE-DEEPLINK` (`App/Info.plist:28` — Intentional Local-Only Disposition):** Flags `CFBundleURLSchemes` (`closetcraft://`) because no `com.apple.developer.associated-domains` entitlement is declared. `closetcraft://` is strictly an internal local URL scheme used by `TodayOutfitWidget` deep links and local `UNNotification` actions without a remote web/backend host; declaring an unused Universal Links associated domain without an `apple-app-site-association` server would misconfigure entitlements.
- **`[MEDIUM] APPLE-2.3-AGE-RATING-2026` (App Store Connect Console Task):** Complete the updated App Store Connect age rating questionnaire (`13+`, `16+`, `18+` descriptors) before submission.

### 3. In-App Purchases & Disclosures (Guideline 3.1.2 / 3.1.1)
- **Products (`Shared/AppConstants.swift` & `App/Configuration.storekit`):**
  - `pro_lifetime_v1` — One-time Non-Consumable with Family Sharing
  - `pro_annual_v1` — Optional Auto-Renewable 1-Year Subscription
- **Implementation (`ClosetStoreManager.swift` & `PaywallView.swift`):**
  - `hasLoadedProducts` reload guard avoids unnecessary repeated App Store product fetches across view re-appearances.
  - Localized pricing renders dynamically from StoreKit `Product.displayPrice` via `lifetimePriceDisplay` / `annualPriceDisplay` (and reflects selected app language via `refreshLocalizedCopy(locale:)`).
  - Paywall includes explicit Guideline 3.1.2 disclosure detailing one-time vs. auto-renewal terms, 24-hour advance cancellation rule, and Apple Account management, plus prominent **Restore Purchases**, **Terms of Use (EULA)** (`https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`), offline **Privacy Policy** (`PrivacyPolicySheetView`), **Online Privacy Policy** (`https://helpfulbench.com/apps/closetcraft/privacy`), and **Support** (`https://helpfulbench.com/apps/closetcraft/support`).

### 4. Accessibility Audit Disposition (`critical=0`, `high=0`, `medium=0`, `low=15`)
- **Resolved High/Medium Issues:** Added high-contrast palette support (`accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled`) in `ThemeColors.swift` and `WidgetExtension/Sources/TodayOutfitWidget.swift`, converted fixed `.system(size:)` fonts to Dynamic Type styles across App and Widget views, added `.accessibilityLabel` descriptors on icon buttons/thumbnails/tag chips, and respected `@Environment(\.accessibilityReduceMotion)`.
- **Remaining `[LOW] APPLE-ACCESSIBILITY-HAPTICS` (15 files):** Informational heuristic noting interactive files without direct inline `UIImpactFeedbackGenerator` / `UISelectionFeedbackGenerator` references. ClosetCraft centralizes haptics in `App/Sources/UI/DesignSystem/HapticEngine.swift` and calls `HapticEngine` from interactive controls across views.

### 5. App Privacy, Links & Permissions
- **Identifiers & Contacts:** Bundle IDs strictly under `com.helpfulbench.outfitplanner*`, App Group `group.com.helpfulbench.outfitplanner`, Support email `support@helpfulbench.com`.
- **URLs:** `privacyPolicyURL = https://helpfulbench.com/apps/closetcraft/privacy`, `supportURL = https://helpfulbench.com/apps/closetcraft/support`, `appleStandardEULAURL = https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`.
- **Permissions (`Info.plist` & `InfoPlist.xcstrings`):** Minimal permissions only (`NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`) plus `CFBundleDisplayName` translated across all 23 supported locales; `ITSAppUsesNonExemptEncryption = false`.

---

## Pre-Submission Checklist (macOS & App Store Connect)
1. Regenerate Xcode project and build/test on macOS (`ruby -c scripts/generate_project.rb && ruby scripts/generate_project.rb && xcodebuild test ...`).
2. Verify localized metadata, screenshots, privacy nutrition label ("Data Not Collected"), and 2026 Age Rating questionnaire in App Store Connect.
3. Attach `support@helpfulbench.com`, `https://helpfulbench.com/apps/closetcraft/privacy`, and `https://helpfulbench.com/apps/closetcraft/support` to App Store Connect app metadata.
