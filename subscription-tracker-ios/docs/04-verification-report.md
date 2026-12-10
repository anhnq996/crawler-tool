# 04 — Verification, QA & App Store Release Readiness Report

**App:** **Kanso** (`Kanso: Subscription Tracker`)  
**Bundle ID:** `com.helpfulbench.subtracker` · Widget: `com.helpfulbench.subtracker.widgets` · Tests: `com.helpfulbench.subtracker.tests`  
**Verified by:** `ios-verifier`  
**Date:** December 9, 2026  
**Toolchain & Simulators:** Xcode 26.3 (`17C529`), Swift 5 Language Mode (`SWIFT_VERSION = 5.0`), iOS 26.3.1 Simulator Runtime (`iPhone 17 Pro`, `iPhone 17 Pro Max`, `iPad Pro 13-inch (M5)`)  
**Overall Verdict:** **PASS — 100% GREEN (Release-Ready Pending Operator ASC Keys/Hosting)**

---

## 1. Executive Summary

Every verification gate in `docs/03-final-plan.md` (Section 4 & Section 5) passed with **zero compiler errors, zero compiler warnings across project targets, 22/22 unit tests passing, 25/25 App Store Connect screenshots generated from live iOS Simulator renders and verified opaque RGB, 23/23 compiled Xcode string catalog locales, and 24/24 App Store Connect metadata locales compliant with all character limits**.

During verification, live build, test, and visual Simulator QA caught **6 real defects** across Core, UI, and Screenshot automation — all 6 were routed to their owning workers, fixed cleanly, rebuilt, and re-verified green:

| # | Defect Found During Verification | Owner | Resolution & Re-Verification |
|---|---|---|---|
| 1 | `App/Sources/Core/Services/ExportService.swift:217`: `error: extra argument 'atomically' in call` on `Data.write(to:atomically:)` | `ios-core` | Changed to `try data.write(to: url, options: .atomic)` (#30); compiled with 0 errors/warnings. |
| 2 | Missing `subscription-tracker-ios/.gitignore` for build/xcresult artifacts | `ios-core` | Added `.gitignore` (#30); verified clean repo with no `.build/` or `DerivedData/`. |
| 3 | `App/Sources/UI/Screens/Calendar/RenewalCalendarView.swift:374`: `if let selectedDate` shadowed `@State var selectedDate: Date?` | `ios-ui` | Renamed local binding to `if let selected = selectedDate` + `self.selectedDate = nil` (#32); compiled cleanly. |
| 4 | `SubscriptionMathTests.testDecimalPrecisionAndBillingNormalization` failed on quarterly/semiAnnual (`9.999999...` vs `10`) due to pre-divided `monthlyMultiplier` | `ios-core` | Updated `SubscriptionItem.monthlyNormalizedAmount` to divide directly (`amount / 3`, `amount / 6`, `amount / 12`, `(amount * 52) / 12`) (#41); **22/22 tests passed**. |
| 5 | Live iOS 26 Simulator visual QA caught: (a) async `TabView` selection updated floating tab pill without switching tab body; (b) 4 stacked `.sheet()` modifiers + `0.15s` delay dropped `scanner`/`cancel`/`paywall` sheets; (c) stale `isPro` persisted into Paywall launches; (d) `capture_screenshots.sh` 2–3s sleep captured blue `UILaunchScreen` & host `VND` currency | `ios-ui` + `asset-designer` | `ios-ui` set `AppRouter(initialTab:)` synchronously, consolidated to a single `.sheet(item: $bindableRouter.activeSheet)`, delayed `-uitest-screen` sheet launch to `800ms`, and added `-uitest-free` / Paywall non-Pro reset (#47). `asset-designer` added launch-dismissal polling (`> 180 KB` + `2.0s` settle) and default `-AppleLanguages "(en)" -AppleLocale en_US` (#46). All 10 raw renders + 25 composites verified crisp & non-blank. |
| 6 | Live Paywall visual QA spotted gold `"Best Value · Pay Once"` pill truncating to `"Best Value · Pay O..."` inline next to `Lifetime Pro` + `$14.99` | `ios-ui` | Moved gold capsule above the title/price row inside `PaywallView` (#50); re-verified zero truncation on `iPhone 17 Pro Max`. |

---

## 2. Xcode Project Generation & Build/Test Verification

### 2.1 `ruby scripts/generate_project.rb`
```text
Generated /Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/SubscriptionTracker.xcodeproj
  Shared Swift files:  3
  App Swift files:     33
  Widget Swift files:  2
  Test Swift files:    5
  Known regions:       24
  Shared scheme:       .../SubscriptionTracker.xcodeproj/xcshareddata/xcschemes/SubscriptionTracker.xcscheme
```

- **Targets built & validated:**
  - `SubscriptionTracker.app` (iOS 17.0+, `SWIFT_VERSION = 5.0`)
  - `SubscriptionTrackerWidget.appex` (embedded in `PlugIns/`, `ValidateEmbeddedBinary` PASSED)
  - `SubscriptionTrackerTests.xctest` (hosted by `SubscriptionTracker.app`)
- **SPM Dependency Resolution:**
  - `RevenueCat`: `https://github.com/RevenueCat/purchases-ios-spm.git @ 5.107.0`
  - Verified in `project.pbxproj`: `XCRemoteSwiftPackageReference`, `XCSwiftPackageProductDependency`, and `RevenueCat in Frameworks` build file all present.

### 2.2 Full Unit Test Run (`xcodebuild test`)
Command (run with `-derivedDataPath /tmp/kanso-derived-data -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO` on booted iOS 26.3.1 Simulators — verified on both `iPhone 17 Pro` and final tree on `iPhone 17 Pro Max`):

| Test Suite | Tests Executed | Passed | Failed | Highlights Verified |
|---|---:|---:|---:|---|
| `CurrencyConverterTests` | 5 | 5 | 0 | All 32 bundled rates, identity & cross-currency FX, manual FX overrides, zero-decimal rules (`JPY/KRW/VND/CLP/ISK/HUF/TWD/IDR`), `hasConversion` |
| `ExportServiceTests` | 3 | 3 | 0 | CSV header & RFC-4180 escaping, JSON envelope backup round-trip, malformed JSON error handling |
| `NotificationSchedulerTests` | 2 | 2 | 0 | Deadline-aware trial reminders (App Store/Play `-24h`), Free vs Pro limits, strict rolling 60-notification cap + slot #60 keep-alive |
| `ReceiptParserTests` | 6 | 6 | 0 | US single receipt, EU comma decimals, Japanese Yen (`¥`), Vietnamese zero-decimal (`₫`), free trial detection, multi-row Apple Subscriptions screenshot bulk import |
| `SubscriptionMathTests` | 6 | 6 | 0 | Exact `Decimal` precision across weekly/monthly/quarterly/semiAnnual/yearly & `VND 2,990,000`, `-24h` store deadline math, expired trial auto-conversion, cancel annual savings, 60+ regional catalog sorting (`JP`/`VN`/`KR`), RevenueCat placeholder guard |
| **TOTAL** | **22** | **22** | **0** | **`** TEST SUCCEEDED **` (0 errors, 0 project warnings)** |

---

## 3. Live Simulator Visual QA & Localization Runtime Verification

All live screens were captured via `xcrun simctl launch` + `xcrun simctl io screenshot` on `iPhone 17 Pro Max` (iOS 26.3.1) and `iPad Pro 13-inch (M5)` (iOS 26.3.1) with clean `9:41` status bar override and visually inspected pixel-by-pixel:

| Screen / Locale | Device | Visual QA Result | Notes |
|---|---|---|---|
| `01_radar` (EN-US) | iPhone 17 Pro Max & iPad Pro 13" | **PASS** | `≈ $53.72 / mo`, `5 active`, `2 trials`, `Saved $455.28/yr`, `Converted to USD · rates as of Dec 2026`, red `Perplexity Pro (16h left)` & amber `Super Duolingo (2d left)` with explicit 24h App Store cancel warning. |
| `02_scanner` (EN-US) | iPhone 17 Pro Max & iPad Pro 13" | **PASS** | `Add Subscription` sheet on `Smart Scan` tab, emerald `100% On-Device Vision OCR · Never Uploaded` privacy pill, `Choose Screenshot or Receipt` CTA, bulk import guide & sample import preview button. |
| `03_calendar` (EN-US) | iPhone 17 Pro Max & iPad Pro 13" | **PASS** | `December 2026`, `Total due $89.47`, `Remaining $89.47`, `Trials 2`, highlighted trial deadline days (`10`, `11`) with urgency dots, and chronological `Renewals & Trial Deadlines (7)` list. |
| `04_cancel` (EN-US) | iPhone 17 Pro Max & iPad Pro 13" | **PASS** | `Perplexity Pro` (`Potential savings: $240.00/yr`), honest non-auto-cancel trust banner, `Where are you billed?` channel chips, `Open Apple Subscriptions`, 3-step `Quick Checklist`, emerald `I've Canceled It — Mark Canceled`, and `Report broken link`. |
| `05_insights_payonce` (EN-US) | iPhone 17 Pro Max & iPad Pro 13" | **PASS** | `Money Saved So Far $455.28`, Swift Charts `Spend by Category` donut chart (`Monthly $53.72`, 4 category breakdowns), and `Billing Commitment Split` bar. |
| `06_paywall` (EN-US, non-Pro) | iPhone 17 Pro Max | **PASS** | Preselected `Lifetime Pro` (`$14.99 One-time`) with unclipped `Best Value · Pay Once` badge, `Annual Pro` (`$7.99 Per year`), `Free vs. Pro` matrix, `Restore` toolbar button, sticky `Unlock Lifetime Pro · $14.99` CTA, plus `Restore Purchases · Terms of Use · Privacy Policy`. |
| `07_radar_vi` (`-AppleLanguages (vi) -AppleLocale vi_VN`) | iPhone 17 Pro Max | **PASS** | 100% Vietnamese UI (`Chi tiêu hàng tháng`, `≈ 1.350.938 ₫ / tháng`, `Tiết kiệm 11.564.112 ₫/năm` cleanly wrapped with zero clipping, `Radar dùng thử`, `còn 16 giờ`, `Hướng dẫn hủy`, `Lịch`, `Phân tích`, `Cài đặt`). |
| `08_radar_ja` (`-AppleLanguages (ja) -AppleLocale ja_JP`) | iPhone 17 Pro Max | **PASS** | 100% Japanese UI (`レーダー`, `月間支出`, `≈ ¥9,859 / 月`, `年間 ¥69,203節約`, `体験レーダー`, `残り16時間`, `解約ガイド`, `カレンダー`, `分析`, `設定`). Zero clipping or untranslated strings. |

---

## 4. App Store Connect Screenshots Audit (25/25 PNGs)

Verified via `sips -g pixelWidth -g pixelHeight -g hasAlpha -g space` on every file under `AppStoreMetadata/screenshots/`:

| Slot / Folder | File | Dimensions | `hasAlpha` | Color Space | File Size | Status |
|---|---|---:|:---:|:---:|---:|:---:|
| `iphone-6.9-1320x2868` | `01_radar.png` | `1320 × 2868` | `no` | `RGB` | 2,408,601 B | PASS |
| `iphone-6.9-1320x2868` | `02_scanner.png` | `1320 × 2868` | `no` | `RGB` | 2,064,687 B | PASS |
| `iphone-6.9-1320x2868` | `03_calendar.png` | `1320 × 2868` | `no` | `RGB` | 2,298,566 B | PASS |
| `iphone-6.9-1320x2868` | `04_cancel.png` | `1320 × 2868` | `no` | `RGB` | 2,030,208 B | PASS |
| `iphone-6.9-1320x2868` | `05_insights_payonce.png` | `1320 × 2868` | `no` | `RGB` | 2,159,659 B | PASS |
| `iphone-6.9-1290x2796` | `01_radar.png` | `1290 × 2796` | `no` | `RGB` | 2,278,701 B | PASS |
| `iphone-6.9-1290x2796` | `02_scanner.png` | `1290 × 2796` | `no` | `RGB` | 1,969,980 B | PASS |
| `iphone-6.9-1290x2796` | `03_calendar.png` | `1290 × 2796` | `no` | `RGB` | 2,228,370 B | PASS |
| `iphone-6.9-1290x2796` | `04_cancel.png` | `1290 × 2796` | `no` | `RGB` | 1,946,710 B | PASS |
| `iphone-6.9-1290x2796` | `05_insights_payonce.png` | `1290 × 2796` | `no` | `RGB` | 2,074,878 B | PASS |
| `iphone-6.5-1284x2778` | `01_radar.png` | `1284 × 2778` | `no` | `RGB` | 2,343,652 B | PASS |
| `iphone-6.5-1284x2778` | `02_scanner.png` | `1284 × 2778` | `no` | `RGB` | 2,020,904 B | PASS |
| `iphone-6.5-1284x2778` | `03_calendar.png` | `1284 × 2778` | `no` | `RGB` | 2,301,920 B | PASS |
| `iphone-6.5-1284x2778` | `04_cancel.png` | `1284 × 2778` | `no` | `RGB` | 1,979,491 B | PASS |
| `iphone-6.5-1284x2778` | `05_insights_payonce.png` | `1284 × 2778` | `no` | `RGB` | 2,114,424 B | PASS |
| `iphone-5.5-1242x2208` | `01_radar.png` | `1242 × 2208` | `no` | `RGB` | 1,957,172 B | PASS |
| `iphone-5.5-1242x2208` | `02_scanner.png` | `1242 × 2208` | `no` | `RGB` | 1,735,334 B | PASS |
| `iphone-5.5-1242x2208` | `03_calendar.png` | `1242 × 2208` | `no` | `RGB` | 1,925,722 B | PASS |
| `iphone-5.5-1242x2208` | `04_cancel.png` | `1242 × 2208` | `no` | `RGB` | 1,702,682 B | PASS |
| `iphone-5.5-1242x2208` | `05_insights_payonce.png` | `1242 × 2208` | `no` | `RGB` | 1,771,660 B | PASS |
| `ipad-13-2064x2752` | `01_radar.png` | `2064 × 2752` | `no` | `RGB` | 3,594,393 B | PASS |
| `ipad-13-2064x2752` | `02_scanner.png` | `2064 × 2752` | `no` | `RGB` | 3,763,620 B | PASS |
| `ipad-13-2064x2752` | `03_calendar.png` | `2064 × 2752` | `no` | `RGB` | 3,399,352 B | PASS |
| `ipad-13-2064x2752` | `04_cancel.png` | `2064 × 2752` | `no` | `RGB` | 3,699,299 B | PASS |
| `ipad-13-2064x2752` | `05_insights_payonce.png` | `2064 × 2752` | `no` | `RGB` | 3,074,803 B | PASS |

---

## 5. App Icon, Localization & App Store Guideline Compliance Audit

### 5.1 App Icons
- `App/Resources/Assets.xcassets/AppIcon.appiconset/Contents.json`: Universal `1024×1024` iOS icon configured for **Light**, **Dark**, and **Tinted** appearances.
- All 3 iconset PNGs (`AppIcon-Light-1024.png`, `AppIcon-Dark-1024.png`, `AppIcon-Tinted-1024.png`), `AppStoreMetadata/AppIcon-Marketing-1024.png`, and all 13 downsampled sizes in `AppStoreMetadata/app-icon-sizes/` (`20×20` through `1024×1024`) verified exact pixels, `hasAlpha: no`, `space: RGB`, visually crisp Ensō Countdown Radar Ring with zero text.

### 5.2 Localization & Metadata
- `xcrun xcstringstool compile` PASSED cleanly on both `App/Resources/Localizable.xcstrings` (**406 keys × 23 locales**, 0 missing) and `App/Resources/InfoPlist.xcstrings` (**2 keys × 23 locales**, 0 missing), emitting all 23 `.lproj` directories.
- `AppStoreMetadata/metadata/`: **24 locales** (`cs`, `da`, `de-DE`, `en-GB`, `en-US`, `es-ES`, `es-MX`, `fi`, `fr-FR`, `id`, `it`, `ja`, `ko`, `nl-NL`, `no`, `pl`, `pt-BR`, `pt-PT`, `sv`, `th`, `tr`, `vi`, `zh-Hans`, `zh-Hant`) × 6 files = **144 files**, **0 limit violations** (`name <= 30`, `subtitle <= 30`, `keywords <= 100`, `promotional_text <= 170`, `description <= 4000`, `release_notes <= 4000`).

### 5.3 App Review Guidelines & Security Checklist
- **Guideline 5.2.1 (Third-Party IP):** Zero copyrighted third-party logo PNGs anywhere in the repo (`find` audit returned 0 non-icon/non-screenshot PNGs). All service avatars render procedurally via `ServiceBrandAvatar` (squircle + brand hex + SF Symbol / monogram).
- **Guideline 3.1.1 / 3.1.2 (IAP & Paywall):**
  - RevenueCat SPM `5.107.0` linked cleanly to `SubscriptionTracker`.
  - Placeholder guard (`AppConstants.isPlaceholderRevenueCatKey`) prevents calling `Purchases.configure(withAPIKey:)` with `appl_REPLACE_WITH_REVENUECAT_PUBLIC_KEY` and safely runs Local StoreKit 2 + deterministic mock fallback packages (`$14.99` Lifetime / `$7.99` Annual).
  - `PaywallView` includes Restore Purchases (top bar + footer), Apple Standard EULA (`SFSafariViewController`), bundled in-app `PrivacyPolicySheetView` (zero 404 risk), clear localized price, and explicit auto-renewal disclosure when Annual is selected.
- **Privacy & Trust:** Zero bank/Plaid linking, zero accounts/login, 100% on-device `Vision` OCR, CSV export available on Free tier, Delete All Data available in Settings, `ITSAppUsesNonExemptEncryption = false`.
- **Workspace Cleanliness:** `.gitignore` present; zero `.build/` or `DerivedData/` directories inside `subscription-tracker-ios/`.

---

## 6. Pre-Submission Operator Checklist (Before Clicking "Submit for Review")

- [ ] Replace `appl_REPLACE_WITH_REVENUECAT_PUBLIC_KEY` with your production RevenueCat public iOS key via the `REVENUECAT_API_KEY` Xcode build setting.
- [ ] Host `AppStoreMetadata/PRIVACY_POLICY.md` at a live HTTPS URL (e.g. GitHub Pages) and update `AppConstants.privacyPolicyURL` + App Store Connect Privacy Policy URL field.
- [ ] Create `pro_lifetime_v1` ($14.99 Non-Consumable, Family Sharing ON) and `pro_annual_v1` ($7.99/yr Auto-Renewable, Subscription Group `Pro`) in App Store Connect and map both in RevenueCat (`pro` entitlement, `default` offering).
- [ ] Configure App Privacy nutrition label in App Store Connect: **Purchases → Purchase History** (App Functionality, Not Linked to User, Not Tracking); all other categories Data Not Collected.
- [ ] Exclude China mainland storefront in App Store Connect pricing/availability at v1.0 launch (ICP requirement) while keeping `zh-Hans` enabled for SG/MY/US.
- [ ] Reserve `Kanso: Subscription Tracker` in App Store Connect & run final trademark knockout check.
