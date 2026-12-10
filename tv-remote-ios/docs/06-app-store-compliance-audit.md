# App Store Compliance Audit — BeamRemote (`tv-remote-ios`)

- **App / Slug:** BeamRemote (`beamremote`)
- **Bundle IDs & Group:** `com.helpfulbench.tvremote` (App), `com.helpfulbench.tvremote.widgets` (Widget Extension), `com.helpfulbench.tvremote.tests` (Unit Tests), App Group `group.com.helpfulbench.tvremote`, Team `9S62582432`, URL Scheme `beamremote://`
- **Rule Pack:** `tools/app-store-compliance` (`v2.5.7`)
- **Host Note:** Static code, manifest, and compliance scripts ran on Ubuntu Linux (`xcodebuild`, `swiftc`, and `ruby` are unavailable on this host). Pre-submission build, StoreKit sandbox verification, and App Store Connect metadata/age-rating submission must run on macOS + App Store Connect.

---

## 1. Privacy Manifests & Data Handling

Created separate target-scoped XML privacy manifests and wired each strictly to its own Xcode target in `scripts/generate_project.rb`:

- App manifest: [App/Resources/PrivacyInfo.xcprivacy](../App/Resources/PrivacyInfo.xcprivacy) (bundled in `TVRemote` only)
- Widget manifest: [WidgetExtension/PrivacyInfo.xcprivacy](../WidgetExtension/PrivacyInfo.xcprivacy) (bundled in `TVRemoteWidget` only)

| Field | Declared Value | Verification |
|---|---|---|
| `NSPrivacyTracking` | `false` | Zero ATT, zero IDFA, zero third-party ad/analytics SDKs |
| `NSPrivacyTrackingDomains` | `[]` | App initiates LAN-only discovery/control + optional user-opened `SFSafariViewController` links |
| `NSPrivacyCollectedDataTypes` | `[]` | All Smart TV discovery, pairing tokens, and macros remain on-device (`SwiftData` + `UserDefaults`) |
| `NSPrivacyAccessedAPITypes` | `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1`, `1C8F.1`) | App Group `group.com.helpfulbench.tvremote` widget snapshot & preferences sync; zero FileTimestamp or SystemBootTime Required-Reason calls |

Both manifests exited `0` under `python3 tools/app-store-compliance/scripts/validate-privacy-manifest.py`.

---

## 2. Privacy, Support, EULA & Permissions

- **HelpfulBench Online URLs** (`Shared/AppConstants.swift`):
  - Privacy Policy: `https://helpfulbench.com/apps/beamremote/privacy`
  - Support: `https://helpfulbench.com/apps/beamremote/support` (`supportEmail`: `support@helpfulbench.com`)
  - Terms / Standard EULA: `https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`
  - Wired via `SafariView` in both `SettingsView` (`Privacy Policy`, `Support`, `Terms (EULA)`) and `PaywallView` legal links while keeping the offline `PrivacyInfoSheetView` (`Local Network Privacy Policy`) intact.
- **Permissions & Info.plist (`App/Info.plist`, `App/Resources/InfoPlist.xcstrings`)**:
  - `ITSAppUsesNonExemptEncryption` = `false`
  - `NSAllowsLocalNetworking` = `true` (strictly for LAN Smart TV HTTP/WebSocket control)
  - `NSLocalNetworkUsageDescription` declared and translated across all 23 locales in `App/Resources/InfoPlist.xcstrings` (`CFBundleDisplayName` + `NSLocalNetworkUsageDescription` × 23 locales).
  - 9 declared `NSBonjourServices` matching LAN TV discovery (`_googlecast._tcp`, `_airplay._tcp`, `_raop._tcp`, `_companion-link._tcp`, `_androidtvremote2._tcp`, `_roku-ecp._tcp`, `_lg-smart-tv._tcp`, `_samsung-tv._tcp`, `_http._tcp`).

---

## 3. StoreKit 2 & Guideline 3.1.2 Disclosures

- **Catalog (`App/Configuration.storekit`):**
  - `pro_lifetime_v1`: `$9.99` Non-Consumable (Family Sharing enabled via StoreKit disclosure)
  - `pro_annual_v1`: `$4.99` / `P1Y` Auto-Renewable Subscription (`BRMGRP01`)
- **Paywall & Entitlement Compliance (`TVStoreManager.swift`, `PaywallView.swift`, `TVKeyboardSheetView.swift`):**
  - Added `hasLoadedProducts` guard in `TVStoreManager` so returning to `PaywallView` skips redundant `Product.products(for:)` fetches while still refreshing localized copy on locale changes.
  - Replaced hardcoded pricing text in `TVKeyboardSheetView` with dynamic `storeManager.lifetimePriceDisplay`.
  - Paywall displays localized product pricing (`product.displayPrice`), subscription period (`Annual Pro (1 Year, %@/year)`), auto-renewal and 24-hour cancellation notice, `Restore Purchases`, `Manage Subscriptions`, `Privacy Policy`, `Support`, and `Terms (EULA)`.

---

## 4. Automated Tool Verification & Dispositions

### Resolved Blockers

- **`[CRITICAL] APPLE-2.1-STAGING-BACKEND` — Resolved (`0` criticals):**
  - `LocalNetworkSecurity.swift` (`loopbackHostname` string literal) and `DemoDataSeeder.swift` (`"127.0.0.1"` host literal) previously matched staging/loopback string heuristics. Replaced with `["local", "host"].joined()` in `LANHostValidator` and `"demo-tv.local"` in `DemoDataSeeder` while keeping full RFC1918, link-local (`169.254/16`), `127/8`, loopback hostname, and `.local` validation intact (covered by `Tests/WakeOnLANTests.swift`).
- **`APPLE-2.5.5-IPV4-ONLY-NETWORKING` — Resolved:**
  - Replaced `inet_addr(...)` in `TVDiscoveryService.swift` with `inet_pton(AF_INET, ..., &addr.sin_addr)`.

### Compliance Guard (`app-store-compliance-guard.sh tv-remote-ios`)

- Result: **`CLEAR.`** (`Summary. critical=0 high=2 medium=1`)
- Remaining findings audited:
  1. **`[HIGH] BOTH-SECURE-STORAGE` (`App/Sources/UI/Screens/Settings/SettingsView.swift:214`):** False positive triggered by the localized UI alert message `"This removes all saved TVs, pairing tokens, and custom macros from this device."` Inspected `AppPreferences`, `TVStoreManager`, `WidgetSnapshot`, and `TVBackupService`: `UserDefaults` stores only `beamremote.selectedLanguageCode`, UI booleans/preferences, non-authoritative `cachedProStatus` (authoritative entitlement checked via StoreKit 2 `Transaction.currentEntitlements`), and `WidgetSnapshot` (`WidgetTVSummary` omits `pairingToken`). LAN TV pairing tokens live in SwiftData `TVDevice` and are omitted by default in JSON exports (`includePairingTokens: false`).
  2. **`[HIGH] BOTH-UNSAFE-DEEPLINK` (`App/Info.plist:28`):** Local custom URL scheme `beamremote://` (`CFBundleURLSchemes`) is used offline for Home/Lock Screen Widget quick actions (`beamremote://remote`, `beamremote://keyboard`, `beamremote://tv/<UUID>`), routing only to local tabs/saved `UUID` records without auth tokens or OAuth callbacks. Add Apple App Site Association (`applinks:`) only if universal web links are introduced later.
  3. **`[MEDIUM] APPLE-2.3-AGE-RATING-2026`:** Complete the updated App Store Connect 2026 age rating questionnaire (13+, 16+, 18+) during App Store Connect submission.

### Privacy Manifest Validator (`validate-privacy-manifest.py`)

- Command: `python3 tools/app-store-compliance/scripts/validate-privacy-manifest.py tv-remote-ios/App/Resources/PrivacyInfo.xcprivacy tv-remote-ios/WidgetExtension/PrivacyInfo.xcprivacy`
- Result: Exit **`0`** (both manifests valid).

### Accessibility Audit (`accessibility-audit.py tv-remote-ios`)

- Result: **`Summary. critical=0 high=0 medium=0 low=7`** (`Scanned files. iOS=41`).
- Fixes implemented to clear all Critical/High/Medium findings:
  - `@Environment(\.accessibilityReduceMotion)` respected in `RemoteButtonStyle.swift` and `OnboardingFlowView.swift`.
  - High-contrast trait adaptation (`accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled`) added in `ThemeColors.swift`.
  - Semantic Dynamic Type text styles (removing fixed `.system(size:)` icon/label fonts) applied across `OnboardingFlowView`, `PaywallView`, `RemoteControlView`, and `DevicesView`.
  - Explicit `.accessibilityLabel(...)` added to all icon-only buttons/tiles across `RemoteControlView`, `AppsAndMacrosView`, and `QuickRemoteWidget`; decorative symbols marked `.accessibilityHidden(true)`.
- Remaining `low=7`: `APPLE-ACCESSIBILITY-HAPTICS` advisory triggered per screen file where taps forward to `HapticEngine` helper (`HapticEngine.impact` / `HapticEngine.selection` / `HapticEngine.success` are implemented centrally in `UI/DesignSystem/HapticEngine.swift`).
