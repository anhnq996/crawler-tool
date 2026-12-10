# 03 — Final Execution Plan & Locked Architecture Blueprint

**App:** **Kanso** (`Kanso: Subscription Tracker`)  
**Synthesized by:** `devil-advocate` (App Store Gatekeeper & Plan Synthesizer)  
**Agreed by:** `product-strategist`, `ux-architect`, `devil-advocate` (Phase 1 debate concluded)  
**Target Platform:** iOS 17.0+ · Xcode 26.3 (`17C529`) · Swift 5 Language Mode (`SWIFT_VERSION = 5.0`) on Swift 6.2.4 compiler  
**Project Root:** `/Users/quocanhngo/Documents/Project/CrawlerApp/crawler-tool/subscription-tracker-ios/`

> **Authoritative Contract:** This document overrides any earlier conflicts between `01-product-strategy.md` and `02-ux-and-architecture.md`. Every Phase 2 worker (`ios-core`, `ios-ui`, `l10n-specialist`, `asset-designer`, `ios-verifier`) MUST follow the locked IDs, Swift interfaces, directory layout, and non-overlapping file ownership matrix below.

---

## 1. Locked Product, Brand & Monetization Decisions

### 1.1 Brand Identity & Identifiers
| Decision | Locked Value | Notes |
|---|---|---|
| **App Display Name** | `Kanso` | 2 syllables, globally pronounceable, distinct from `Sub*` crowd |
| **App Store Title (EN-US)** | `Kanso: Subscription Tracker` | 27/30 chars; zero "auto-cancel" claims |
| **App Store Subtitle (EN-US)** | `AI Scan, Trial & Bill Reminder` | 30/30 chars; captures `subscription tracker ai` ASO gap |
| **App Icon Concept** | **Ensō Countdown Radar Ring** | Minimalist open ensō brush/radar ring + emerald pulse dot; Light, Dark, and Tinted `1024×1024` variants; zero text |
| **Main App Bundle ID** | `com.helpfulbench.subtracker` | Brand-agnostic (rename never breaks code/IAP) |
| **Widget Extension Bundle ID** | `com.helpfulbench.subtracker.widgets` | Embedded in Main App (`PlugIns`, `SKIP_INSTALL = YES`) |
| **Unit Test Bundle ID** | `com.helpfulbench.subtracker.tests` | Hosted by Main App (`TEST_HOST`) |
| **App Group ID** | `group.com.helpfulbench.subtracker` | Shared `WidgetSnapshot` JSON + safe `UserDefaults.standard` fallback |
| **iCloud Container (v1.1 Ready)** | `iCloud.com.helpfulbench.subtracker` | Schema is CloudKit-ready from Day 1; sync toggle OFF in v1.0 |
| **URL Scheme** | `kanso://` | Deep links from Widgets & Notifications (`kanso://item/<uuid>`, `kanso://cancel/<uuid>`, `kanso://paywall`, `kanso://add`) |

### 1.2 RevenueCat & StoreKit 2 Configuration
| Setting | Locked Value | Notes |
|---|---|---|
| **SPM Package URL** | `https://github.com/RevenueCat/purchases-ios-spm.git` | `upToNextMajorVersion: "5.0.0"`, product `RevenueCat` linked to `SubscriptionTracker` target |
| **Placeholder API Key Sentinel** | `appl_REPLACE_WITH_REVENUECAT_PUBLIC_KEY` | Overridable via `REVENUECAT_API_KEY` Info.plist/xcconfig build setting |
| **Placeholder Guard Predicate** | `key.isEmpty \|\| key.contains("REPLACE") \|\| key.contains("PLACEHOLDER")` | When `true`, **MUST NOT** call `Purchases.configure(withAPIKey:)` — runs in Local StoreKit / Mock Mode |
| **Entitlement ID** | `pro` | Single entitlement unlocking all Pro features |
| **Offering ID** | `default` | Current offering |
| **Hero Product (`$rc_lifetime`)** | `pro_lifetime_v1` | **Non-Consumable**, US **$14.99** (preselected on Paywall, Family Sharing ON) |
| **Anchor Product (`$rc_annual`)** | `pro_annual_v1` | **Auto-Renewable (1 yr)**, US **$10.00/yr**, Subscription Group `Pro`, **no free trial** |
| **Local StoreKit File** | `App/Configuration.storekit` | Attached to `SubscriptionTracker.xcscheme` with `pro_lifetime_v1` & `pro_annual_v1` |
| **Simulator Fallback Rule** | Mandatory deterministic mock packages | If `StoreKit.Product.products(for:)` returns `[]` (e.g. under `xcrun simctl launch` outside Xcode debug launcher), `RevenueCatManager` MUST populate deterministic localized mock `PaywallPackage` values (`$14.99` / `$10.00`) so Paywall never crashes, spins endlessly, or renders empty |

### 1.3 Free vs Pro Tier Matrix (Locked)
| Feature | Free | Pro |
|---|:-:|:-:|
| **Active items** (subscriptions + free trials) | **5** | **Unlimited** |
| **Canceled / archived items** | Unlimited | Unlimited |
| **Deadline-Aware Trial Radar** (`trialEnd - 24h` for App Store/Google Play; 3d / 24h / 2h alerts) | Included | Included |
| **Subscription Renewal Reminders** | 1 reminder per item | Up to 5 custom stages & custom time |
| **60+ Global & Regional Service Catalog** | Included | Included |
| **Honest 1-Tap Cancel Guides** (`billedVia`-first routing + steps + broken link report) | Included | Included |
| **Multi-Currency (30+ currencies, zero-decimal accurate, manual FX override)** | Included | Included |
| **Calendar Tab & "Saved So Far" Counter** | Included | Included |
| **PDF, Excel (`.xlsx`) & CSV Export** | **Included (Trust Builder)** | Included |
| **Smart Scan (On-Device Vision OCR: single receipt + Apple Subscriptions bulk import)** | **1 complimentary scan** | **Unlimited** |
| **Home Screen & Lock Screen Widgets** | Tasteful locked preview + deep link | **Full Live Widgets** |
| **Insights Tab (Swift Charts donut, billing cycle split, 12-month projection)** | Blurred preview + Upgrade CTA | **Full Insights** |
| **JSON Full Backup & Restore Import** | — | **Included** |
| **Delete All Data (Settings)** | Included | Included |

### 1.4 Scope Cuts & Merged Differentiators (v1.0 Discipline)
- **Merged Differentiators (IN v1.0):**
  1. **Deadline-Aware Trial Math:** When `billingPlatform` is `.appleAppStore` or `.googlePlay`, `cancelDeadline = trialEndDate - 24h` (clearly explained inline in UI); reminders fire at `3d`, `24h`, `2h` before `cancelDeadline`. Expired trials auto-convert to `.active` with a visible *"Trial converted"* badge.
  2. **Honest `billedVia`-First Cancel Routing:** Cancel Guide asks/confirms billing channel first (`App Store` → `https://apps.apple.com/account/subscriptions`, `Google Play` → `https://play.google.com/store/account/subscriptions`, `Direct Web` → verified catalog URL in `SFSafariViewController`, `Carrier/Other` → steps + safe web help search) + `"Mark as Canceled"` savings celebration + `"Report broken link"` `mailto:`.
  3. **Smart Scan Bulk Import:** On-device `Vision` OCR + `ReceiptParser.parse(lines:) -> [ParsedSubscriptionCandidate]` supports both single receipts (1 match → prefilled `SubscriptionFormView`) and multi-row screenshots of iOS *Settings → Apple Account → Subscriptions* (2+ matches → multi-select import confirmation sheet, auto-setting `billedVia = .appleAppStore`).
  4. **Rolling 60-Notification Budget + Keep-Alive Slot:** Strictly respects iOS's 64 pending local notification limit by scheduling the nearest **59** triggers (prioritizing urgent trials) and, if `totalCandidates > 59`, placing an `"Open Kanso to keep your reminders active"` reminder in slot #60. Rescheduled on launch, foreground (`scenePhase == .active`), and every SwiftData mutation.
  5. **CloudKit-Ready SwiftData Schema:** Zero `@Attribute(.unique)`, all stored fields defaulted/optional, plus `amountDecimalString` for exact `Decimal` precision across USD `$9.99` and VND `2.990.000 ₫`.
- **Explicit v1.0 Scope Cuts (OUT — deferred to v1.1+):**
  - Live ECB XML network fetch (use bundled `rates.json` snapshot of 32 currencies + manual per-currency FX override in Settings; totals display `"≈ … · rates as of Dec 2026"`).
  - `.timeSensitive` notification entitlement (use standard `.active` notifications; zero signing friction).
  - `BGAppRefreshTask` / `UIBackgroundModes` (covered by rolling budget + slot #60 keep-alive reminder).
  - Custom Categories CRUD (ship **10** rich localized built-in categories).
  - Bank/Plaid linking (never), accounts/login (never), iCloud sync toggle (v1.1), Foundation Models (v1.1), Apple Watch (v1.1).

### 1.5 Exact 23 App Locales (+ `es-MX` ASC Metadata Slot)
Xcode `known_regions` and `Localizable.xcstrings` / `InfoPlist.xcstrings` MUST contain all **23** locales (plus `Base`):
1. `en` (US base — ASC `en-US`)
2. `en-GB`
3. `vi`
4. `ja`
5. `ko`
6. `de` (ASC `de-DE`)
7. `fr` (ASC `fr-FR`)
8. `es` (ASC `es-ES`, plus `es-MX` metadata directory for US cross-indexing)
9. `it`
10. `pt-BR`
11. `pt-PT`
12. `nl` (ASC `nl-NL`)
13. `pl`
14. `sv`
15. `da`
16. `nb` (Xcode `nb` → ASC metadata `no`)
17. `fi`
18. `cs`
19. `tr`
20. `zh-Hans` *(Note: exclude CN mainland storefront at launch due to ICP; retain for SG/MY/US)*
21. `zh-Hant`
22. `th`
23. `id`

### 1.6 Exact 10 Built-In Categories (`ServiceCategory`)
`streaming`, `music`, `aiProductivity`, `cloudStorage`, `gaming`, `newsReading`, `healthFitness`, `education`, `utilitiesTelecom`, `other`.

---

## 2. Locked Visual Design System Tokens

### 2.1 Adaptive Color Palette (`ThemeColors.swift`)
| Token | Light Hex | Dark Hex | Usage |
|---|---|---|---|
| `bgPrimary` | `#F6F8FB` | `#0B0E14` | Root canvas background |
| `bgElevated` | `#FFFFFF` | `#151922` | Cards, list containers, sheets |
| `bgSubtle` | `#ECEFF5` | `#1E2430` | Search bar, inactive chips |
| `hairlineBorder` | `#0F172A` @ 7% | `#FFFFFF` @ 10% | `1pt` subtle card stroke |
| `textPrimary` | `#0F172A` | `#F8FAFC` | Primary titles & hero amounts |
| `textSecondary` | `#475569` | `#94A3B8` | Subtitles, cycle metadata |
| `textTertiary` | `#64748B` | `#64748B` | Footnotes, FX timestamp, disclaimers |
| `brandPrimary` | `#1D4ED8` | `#60A5FA` | Primary CTAs, active tabs, selected day |
| `brandTint` | `#EFF6FF` | `#1E3A8A` @ 30% | Selected chip surface, Pro card tint |
| `urgencyCritical` | `#DC2626` | `#F87171` | Deadline `<= 24h` ("Ends in 6h") |
| `urgencyCriticalBg` | `#FEF2F2` | `#7F1D1D` @ 30% | Critical pill & urgent trial banner |
| `urgencyWarning` | `#D97706` | `#FBBF24` | Deadline `1–3 days` |
| `urgencyWarningBg` | `#FFFBEB` | `#78350F` @ 28% | Warning pill fill |
| `urgencyUpcoming` | `#0284C7` | `#38BDF8` | Renewal `4–7 days` |
| `urgencySafe` | `#059669` | `#34D399` | Money Saved, safe (`>7d`), canceled ROI |
| `urgencySafeBg` | `#ECFDF5` | `#064E3B` @ 30% | Savings badge fill |
| `proGold` | `#B45309` | `#F59E0B` | Pay-Once Lifetime Pro badge accent |

### 2.2 Typography, Truncation & Asset Rules
- **Numeric precision:** `.monospacedDigit()` on EVERY price, countdown, and metric. Hero spend uses `.system(size: 38, weight: .bold, design: .rounded)` + `.minimumScaleFactor(0.60)`.
- **Long-string safety (+35% German/Finnish/French/Vietnamese/Polish budget):** Never hard-clip CTA buttons or row labels; use `ViewThatFits`, `layoutPriority(1)` on prices, `lineLimit(2)` + `minimumScaleFactor(0.8)` on buttons/titles, and zero string concatenation (always `String(localized:)` with placeholders).
- **Zero-decimal currencies:** Input & storage 0 digits for `JPY`, `KRW`, `VND`, `CLP`, `ISK`; display 0 fraction digits for `JPY`, `KRW`, `VND`, `CLP`, `ISK`, `HUF`, `TWD`, `IDR`.
- **Guideline 5.2.1 Brand Avatar Rule:** `ServiceBrandAvatar` renders a rounded squircle (`cornerRadius: 12`, `.continuous`) with brand hex background + SF Symbol or 1–2 letter monogram. **Zero copyrighted third-party PNG logos** anywhere in the app or marketing screenshots.

---

## 3. Locked Swift Interface Contracts (`ios-core` ↔ `ios-ui`)

To guarantee **first-try compilation** when `ios-core` and `ios-ui` work in parallel, both workers MUST adhere to these exact public symbols:

### 3.1 `Shared/` (Compiled into BOTH Main App & Widget Extension)
- **`AppConstants.swift`**:
  - `AppConstants.bundleID = "com.helpfulbench.subtracker"`
  - `AppConstants.widgetBundleID = "com.helpfulbench.subtracker.widgets"`
  - `AppConstants.appGroupID = "group.com.helpfulbench.subtracker"`
  - `AppConstants.urlScheme = "kanso"`
  - `AppConstants.revenueCatPlaceholderKey = "appl_REPLACE_WITH_REVENUECAT_PUBLIC_KEY"`
  - `AppConstants.revenueCatAPIKey: String` (reads `Bundle.main.object(forInfoDictionaryKey: "REVENUECAT_API_KEY")` fallback to placeholder)
  - `AppConstants.proEntitlementID = "pro"`
  - `AppConstants.defaultOfferingID = "default"`
  - `AppConstants.lifetimeProductID = "pro_lifetime_v1"`
  - `AppConstants.annualProductID = "pro_annual_v1"`
  - `AppConstants.freeActiveLimit = 5`
  - `AppConstants.freeSmartScanLimit = 1`
  - `AppConstants.appleSubscriptionsManageURL = URL(string: "https://apps.apple.com/account/subscriptions")!`
  - `AppConstants.googlePlaySubscriptionsManageURL = URL(string: "https://play.google.com/store/account/subscriptions")!`
  - `AppConstants.appleStandardEULAURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!`
  - `AppConstants.privacyPolicyURL = URL(string: "https://helpfulbench.com/apps/kanso/privacy")!` *(Note: Settings & Paywall wire both online HelpfulBench links via `SafariView` and the offline bundled `PrivacyPolicySheetView`)*
  - `AppConstants.supportURL = URL(string: "https://helpfulbench.com/apps/kanso/support")!`
  - `AppConstants.supportEmail = "support@helpfulbench.com"`
- **`CurrencyFormatting.swift`**:
  - `enum CurrencyFormatting`:
    - `static let zeroDecimalInputCurrencies: Set<String> = ["JPY", "KRW", "VND", "CLP", "ISK"]`
    - `static let zeroDecimalDisplayCurrencies: Set<String> = ["JPY", "KRW", "VND", "CLP", "ISK", "HUF", "TWD", "IDR"]`
    - `static func isZeroDecimalDisplay(_ code: String) -> Bool`
    - `static func isZeroDecimalInput(_ code: String) -> Bool`
    - `static func format(_ amount: Decimal, currencyCode: String, locale: Locale = .current) -> String`
    - `static func symbol(for currencyCode: String, locale: Locale = .current) -> String`
- **`WidgetSnapshot.swift`**:
  - `struct WidgetUpcomingItem: Codable, Identifiable, Hashable` (`id: UUID`, `name: String`, `amountFormatted: String`, `brandColorHex: String`, `iconSymbol: String`, `monogram: String`, `isTrial: Bool`, `deadlineDate: Date`, `daysRemaining: Int`, `hoursRemaining: Int`, `urgencyRaw: String`)
  - `struct WidgetSnapshot: Codable, Hashable` (`updatedAt: Date`, `isPro: Bool`, `baseCurrencyCode: String`, `monthlyTotalFormatted: String`, `yearlyTotalFormatted: String`, `activeCount: Int`, `trialCount: Int`, `upcomingItems: [WidgetUpcomingItem]`)
  - `enum WidgetSnapshotStore`: `static func save(_ snapshot: WidgetSnapshot)`, `static func load() -> WidgetSnapshot` (reads/writes App Group `UserDefaults(suiteName: AppConstants.appGroupID)` with fallback to `UserDefaults.standard` when App Group container is unavailable on unsigned Simulator).

### 3.2 `App/Sources/Core/Models/`
- **`BillingEnums.swift`**:
  - `enum BillingCycle: String, CaseIterable, Codable, Identifiable`: `.weekly`, `.monthly`, `.quarterly`, `.semiAnnual`, `.yearly` (with `localizedTitleKey: String`, `monthlyMultiplier: Decimal`, `nextDate(from: Date, calendar: Calendar) -> Date`)
  - `enum SubscriptionStatus: String, CaseIterable, Codable`: `.trial`, `.active`, `.paused`, `.canceled`
  - `enum BillingPlatform: String, CaseIterable, Codable, Identifiable`: `.appleAppStore`, `.googlePlay`, `.directWeb`, `.carrier`, `.other` (with `requires24HourEarlyCancel: Bool`)
  - `enum ServiceCategory: String, CaseIterable, Codable, Identifiable`: `.streaming`, `.music`, `.aiProductivity`, `.cloudStorage`, `.gaming`, `.newsReading`, `.healthFitness`, `.education`, `.utilitiesTelecom`, `.other` (with `sfSymbol: String`, `accentHex: String`, `localizedTitleKey: String`)
  - `enum UrgencyLevel: String, Codable`: `.critical`, `.warning`, `.upcoming`, `.safe`
- **`SubscriptionItem.swift`**:
  - CloudKit-ready `@Model final class SubscriptionItem` (NO `@Attribute(.unique)`, EVERY stored property has a default value):
    - `id: UUID = UUID()`, `name: String = ""`, `templateID: String? = nil`, `categoryRaw: String = ServiceCategory.other.rawValue`, `amountDecimalString: String = "0"`, `currencyCode: String = "USD"`, `billingCycleRaw: String = BillingCycle.monthly.rawValue`, `statusRaw: String = SubscriptionStatus.active.rawValue`, `billingPlatformRaw: String = BillingPlatform.appleAppStore.rawValue`, `startDate: Date = Date()`, `nextRenewalDate: Date = Date()`, `trialEndDate: Date? = nil`, `trialConvertedAt: Date? = nil`, `canceledAt: Date? = nil`, `savedAnnualAmountDecimalString: String? = nil`, `reminderOffsetsMinutes: [Int] = [4320, 1440, 120]`, `iconSymbol: String = "creditcard.fill"`, `brandColorHex: String = "#1D4ED8"`, `cancelURLString: String? = nil`, `paymentMethodLabel: String = ""`, `notes: String = ""`, `createdAt: Date = Date()`, `updatedAt: Date = Date()`
    - Computed helpers: `var amount: Decimal { get set }`, `var billingCycle: BillingCycle { get set }`, `var status: SubscriptionStatus { get set }`, `var billingPlatform: BillingPlatform { get set }`, `var category: ServiceCategory { get set }`, `var cancelDeadlineDate: Date` (if `.trial` and `trialEndDate != nil`: subtracts 24h when `billingPlatform.requires24HourEarlyCancel` else `trialEndDate`; otherwise `nextRenewalDate`), `var effectiveNextDate: Date`, `var monthlyNormalizedAmount: Decimal`, `var yearlyNormalizedAmount: Decimal`, `var savedAnnualAmount: Decimal`, `var monogram: String`, `func urgencyLevel(relativeTo now: Date = .now) -> UrgencyLevel`, `func daysUntilDeadline(relativeTo now: Date = .now) -> Int`, `func hoursUntilDeadline(relativeTo now: Date = .now) -> Int`, `func markAsCanceled(at date: Date = .now)`, `@discardableResult func advanceOrConvertIfNeeded(referenceDate: Date = .now) -> Bool`.
- **`ServiceTemplate.swift`** & **`ServiceCatalog.swift`**:
  - `struct ServiceTemplate: Identifiable, Hashable, Codable`: `id`, `name`, `aliases: [String]`, `category: ServiceCategory`, `regions: [String]`, `defaultCycle: BillingCycle`, `defaultPlatform: BillingPlatform`, `defaultCurrency: String?`, `manageURLString: String?`, `cancelStepKeys: [String]`, `iconSymbol: String`, `brandColorHex: String`, `lastVerified: String`
  - `enum ServiceCatalog`: `static let all: [ServiceTemplate]` (60+ global + US/UK/EU/JP/KR/VN/TW/TH/ID templates), `static func sortedForCurrentRegion(_ locale: Locale = .current) -> [ServiceTemplate]`, `static func search(_ query: String, locale: Locale = .current) -> [ServiceTemplate]`, `static func template(byID id: String?) -> ServiceTemplate?`.

### 3.3 `App/Sources/Core/Services/` & `State/`
- **`CurrencyConverter.swift`**:
  - `struct CurrencyInfo: Identifiable, Hashable` (`code`, `name`, `symbol`, `isZeroDecimal`)
  - `final class CurrencyConverter`: `static let shared`, `static let ratesAsOfDateString = "2026-12-09"`, `static let supportedCurrencies: [CurrencyInfo]` (32 currencies), `func convert(_ amount: Decimal, from: String, to: String, overrides: [String: Decimal] = [:]) -> Decimal`, `func rate(from: String, to: String, overrides: [String: Decimal] = [:]) -> Decimal`, `func hasConversion(items: [SubscriptionItem], baseCurrency: String) -> Bool`.
- **`NotificationScheduler.swift`**:
  - `protocol NotificationCenterClient` (mockable in tests), `final class NotificationScheduler`: `static let maxScheduledNotifications = 60`, `func requestAuthorization() async -> Bool`, `func authorizationStatus() async -> UNAuthorizationStatus`, `func rescheduleAll(for items: [SubscriptionItem], deliveryHour: Int, deliveryMinute: Int, isPro: Bool, referenceDate: Date = .now) async -> Int`, `func scheduleTestNotification() async throws`, `func cancelAllNotifications() async`.
- **`ReceiptOCRService.swift`** & **`ReceiptParser.swift`**:
  - `struct ParsedSubscriptionCandidate: Identifiable, Hashable`: `id: UUID`, `merchantName: String`, `matchedTemplateID: String?`, `amount: Decimal?`, `currencyCode: String`, `billingCycle: BillingCycle`, `detectedDate: Date?`, `isTrial: Bool`, `billingPlatform: BillingPlatform`, `confidence: Double`, `rawExcerpt: String`
  - `struct ReceiptParser`: `static func parse(lines: [String], defaultCurrency: String = "USD", referenceDate: Date = .now) -> [ParsedSubscriptionCandidate]` (supports single receipt AND multi-row Apple Subscriptions screenshot bulk import!).
  - `final class ReceiptOCRService`: `func recognizeLines(from image: CGImage, preferredLanguages: [String] = []) async throws -> [String]`.
- **`RevenueCatManager.swift`**:
  - `struct PaywallPackage: Identifiable, Hashable`: `id: String`, `productID: String`, `isLifetime: Bool`, `localizedTitle: String`, `localizedPriceString: String`, `localizedSubtitle: String`, `badgeText: String?`
  - `@MainActor @Observable final class RevenueCatManager`: `static let shared`, `var isPro: Bool`, `var isPlaceholderMode: Bool`, `var isLoading: Bool`, `var errorMessage: String?`, `var packages: [PaywallPackage]`, `var freeSmartScansUsed: Int`, `var canUseSmartScan: Bool`, `func configureIfNeeded()`, `func loadOfferings() async`, `func purchase(_ package: PaywallPackage) async -> Bool`, `func restorePurchases() async -> Bool`, `func canAddActiveSubscription(currentActiveCount: Int) -> Bool`, `func recordSmartScanUsage()`, `func applyUITestProOverride(_ enabled: Bool)`.
- **`ExportService.swift`**:
  - `enum ExportService`: `static func makeCSVString(items: [SubscriptionItem], baseCurrency: String, overrides: [String: Decimal] = [:]) -> String`, `static func writeCSVFile(...) throws -> URL`, `static func makeJSONData(items: [SubscriptionItem], baseCurrency: String) throws -> Data`, `static func writeJSONFile(...) throws -> URL`, `static func decodeJSONBackup(_ data: Data) throws -> [SubscriptionBackupDTO]`.
- **`DemoDataSeeder.swift`**:
  - `enum DemoDataSeeder`: `static func seedIfNeeded(into context: ModelContext, locale: Locale = .current, forceReset: Bool = false)` (creates realistic regional subscriptions + 1 critical expiring trial `<18h` + 1 warning trial `2d` + 2 canceled items with real savings so Radar, Calendar, Insights, and Cancel Guide look stunning in screenshots and optional demo mode).
- **`AppPreferences.swift`**:
  - `@MainActor @Observable final class AppPreferences`: `baseCurrencyCode: String`, `hasCompletedOnboarding: Bool`, `hasRequestedNotifications: Bool`, `defaultTrialReminderMinutes: [Int]`, `defaultSubReminderMinutes: [Int]`, `reminderHour: Int`, `reminderMinute: Int`, `manualFXOverrides: [String: Decimal]` (persisted in `UserDefaults`), `func setManualFXOverride(currencyCode: String, ratePerUSD: Decimal?)`, `func resetAll()`.

### 3.4 Launch Arguments Contract (Screenshots & UI Verification)
`SubscriptionTrackerApp.swift` MUST support:
- `-uitest-skip-onboarding` → skips onboarding directly to `MainTabView`
- `-uitest-demo-data` → seeds clean deterministic showcase data via `DemoDataSeeder.seedIfNeeded(forceReset: true)`
- `-uitest-pro` → unlocks Pro via `RevenueCatManager.shared.applyUITestProOverride(true)`
- `-uitest-screen <radar|scanner|calendar|cancel|insights|paywall|settings>` → opens the exact screen/sheet cleanly for automated `xcrun simctl io booted screenshot` captures!

---

## 4. Exact Directory Layout & Non-Overlapping 5-Worker Ownership Matrix

**Zero-conflict rule:** No two workers may edit the same file. `SubscriptionTracker.xcodeproj` is **generated** by `scripts/generate_project.rb` (Ruby `xcodeproj` gem `1.27.0`), never hand-edited.

| Worker | Exclusively Owned Paths | Must NOT Touch |
|---|---|---|
| **`ios-core`** | `scripts/generate_project.rb`<br>`SubscriptionTracker.xcodeproj/` (generated)<br>`Shared/*.swift`<br>`App/Info.plist`<br>`App/SubscriptionTracker.entitlements`<br>`App/Configuration.storekit`<br>`App/Sources/Core/**`<br>`WidgetExtension/Info.plist`<br>`WidgetExtension/WidgetExtension.entitlements`<br>`Tests/**` | `App/Sources/UI/**`<br>`WidgetExtension/Sources/**`<br>`App/Resources/Localizable.xcstrings`<br>`App/Resources/InfoPlist.xcstrings`<br>`App/Resources/Assets.xcassets/**`<br>`AppStoreMetadata/**` |
| **`ios-ui`** | `App/Sources/UI/**` (`SubscriptionTrackerApp.swift`, `DesignSystem/**`, `Screens/**`, including `PrivacyPolicySheetView.swift`)<br>`WidgetExtension/Sources/**` | `Shared/**`<br>`App/Sources/Core/**`<br>`Tests/**`<br>`App/Resources/**`<br>`scripts/generate_project.rb` |
| **`l10n-specialist`** | `App/Resources/Localizable.xcstrings` (all 23 locales)<br>`App/Resources/InfoPlist.xcstrings` (all 23 locales)<br>`AppStoreMetadata/metadata/**` (all 23 locales + `es-MX`)<br>`AppStoreMetadata/PRIVACY_POLICY.md` (hostable privacy text matching in-app sheet) | All `.swift` files<br>`Assets.xcassets/**`<br>`AppStoreMetadata/screenshots/**`<br>`scripts/**` |
| **`asset-designer`** | `App/Resources/Assets.xcassets/Contents.json`<br>`App/Resources/Assets.xcassets/AccentColor.colorset/**`<br>`App/Resources/Assets.xcassets/AppIcon.appiconset/**` (Light/Dark/Tinted `1024×1024` + `Contents.json`)<br>`scripts/generate_assets.swift`<br>`scripts/capture_screenshots.sh`<br>`AppStoreMetadata/AppIcon-Marketing-1024.png`<br>`AppStoreMetadata/screenshots/**` | `App/Sources/**`<br>`Shared/**`<br>`WidgetExtension/**`<br>`Tests/**`<br>`Localizable.xcstrings`<br>`InfoPlist.xcstrings`<br>`AppStoreMetadata/metadata/**` |
| **`ios-verifier`** | Verification & audit only: runs `ruby scripts/generate_project.rb`, `xcodebuild test`, Simulator boot/launch, `scripts/capture_screenshots.sh`, JSON/xcstrings/asset/link audits; writes `docs/04-verification-report.md`. Reports any defects back to the owning worker instead of editing their files directly. | Owns only `docs/04-verification-report.md` |

### 4.1 `scripts/generate_project.rb` Mandatory Requirements (for `ios-core`)
1. Uses Ruby `xcodeproj` gem (`1.27.0`).
2. Creates 3 targets: `SubscriptionTracker` (iOS App, deployment target `17.0`), `SubscriptionTrackerWidget` (Widget Extension, `17.0`, `SKIP_INSTALL = YES`, embedded via `Embed Foundation Extensions` `dst_subfolder_spec = 13`), `SubscriptionTrackerTests` (`TEST_HOST` = `SubscriptionTracker`).
3. Sets **`SWIFT_VERSION = 5.0`** across all targets (prevents Swift 6 Sendable breaks while compiling cleanly under Xcode 26.3's Swift 6.2.4 toolchain).
4. Sets `project.root_object.known_regions` to all **23 locales + `Base`** and `LOCALIZATION_PREFERS_STRING_CATALOGS = YES`, adding `Localizable.xcstrings` and `InfoPlist.xcstrings` to Main App resources (if present on disk).
5. Adds `XCRemoteSwiftPackageReference` (`https://github.com/RevenueCat/purchases-ios-spm.git`, `upToNextMajorVersion: "5.0.0"`), attaches `XCSwiftPackageProductDependency` (`RevenueCat`) to `SubscriptionTracker`, **AND** inserts a `PBXBuildFile` referencing that product dependency into `frameworks_build_phase`.
6. Generates shared scheme `SubscriptionTracker.xcscheme` with `StoreKitConfigurationFileReference` → `App/Configuration.storekit`, and includes `SubscriptionTrackerTests` in TestAction.
7. Scans `Shared/`, `App/Sources/`, `App/Resources/`, `WidgetExtension/Sources/`, `Tests/` dynamically via `Dir.glob` so re-running `ruby scripts/generate_project.rb` after `ios-ui`, `l10n-specialist`, and `asset-designer` finish picks up EVERY file in <1 second!

### 4.2 Marketing Asset & Screenshot Requirements (for `asset-designer`)
- **App Icon (`AppIcon.appiconset`):** Universal `1024×1024` sRGB PNGs (no alpha on Light; Dark & Tinted appearances in `Contents.json`) + `AppStoreMetadata/AppIcon-Marketing-1024.png` + downsampled `29×29`, `60×60`, `120×120` legibility check icons.
- **5 App Store Connect Screenshot Sizes (Portrait PNG, exact pixels):**
  1. iPhone 6.9" Primary: `1320 × 2868`
  2. iPhone 6.9" Alternate / 6.7": `1290 × 2796`
  3. iPhone 6.5": `1284 × 2778`
  4. iPhone 5.5": `1242 × 2208`
  5. iPad Pro 13": `2064 × 2752`
- **5 Locked Storyboard Frames (per size):**
  1. `01_radar` — *"Never pay for a forgotten trial again"* (Radar Overview + Urgent Trial Banner)
  2. `02_scanner` — *"Import all your subscriptions in seconds"* (Smart Scan OCR + Bulk Import)
  3. `03_calendar` — *"See every upcoming renewal at a glance"* (Visual Billing Calendar)
  4. `04_cancel` — *"Honest cancel guides. The right link, every time."* (Cancel Guide Sheet + Savings)
  5. `05_insights_payonce` — *"Every currency. One clear total. Pay once."* (Multi-Currency Insights + Lifetime Pro)

---

## 5. Phase 2 Execution Sequence & Verification Gates

1. **Wave 1 (Parallel):**
   - `ios-core` builds `Shared/`, `App/Sources/Core/`, `Tests/`, `Info.plist`, entitlements, `Configuration.storekit`, and `scripts/generate_project.rb`.
   - `ios-ui` builds `App/Sources/UI/` and `WidgetExtension/Sources/` against the locked Section 3 Swift contracts.
   - `l10n-specialist` builds `Localizable.xcstrings`, `InfoPlist.xcstrings` (all 23 locales), `AppStoreMetadata/metadata/` (all 23 + `es-MX`), and `AppStoreMetadata/PRIVACY_POLICY.md`.
   - `asset-designer` builds `Assets.xcassets/` (Light/Dark/Tinted AppIcon + AccentColor), `AppIcon-Marketing-1024.png`, `scripts/generate_assets.swift`, and `scripts/capture_screenshots.sh`.
2. **Wave 2 (`ios-verifier`):**
   - Runs `ruby scripts/generate_project.rb` to assemble all worker files into `SubscriptionTracker.xcodeproj`.
   - Runs `xcodebuild test -project SubscriptionTracker.xcodeproj -scheme SubscriptionTracker -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.3' CODE_SIGNING_ALLOWED=NO` (100% build + unit test pass, including Widget Extension).
   - Boots Simulators (`iPhone 17 Pro Max` & `iPad Pro 13-inch (M5)`), installs built `.app`, executes `scripts/capture_screenshots.sh` to capture real live SwiftUI renders and composite all 5 frames × 5 required App Store Connect sizes (25 PNGs verified by `sips -g pixelWidth -g pixelHeight`).
   - Audits `Localizable.xcstrings` & `InfoPlist.xcstrings` JSON validity + 23-locale coverage + zero broken placeholders, verifies AppIcon dimensions/no-alpha Light icon, verifies zero third-party logo files, verifies RevenueCat placeholder guard & Paywall compliance (Restore, Terms, Privacy, localized price, Annual auto-renew terms).
   - Writes `docs/04-verification-report.md`.

### 5.1 Pre-Submission Operator Checklist (Before Clicking "Submit for Review")
- [ ] Replace `appl_REPLACE_WITH_REVENUECAT_PUBLIC_KEY` with production RevenueCat public iOS key via Xcode build setting (`REVENUECAT_API_KEY`).
- [ ] Host `AppStoreMetadata/PRIVACY_POLICY.md` at a live HTTPS URL (e.g., GitHub Pages) and update `AppConstants.privacyPolicyURL` + App Store Connect Privacy Policy URL field.
- [ ] Create `pro_lifetime_v1` ($14.99 Non-Consumable, Family Sharing ON) and `pro_annual_v1` ($10.00/yr Auto-Renewable, Group `Pro`) in App Store Connect and map them in RevenueCat (`pro` entitlement, `default` offering).
- [ ] Configure App Privacy label: **Purchases → Purchase History** (App Functionality, Not Linked, Not Tracking); all other categories Data Not Collected.
- [ ] Exclude China mainland storefront in App Store Connect pricing/availability (ICP requirement) until v1.2.
- [ ] Reserve `Kanso: Subscription Tracker` in App Store Connect & run final trademark knockout check.
