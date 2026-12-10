# UX Design System & Technical Architecture Blueprint

**Role:** Lead SwiftUI Designer & iOS Systems Architect  
**Target Platform:** iOS 17.0+ (SwiftUI, SwiftData, WidgetKit, Vision, Swift Charts, RevenueCat)  
**Verified Toolchain:** macOS · Xcode 26.3 (`17C529`) · Swift 6.2.4 · iOS 26.3 Simulators (`iPhone 17 Pro`, `iPhone 17 Pro Max`, `iPhone 17`, `iPad Pro 13-inch (M5)`) · Ruby `xcodeproj` gem + `swift` + `sips` (`xcodegen` is not installed)

---

## 1. Visual Design System (Calm Fintech Aesthetic)

### 1.1 Design Principles
1. **Calm Clarity Over Financial Anxiety:** Subscriptions and trials are stressful enough. Use cool slate neutrals, generous whitespace (`16pt`–`20pt` card padding, `12pt`–`16pt` vertical rhythm), and crisp typographic hierarchy rather than neon "alarmist" dashboards.
2. **Semantic Urgency:** Reserve saturated warm colors strictly for **actionable urgency** (trials expiring within 72h, renewals due today) and green strictly for **money saved / safe status**.
3. **Tabular Precision:** Every monetary amount, countdown, and date column uses `.monospacedDigit()` so numbers align cleanly across lists, charts, and currency switches.
4. **Native Apple HIG Discipline:** Standard iOS navigation stacks, native sheets (`presentationDetents`), `.ultraThinMaterial` limited to sticky chrome/bars, and Dynamic Type + `accessibilityReduceMotion` support everywhere.

### 1.2 Color Palette (Adaptive Light & Dark Mode)

All semantic tokens live in `DesignSystem/ThemeColors.swift` (using `Color(light:dark:)` or Asset Catalog ColorSets) with WCAG AA+ contrast (`>= 4.5:1` for body text, `>= 3.0:1` for large figures/icons).

| Token Name | Light Mode Hex | Dark Mode Hex | Usage |
|---|---|---|---|
| `bgPrimary` | `#F6F8FB` | `#0B0E14` | Root canvas background |
| `bgElevated` | `#FFFFFF` | `#151922` | Cards, list containers, sheets |
| `bgSubtle` | `#ECEFF5` | `#1E2430` | Search bars, segmented controls, inactive pills |
| `hairlineBorder` | `#0F172A` @ `7%` | `#FFFFFF` @ `10%` | `1pt` subtle card borders (replaces heavy drop shadows) |
| `textPrimary` | `#0F172A` | `#F8FAFC` | Primary titles, hero amounts |
| `textSecondary` | `#475569` | `#94A3B8` | Subtitles, billing cycle labels |
| `textTertiary` | `#64748B` | `#64748B` | Footnotes, timestamps, disclaimers |
| `brandPrimary` | `#1D4ED8` | `#60A5FA` | Primary CTAs, active tabs, selected calendar day |
| `brandTint` | `#EFF6FF` | `#1E3A8A` @ `30%` | Selected pill fills, Pro highlight surface |
| `urgencyCritical` | `#DC2626` | `#F87171` | Trial/renewal `<= 24h` ("Ends in 6h", "Today") |
| `urgencyCriticalBg` | `#FEF2F2` | `#7F1D1D` @ `30%` | Critical pill & urgent banner fill |
| `urgencyWarning` | `#D97706` | `#FBBF24` | Trial/renewal `1–3 days` |
| `urgencyWarningBg` | `#FFFBEB` | `#78350F` @ `28%` | Warning pill fill |
| `urgencyUpcoming` | `#0284C7` | `#38BDF8` | Renewal `4–7 days` |
| `urgencySafe` | `#059669` | `#34D399` | Money Saved counter, safe (>7d), canceled ROI |
| `urgencySafeBg` | `#ECFDF5` | `#064E3B` @ `30%` | Savings badge surface |
| `proGold` | `#B45309` | `#F59E0B` | Lifetime Pro badge accent |

### 1.3 Typography Scale

All numeric displays apply `.monospacedDigit()`. Hero spend figures use `.fontDesign(.rounded)` for an approachable fintech feel while keeping body copy in standard `SF Pro` for optimal legibility across 20+ scripts (Latin, Vietnamese diacritics, CJK).

| Token | Font Spec | Weight | Features | Usage |
|---|---|---|---|---|
| `heroAmount` | `.system(size: 38, weight: .bold, design: .rounded)` | Bold | `.monospacedDigit()`, `minimumScaleFactor(0.65)` | Hero Monthly/Yearly Spend |
| `screenTitle` | `.largeTitle` (`34pt`) | Bold | Dynamic Type | Tab navigation titles |
| `sectionTitle` | `.title3` (`20pt`) | Semibold | Dynamic Type | Section headers ("Urgent Trials", "Upcoming") |
| `cardTitle` | `.headline` (`17pt`) | Semibold | `lineLimit(2)` | Subscription name, sheet title |
| `rowAmount` | `.system(.body, design: .rounded)` | Semibold | `.monospacedDigit()` | List row price |
| `body` | `.body` (`17pt`) | Regular | Dynamic Type | Descriptions, cancel steps |
| `caption` | `.subheadline` (`15pt`) | Medium | Dynamic Type | Cycle, next renewal date |
| `microBadge` | `.caption2` (`11pt`) | Semibold | `.monospacedDigit()`, `lineLimit(1)` | Countdown pill, category tag |

> **Long-String & Zero-Decimal Resilience:** Because German/French/Vietnamese labels can be 30–45% longer than English and VND/JPY/KRW prices can reach 7–8 digits (e.g., `2.990.000 ₫`), every metric row uses `ViewThatFits` or `HStack` with `layoutPriority(1)` on the price and `minimumScaleFactor(0.75)` rather than clipping text with `...`.

### 1.4 Core Component Library

1. **`HeroSpendCard`**:
   - Displays normalized **Monthly Equivalent** or **Annual Projection** (tappable segmented pill with `.contentTransition(.numericText())`).
   - Subtitle row: Base Currency pill (`USD · $`), Active count (`7 active`), Active Trials pill (`2 trials`).
   - Subtle linear gradient sheen (`brandPrimary` @ `6%` opacity) over `bgElevated` with `1pt` `hairlineBorder` and `16pt` continuous corner radius.
2. **`TrialCountdownPill`**:
   - Compact capsule badge driven by `UrgencyLevel` (`critical`, `warning`, `upcoming`, `safe`).
   - Shows clock/flame SF Symbol + localized countdown (`"18h left"`, `"2d left"`, `"Today"`).
   - Gentle opacity pulse on the leading dot for `.critical` when `!accessibilityReduceMotion`.
3. **`ServiceBrandAvatar`**:
   - `44x44pt` (list) / `56x56pt` (detail) rounded squircle (`RoundedRectangle(cornerRadius: 12, style: .continuous)`).
   - Renders a curated brand background color (`brandHex`) with a crisp SF Symbol (`tv.fill`, `music.note`, `sparkles`, `icloud.fill`, etc.) or 2-letter monogram fallback (`"NF"`, `"CC"`). **Zero copyrighted third-party PNG logos** bundled, eliminating App Store trademark/IP review risk.
4. **`RenewalCalendarStrip` & `MonthlyCalendarGrid`**:
   - Horizontal 7-day strip on Overview and full interactive month grid on Calendar Tab.
   - Localized weekday headers (`Calendar.current.veryShortWeekdaySymbols`), color-coded service dots (up to 3 dots + `+N`), and selected-day highlight ring.
5. **`ElevatedCard` & `GlassChromeBar`**:
   - `ElevatedCard`: Reusable container modifier (`.padding(16)`, `bgElevated`, `RoundedRectangle(cornerRadius: 16, style: .continuous)`, `1pt` `hairlineBorder`).
   - `GlassChromeBar`: `.ultraThinMaterial` sticky footer/header bar for Quick Add confirmation and Paywall CTA.
6. **Haptics (`HapticEngine.swift`)**:
   - `.selection`: tab switches, filter chips, calendar day tap.
   - `.impact(.light)` / `.impact(.medium)`: adding a subscription, toggling trial switch, OCR scan complete.
   - `.notification(.success)`: "Mark as Canceled" savings celebration, Pro purchase unlocked.
   - `.notification(.warning)`: hitting free-tier 5-sub cap or deleting an item.
7. **Empty States**:
   - `ContentUnavailableView`-styled bespoke views with SF Symbol illustration, clear explanation, and 1-tap primary action (`"Add First Subscription"`, `"Scan a Receipt"`, `"Clear Search Filter"`).
8. **Spring Transitions**:
   - Standard motion curve: `.spring(response: 0.36, dampingFraction: 0.84)`.
   - Filter chip active indicator via `@Namespace` + `matchedGeometryEffect`.
   - Canceled savings banner uses subtle scale + numeric transition (`contentTransition(.numericText())`).

---

## 2. Complete Screen-by-Screen UX Flow

### 2.1 Navigation Architecture
- **First Launch:** 3-screen `OnboardingFlowView` (shown once via `@AppStorage("hasCompletedOnboarding")`, **no account creation / login wall**, **no forced paywall**).
- **Main App (`MainTabView`):** 4-tab `TabView`:
  1. **Radar** (`radar` / `dot.radiowaves.left.and.right`) — Overview, Urgent Trials, Active List
  2. **Calendar** (`calendar`) — Visual Billing Calendar & Forecast
  3. **Insights** (`chart.pie.fill`) — Category Breakdown, Annual Savings, Trial ROI
  4. **Settings** (`gearshape.fill`) — Currency, Reminders, Pro Status, Export, Privacy
- **Global Quick Add Trigger:** Persistent `+` button in Radar & Calendar navigation bars presenting `QuickAddSheetView`.

### 2.2 Onboarding (3 Punchy Screens, Zero Account Wall)
1. **Screen 1 — The Promise:** *"Stop paying for forgotten trials."* Visual mockup of a `TrialCountdownPill` catching a `$49.99` renewal 24h early. Trust pill: *"100% On-Device · No Bank Login Required"*.
2. **Screen 2 — Effortless Capture:** *"Add in 3 seconds—or snap any receipt."* Shows catalog chips (Netflix, ChatGPT, Spotify, iCloud+) + On-Device Vision Receipt Scanner badge.
3. **Screen 3 — Quick Setup & Permissions:**
   - **Base Currency Picker** (defaults to `Locale.current.currency?.identifier ?? "USD"`, searchable across 20+ currencies).
   - **Smart Trial Alerts Toggle** (pre-explains `3 days`, `24h`, and `2h` reminders before triggering the system `UNUserNotificationCenter` prompt).
   - **CTA:** `"Get Started"` (primary) + subtle `"Load 3 Sample Trials"` toggle (off by default, or quick-demo button) so users never face confusion.

### 2.3 Tab 1: Radar (Overview)
- **Top Bar:** App title (`Radar`) + Free Tier usage pill when `< Pro` (`"3 / 5 Free"` — tappable to view Pro) + `+` Quick Add button.
- **Section 1 — `HeroSpendCard`:** Monthly equivalent total (all active subs normalized to monthly in base currency; trials excluded from recurring total until converted or optionally toggled) + Monthly/Yearly switch + active & trial counts.
- **Section 2 — Urgent Free-Trial Banner (conditional):** Appears prominently at top whenever 1+ trials end within `<= 3 days`. Shows service avatar, exact countdown (`"Ends in 18h · Would charge $19.99/mo"`), and 1-tap **"Cancel Guide"** button.
- **Section 3 — Next 7 Days Strip:** Compact horizontal scroll of upcoming charges in the next 7 days (`RenewalCalendarStrip`).
- **Section 4 — Active List + Filter & Search:**
  - Search bar (`searchable` or inline clean search field).
  - Horizontal filter chips: `All`, `Free Trials`, plus categories (`Streaming`, `AI & Dev`, `Productivity`, `Cloud`, `Music`, `Fitness`, `Other`).
  - Sort menu: `Next Renewal`, `Highest Cost`, `Alphabetical`.
  - Swipe actions: Leading `Cancel Guide` (amber), Trailing `Mark Renewed` / `Delete` (red).

### 2.4 Tab 2: Calendar (Upcoming Timeline)
- **Month Switcher Header:** `< December 2026 >` + `"Total this month: $142.80"` / `"Remaining: $64.00"`.
- **Interactive 7-Column Calendar Grid:** Each day cell displays day number, up to 3 color dots for renewing services, and subtle highlight if selected or today.
- **Selected Day / Monthly Agenda List:** Below the grid, shows either the tapped day's renewals or the full chronological upcoming timeline for the selected month, clearly separating `Trial Ends` from `Auto-Renewal`.

### 2.5 Tab 3: Insights
- **Hero Metric — Trial & Cancel Money Saved Card:** Displays cumulative annualized savings from canceled trials/subscriptions (e.g., `"$240.00 saved"` from `"4 canceled trials"`), reinforcing the app's value every time the user opens Insights.
- **Category Spend Chart (Swift Charts):** `SectorMark` donut chart (`innerRadius: .ratio(0.62)`) with center total callout + interactive legend rows showing Category, Share `%`, and Normalized Monthly Spend.
- **Billing Cycle Split & Annual Opportunity:** Compares Monthly-billed vs Annual-billed commitments and highlights monthly subscriptions where switching or reviewing saves money.
- **Pro Gating Note:** Core spend breakdown is visible cleanly; advanced multi-currency normalized insights / export / unlimited history integrate smoothly with Pro entitlement without breaking layout if Free.

### 2.6 Tab 4: Settings
- **Pro Membership Card:**
  - Free state: Shows `"Free Plan · X of 5 slots used"` + `"Unlock Lifetime Pro ($14.99)"` CTA.
  - Pro state: Shows `"Pro Lifetime Active"` badge + `"Thank you for supporting indie privacy-first software"`.
- **Preferences Group:**
  - Base Currency (20+ supported currencies, zero-decimal formatting preview).
  - Default Trial Reminders (multi-select: `7d`, `3d`, `24h`, `2h`, `Morning of renewal`).
  - Default Subscription Reminders (`3d`, `1d`).
  - Notification Delivery Time (`9:00 AM` default `DatePicker`, `.hourAndMinute`).
  - `"Send Test Notification"` diagnostic row.
- **Data & Privacy Group:**
  - **Export CSV** & **Export JSON** (Pro feature, presents `ShareLink` / system share sheet; Free users see preview & Pro prompt).
  - **Privacy Pledge Sheet:** Explicit statement: *"Zero bank logins. Zero analytics trackers. All subscriptions and receipt scans stay on your iPhone."*
- **App & Support Group:**
  - App Language row (`Locale.current.language` display + deep-link button to iOS System Settings `UIApplication.openSettingsURLString`).
  - Restore Purchases (prominent, accessible without opening paywall).
  - Terms of Use & Privacy Policy links + App Version.

### 2.7 Quick Add Flow (`QuickAddSheetView`)
Three seamless entry paths in one sheet (`presentationDetents([.large])`):
1. **Curated Catalog (55+ Global & Regional Services):**
   - Instant search bar + category filter.
   - Covers US/Global (`Netflix`, `Spotify`, `Apple One`, `iCloud+`, `YouTube Premium`, `ChatGPT Plus`, `Claude Pro`, `Cursor`, `GitHub Copilot`, `Adobe Creative Cloud`, `Disney+`, `Amazon Prime`, `Dropbox`, `1Password`, `Notion`, `Figma`, `Duolingo`, `Calm`, `Strava`, `PlayStation Plus`, `Xbox Game Pass`, `Nintendo Switch Online`, `NYTimes`, `Audible`, `Canva Pro`, `LinkedIn Premium`, `Midjourney`, `Perplexity Pro`, `Zoom`, `Slack`, `Microsoft 365`, `Google One`, `HBO Max`, `Hulu`, `Paramount+`, `Crunchyroll`, `Kindle Unlimited`, `NordVPN`, `Proton`, `Todoist`, `Linear`, `Vercel`, `Raycast Pro`, `Setapp`, `Bear`, `Craft`, `Readwise`), plus regional favorites: **JP** (`U-NEXT`, `LINE Music`, `dAnime Store`, `Mercari`), **KR** (`Coupang Wow`, `Melon`, `Naver Plus`, `Tving`), **VN** (`VieON`, `FPT Play`, `Zing MP3`, `GrabUnlimited`), **EU/UK** (`DAZN`, `Deezer`, `Sky`, `Deliveroo Plus`).
   - Selecting a template pre-fills Name, Category, Icon, Brand Color, Default Currency/Price hint, and **Verified Cancel Guide**.
2. **On-Device AI Receipt & Screenshot Scanner (Apple Vision OCR):**
   - Entry via `"Scan Receipt / Screenshot"` banner at top of Quick Add.
   - Supports **Photo Library (`PhotosPicker`)** and **Camera (`UIImagePickerController` / `VNDocumentCameraViewController` fallback-safe)**.
   - Runs **100% on-device `VNRecognizeTextRequest`** (`.accurate`, multi-script).
   - `ReceiptParser` extracts: Merchant (fuzzy-matched against catalog), Amount + Currency (handles `$15.99`, `€9,99`, `¥1,200`, `₩14,900`, `299.000₫`), Billing Cycle (`monthly`/`yearly`/`weekly`/`trial`), and Next Renewal / Trial End Date.
   - Displays parsed preview with confidence badges inside the editable Add Form so the user confirms in 1 tap.
   - *Free tier access:* 1 complimentary OCR scan trial (or gated cleanly to Pro after 1 try, clearly labeled) so users experience the "magic" before upgrading.
3. **Custom Entry Form (`SubscriptionFormView`):**
   - Name, Price (`Decimal` keypad with currency-specific decimal behavior), Currency, Cycle (`Weekly`, `Monthly`, `Quarterly`, `Yearly`), Free Trial toggle + Trial End Date, Next Billing Date, Category, Custom Reminders, Cancel URL, Notes.
   - Enforces Free limit (`5` active items) cleanly before saving the 6th active item (archived/canceled items do **not** count against the 5-active-slot free limit!).

### 2.8 Subscription Detail & Honest 1-Tap Cancel Guide
- **Detail View (`SubscriptionDetailView`):**
  - Header with `ServiceBrandAvatar`, status badge (`Free Trial`, `Active`, `Canceled`), price & cycle, and annual cost equivalent.
  - Next Billing / Trial End countdown card + Notification Schedule summary.
  - Edit button, Notes, Billing Metadata (`Apple App Store`, `Direct Web`, `Google Play`, `Card/Other`).
  - Prominent **"Cancel Guide"** button + **"Mark as Canceled"** button.
- **Honest 1-Tap Cancel Guide Sheet (`CancelGuideSheetView`):**
  - **Honesty Banner:** *"We guide you directly to the official cancellation page—no bank credentials or fake auto-cancel claims."*
  - **1-Tap Verified Link:**
    - If `billingPlatform == .appleAppStore`: opens `https://apps.apple.com/account/subscriptions` (opens native iOS Subscription Management directly!).
    - Else if catalog merchant has verified URL (e.g., `https://www.netflix.com/cancelplan`): opens in in-app `SFSafariViewController` (or external Safari) with fallback search URL if merchant is custom.
  - **Step-by-Step Interactive Checklist:** 2–4 concise, localized steps with checkmarks.
  - **Closure Action:** **"I've Canceled It — Mark Canceled"** -> calculates annualized money saved (`monthlyEquivalent * 12` or remaining trial charge avoided), records savings, cancels pending notifications, updates status to `.canceled`, fires `.success` haptic!

### 2.9 RevenueCat Paywall UI (`PaywallView`)
- **App Store Review Compliance (Guideline 3.1.1 / 3.1.2):**
  - Displays real localized prices from RevenueCat/StoreKit (`localizedPriceString`), never hardcoded wrong prices.
  - Clear **"Pay-Once Lifetime"** hero option (`$14.99` tier) + optional **"Annual Plan"** (`$7.99/yr` tier) so users see transparent value.
  - Explicit **Free vs. Pro** comparison rows (Free: 5 active subscriptions, full trial reminders, cancel guides; Pro: Unlimited subscriptions, Unlimited On-Device OCR Scans, Home & Lock Screen Widgets, CSV/JSON Export, Full Insights).
  - Prominent **"Restore Purchases"** button, **"Terms of Use"**, and **"Privacy Policy"** links.
  - If an annual subscription product is shown, displays auto-renewal terms clearly beneath the CTA.

### 2.10 WidgetKit Extension
- **App Group Shared Snapshot Architecture:**
  - Rather than opening the SwiftData SQLite store simultaneously from both App and Widget Extension (which can cause SQLite locking edge cases), the Main App writes a lightweight `WidgetSnapshot` JSON (`Codable`, <10KB) to the App Group container (`UserDefaults(suiteName: AppGroup.identifier)` + file backup) whenever subscriptions or base currency change, then calls `WidgetCenter.shared.reloadAllTimelines()`.
- **Widget Families:**
  1. `systemSmall` (**Spend & Next Up**): Base currency monthly total + next upcoming trial/renewal avatar, name, and countdown pill.
  2. `systemMedium` (**Radar Upcoming**): Left column monthly total + active count; right column top 3 upcoming renewals/trials with countdown pills.
  3. `accessoryRectangular` (Lock Screen): Next urgent trial/renewal name, countdown (`"2d"`), and price.
  4. `accessoryCircular` (Lock Screen): Urgent days countdown gauge.
- **Entitlement Handling:** Widgets display a clean `"Pro Feature — Tap to Unlock"` card if `!snapshot.isPro`, or full live data when Pro is active (and in local Simulator debug/demo mode when unlocked).

---

## 3. Technical Architecture (SwiftUI + SwiftData, iOS 17+)

### 3.1 Parallel-Safe Folder & Module Structure

Designed so Phase 2 workers (`ios-core`, `ios-ui`, `l10n-specialist`, `asset-designer`) own **strictly disjoint paths** with zero file collisions:

```text
subscription-tracker-ios/
├── scripts/
│   ├── generate_project.rb          # Deterministic .xcodeproj generator (Ruby xcodeproj gem)
│   ├── generate_assets.swift        # AppIcon (Light/Dark/Tinted) + Marketing composite renderer
│   └── capture_screenshots.sh       # Automated Simulator build, boot, launch & screenshot pipeline
├── SubscriptionTracker.xcodeproj/   # Generated cleanly by generate_project.rb
├── Shared/                          # Compiled into BOTH App & Widget targets (owned by ios-core)
│   ├── AppConstants.swift           # Bundle IDs, App Group ID, URLs, RevenueCat IDs
│   ├── WidgetSnapshot.swift         # Lightweight Codable snapshot + AppGroup store
│   └── CurrencyFormatting.swift     # Zero-decimal rules (VND, JPY, KRW, TWD, IDR, etc.) + formatters
├── App/
│   ├── Info.plist                   # Privacy usage descriptions (Camera, PhotoLibrary), URL schemes
│   ├── SubscriptionTracker.entitlements # App Group entitlement
│   ├── Configuration.storekit       # Local StoreKit 2 testing config for Simulator
│   ├── Resources/
│   │   ├── Assets.xcassets/         # AppIcon.appiconset + AccentColor (owned by asset-designer)
│   │   ├── Localizable.xcstrings    # 20+ locales String Catalog (owned by l10n-specialist)
│   │   └── InfoPlist.xcstrings      # Localized permission strings (owned by l10n-specialist)
│   └── Sources/
│       ├── Core/                    # Owned by ios-core
│       │   ├── Models/
│       │   │   ├── SubscriptionItem.swift
│       │   │   ├── ServiceTemplate.swift
│       │   │   └── BillingEnums.swift
│       │   ├── Services/
│       │   │   ├── ServiceCatalog.swift         # 55+ curated global & regional templates
│       │   │   ├── CurrencyConverter.swift      # Offline FX rates + Decimal math
│       │   │   ├── NotificationScheduler.swift  # UNUserNotificationCenter (60-notif cap safe)
│       │   │   ├── ReceiptOCRService.swift      # Apple Vision VNRecognizeTextRequest
│       │   │   ├── ReceiptParser.swift          # Pure-Swift heuristic/regex parser (testable)
│       │   │   ├── RevenueCatManager.swift      # RevenueCat SDK + StoreKit/Mock safe fallback
│       │   │   ├── ExportService.swift          # CSV + JSON exporters
│       │   │   └── DemoDataSeeder.swift         # Screenshot/UI-test & optional onboarding demo data
│       │   └── State/
│       │       └── AppPreferences.swift         # @Observable preferences synced with App Group
│       └── UI/                      # Owned by ios-ui
│           ├── SubscriptionTrackerApp.swift     # @main entry, ModelContainer, launch args, deep links
│           ├── DesignSystem/
│           │   ├── ThemeColors.swift
│           │   ├── Typography.swift
│           │   ├── HapticEngine.swift
│           │   └── Components/
│           │       ├── HeroSpendCard.swift
│           │       ├── TrialCountdownPill.swift
│           │       ├── ServiceBrandAvatar.swift
│           │       ├── ElevatedCard.swift
│           │       └── RenewalCalendarStrip.swift
│           └── Screens/
│               ├── MainTabView.swift
│               ├── Onboarding/
│               │   └── OnboardingFlowView.swift
│               ├── Radar/
│               │   ├── RadarView.swift
│               │   ├── UrgentTrialBanner.swift
│               │   └── SubscriptionRowView.swift
│               ├── Calendar/
│               │   └── CalendarTimelineView.swift
│               ├── Insights/
│               │   └── InsightsView.swift
│               ├── Settings/
│               │   └── SettingsView.swift
│               ├── QuickAdd/
│               │   ├── QuickAddSheetView.swift
│               │   ├── ReceiptScannerView.swift
│               │   └── SubscriptionFormView.swift
│               ├── Detail/
│               │   ├── SubscriptionDetailView.swift
│               │   └── CancelGuideSheetView.swift
│               └── Paywall/
│                   └── PaywallView.swift
├── WidgetExtension/                 # Owned by ios-ui (plus Info.plist/entitlements by ios-core)
│   ├── Info.plist
│   ├── WidgetExtension.entitlements
│   └── Sources/
│       ├── SubscriptionWidgetBundle.swift
│       ├── SubscriptionProvider.swift
│       ├── SmallSpendWidgetView.swift
│       ├── MediumUpcomingWidgetView.swift
│       └── LockScreenWidgetViews.swift
├── Tests/                           # Owned by ios-core
│   ├── CurrencyConverterTests.swift
│   ├── ReceiptParserTests.swift
│   ├── BillingCalculationsTests.swift
│   ├── NotificationSchedulerTests.swift
│   └── ExportServiceTests.swift
├── fastlane/ or AppStoreMetadata/   # Owned by l10n-specialist & asset-designer
│   ├── metadata/                    # Localized titles, subtitles, keywords, descriptions
│   └── screenshots/                 # Raw + composited App Store Connect PNGs
└── docs/
    ├── 01-product-strategy.md
    ├── 02-ux-and-architecture.md
    └── 03-final-plan.md
```

### 3.2 SwiftData Models (`App/Sources/Core/Models/`)

```swift
@Model
final class SubscriptionItem {
    @Attribute(.unique) var id: UUID
    var name: String
    var templateID: String?              // Links to ServiceCatalog entry if selected
    var categoryRaw: String              // ServiceCategory rawValue
    var amountDecimalString: String      // Exact Decimal serialized as string (avoids Double drift!)
    var currencyCode: String             // ISO 4217 ("USD", "EUR", "JPY", "VND", etc.)
    var billingCycleRaw: String          // BillingCycle: weekly, monthly, quarterly, yearly
    var statusRaw: String                // SubscriptionStatus: trial, active, paused, canceled
    var billingPlatformRaw: String       // BillingPlatform: appleAppStore, directWeb, googlePlay, other
    var startDate: Date
    var nextRenewalDate: Date
    var trialEndDate: Date?
    var canceledAt: Date?
    var savedAnnualAmountDecimalString: String? // Captured when marked canceled
    var reminderOffsetsMinutes: [Int]    // e.g. [4320, 1440, 120] = 3d, 24h, 2h
    var iconSymbol: String               // SF Symbol name
    var brandColorHex: String            // "#E50914"
    var cancelURLString: String?
    var notes: String
    var createdAt: Date
    var updatedAt: Date
}
```

> **Why `amountDecimalString` in SwiftData?** SwiftData's underlying SQLite bridging can convert `Decimal` inconsistently across OS versions or lose precision with `Double`. Storing `Decimal` as a canonical string (with a computed `var amount: Decimal` property) guarantees 100% exact arithmetic for both `$9.99` and `2990000` VND, and zero SwiftData migration headaches!

**Key Computed Helpers on `SubscriptionItem`:**
- `effectiveNextDate`: returns `trialEndDate` if `status == .trial && trialEndDate != nil`, else `nextRenewalDate`.
- `monthlyNormalizedAmount`: converts `amount` by cycle (`weekly * 52 / 12`, `monthly * 1`, `quarterly / 3`, `yearly / 12`).
- `urgencyLevel(relativeTo now: Date)`: `.critical` (`<= 24h`), `.warning` (`<= 72h`), `.upcoming` (`<= 7d`), `.safe` (`> 7d`).
- `advanceRenewalDateIfNeeded()`: safely rolls past-due active renewals forward by their `BillingCycle` while keeping trials paused/alerted until user confirms conversion or cancellation.

### 3.3 Core Services Specification

#### A. `CurrencyConverter` & `CurrencyFormatting` (`Shared/`)
- Supports 20+ currencies: `USD`, `EUR`, `GBP`, `JPY`, `KRW`, `VND`, `CAD`, `AUD`, `CHF`, `SEK`, `NOK`, `DKK`, `PLN`, `CZK`, `TRY`, `CNY`, `TWD`, `THB`, `IDR`, `BRL`, `MXN`, `INR`, `SGD`.
- **Zero-Decimal Currencies:** `JPY`, `KRW`, `VND`, `IDR`, `CLP`, `HUF` enforce `maximumFractionDigits = 0`, `minimumFractionDigits = 0`, and integer input keypad behavior.
- Offline static FX table (`ratesRelativeToUSD: [String: Decimal]`) with `convert(_ amount: Decimal, from: String, to: String) -> Decimal` and deterministic rounding via `NSDecimalRound` matching target currency scale.

#### B. `NotificationScheduler` (`Core/Services/`)
- Protocol `NotificationCenterProtocol` wrapping `UNUserNotificationCenter.current()` so `NotificationSchedulerTests` can verify exact trigger dates, identifiers, and scheduling limits in unit tests without requiring Simulator push permissions.
- **iOS 64-Notification Cap Guard:** iOS drops local notifications beyond 64 pending requests per app. `rescheduleAll(for items: [SubscriptionItem], deliveryHour: Int, deliveryMinute: Int)` cancels all app-prefixed requests (`sub.reminder.*`), sorts all future reminder triggers chronologically across active/trial items, and schedules the **nearest 60** triggers—guaranteeing urgent trials are never silently evicted!

#### C. `ReceiptOCRService` & `ReceiptParser` (`Core/Services/`)
- `ReceiptOCRService` uses `Vision.VNRecognizeTextRequest` with `.recognitionLevel = .accurate` and `usesLanguageCorrection = true` on `CGImage` (runs off-main-actor via `Task.detached` / Swift concurrency).
- `ReceiptParser` is a pure-Swift deterministic struct accepting `[String]` recognized lines + `ServiceCatalog` templates:
  1. **Merchant Match:** Normalizes lines and matches against 55+ catalog names & aliases (`"Netflix.com"`, `"APPLE.COM/BILL"`, `"OPENAI *CHATGPT"`, `"SPOTIFY"`, `"ADOBE"`, etc.).
  2. **Price & Currency Extraction:** Regex patterns covering prefix/suffix symbols (`$`, `€`, `£`, `¥`, `₩`, `₫`, `CHF`, `zł`, `Kč`, `₺`, `฿`, `Rp`, `kr`, `USD`, `VND`, `JPY`, `EUR`) and distinguishing EU/VN comma-decimal / dot-thousand formats (`19,99 €` vs `299.000 ₫` vs `$19.99`).
  3. **Cycle Detection:** Keyword matching across multiple languages (`"/mo"`, `"month"`, `"tháng"`, `"月額"`, `"월"`, `"monatlich"`, `"annual"`, `"year"`, `"năm"`, `"年額"`, `"week"`, `"trial"`, `"free trial"`).
  4. **Date Detection:** `NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)` + `"Renews on"`, `"Next billing"`, `"Trial ends"` proximity scoring.
  - Returns `ParsedReceiptResult(merchantName, matchedTemplateID, amount, currencyCode, billingCycle, detectedDate, isTrial, confidence, rawLines)`.

#### D. `RevenueCatManager` (`Core/Services/`)
- Imports `RevenueCat` (via official SPM package `https://github.com/RevenueCat/purchases-ios-spm.git`).
- **Placeholder & Simulator Safety (Guideline 2.1 Zero-Crash Guarantee):**
  - Reads `AppConstants.revenueCatAPIKey` (defaults to `"appl_PLACEHOLDER_REPLACE_ME"` unless overridden by `REVENUECAT_API_KEY` env/xcconfig).
  - **Crucial Guard:** Only calls `Purchases.configure(withAPIKey:)` when the key does **not** contain `"PLACEHOLDER"` and is non-empty (calling `Purchases.configure` with an invalid placeholder key in debug/unconfigured builds can fail offerings fetch or log/reject SDK calls).
  - When running with a placeholder key (e.g., local Simulator evaluation, unit tests, or UI screenshot capture):
    - `RevenueCatManager` automatically enters **Local StoreKit / Mock Mode**:
      - Exposes localized product metadata from `Configuration.storekit` (via `StoreKit.Product.products(for:)` if available, or deterministic fallback `PaywallPackage` structs with `$14.99` Lifetime / `$7.99/yr` Annual).
      - Supports purchase simulation, restore simulation, and `--uitest-pro` launch flag so `PaywallView` and Pro-gated features are 100% testable on Simulator without an active RevenueCat dashboard key!
  - When a real `appl_...` key is configured: calls `Purchases.configure(withAPIKey:)`, listens to `Purchases.shared.customerInfoStream`, checks `customerInfo.entitlements[AppConstants.proEntitlementID]?.isActive == true`, and delegates `purchase(package:)` and `restorePurchases()` to `Purchases.shared`.

#### E. `ExportService` (`Core/Services/`)
- `exportCSV(items:baseCurrency:)` -> RFC-4180 escaped UTF-8 CSV (with UTF-8 BOM option or clean headers: `ID,Name,Category,Status,Amount,Currency,Cycle,MonthlyEquivalent,NextDate,Platform,Notes`) written to temporary `FileManager` URL for `ShareLink`.
- `exportJSON(items:baseCurrency:)` -> ISO-8601 `JSONEncoder` (`.prettyPrinted`, `.sortedKeys`) export including summary metadata (`exportedAt`, `baseCurrency`, `totalSaved`).

### 3.4 Localization Architecture (20+ Locales)
- Uses Xcode 15/16+ **String Catalogs**:
  - `App/Resources/Localizable.xcstrings`: Single JSON-backed catalog containing all UI strings, format specifiers (`%@`, `%lld`), and plural rules (`one`, `other`, `few`, `many`) across all 22+ locales.
  - `App/Resources/InfoPlist.xcstrings`: Localizes `NSCameraUsageDescription` and `NSPhotoLibraryUsageDescription` (required for App Store compliance across regions).
- **Locale Expansion Safety:**
  - Zero concatenated sentence fragments (`Text("Ends in ") + Text(days)`) — always use interpolated `String(localized: "trial.ends_in_days \(days)")` so word order adapts cleanly in Japanese, Korean, German, Turkish, and Vietnamese.
  - All dates use `Date.FormatStyle` (`formatted(date: .abbreviated, time: .omitted)`) and `RelativeDateTimeFormatter` rather than hardcoded `"MM/dd/yyyy"`.

### 3.5 Xcode Project Generation Strategy (Without `xcodegen`)

Since `xcodegen` is not installed on this machine, we verified that **Ruby's `xcodeproj` gem is installed and working (`xcodeproj_gem_ok`)**.

1. **`scripts/generate_project.rb`**:
   - Uses `Xcodeproj::Project.new("SubscriptionTracker.xcodeproj")` to deterministically build the project from source folders:
     - **Target 1: `SubscriptionTracker`** (iOS App, Deployment Target `17.0`, `SWIFT_VERSION = 6.0` or `5.9` with strict concurrency clean, `SubscriptionTracker.entitlements`, links `Shared/` + `App/Sources/` + `App/Resources/`).
     - **Target 2: `SubscriptionTrackerWidget`** (App Extension `com.apple.widgetkit-extension`, Deployment Target `17.0`, `WidgetExtension.entitlements`, links `Shared/` + `WidgetExtension/Sources/`, embedded into Target 1's `Embed Foundation Extensions` build phase).
     - **Target 3: `SubscriptionTrackerTests`** (Unit Test Bundle, `TEST_HOST` = Target 1, links `Tests/`).
   - **SPM Integration:** Adds `XCRemoteSwiftPackageReference` for `https://github.com/RevenueCat/purchases-ios-spm.git` (`upToNextMajorVersion: "5.0.0"`) and attaches `XCSwiftPackageProductDependency` (`RevenueCat`) to Target 1 (`SubscriptionTracker`).
   - **StoreKit Scheme Config:** Generates `SubscriptionTracker.xcodeproj/xcshareddata/xcschemes/SubscriptionTracker.xcscheme` with `StoreKitConfigurationFileReference` pointing to `App/Configuration.storekit` so local StoreKit 2 testing works out of the box.
2. **Zero Merge Conflicts:** Because `.xcodeproj` is generated deterministically from directory scans (`Dir.glob`), parallel workers (`ios-core`, `ios-ui`, `l10n-specialist`, `asset-designer`) never hand-edit `project.pbxproj`. `ios-core` creates the script and runs it once; if `ios-ui` adds new files later, running `ruby scripts/generate_project.rb` refreshes the `.xcodeproj` in <1 second.
3. **Verification Command (`xcodebuild`):**
   ```bash
   xcodebuild test \
     -project SubscriptionTracker.xcodeproj \
     -scheme SubscriptionTracker \
     -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.3' \
     CODE_SIGNING_ALLOWED=NO
   ```

---

## 4. App Icon & App Store Connect Asset Pipeline

### 4.1 App Icon Concept & `AppIcon.appiconset`
- **Visual Concept ("Calm Radar Pulse"):**
  - A bold, minimalist concentric **radar arc / bill-shield ring** framing a crisp **currency/spark checkmark pulse** at center—instantly recognizable as "subscription radar & savings" without tiny unreadable text.
  - **Light Variant:** Deep Cobalt-to-Teal radial gradient (`#1D4ED8` → `#0F766E`) with crisp white geometric radar arcs and emerald pulse dot (`#34D399`).
  - **Dark Variant:** Deep Midnight Obsidian (`#0B1120` → `#1E293B`) with luminous Electric Blue/Mint arcs (`#60A5FA` → `#34D399`).
  - **Tinted Variant:** High-contrast monochrome alpha-masked vector mark on neutral dark slate so iOS 18+/26 Home Screen tinting renders cleanly.
- **Required Asset Catalog Entries (`AppIcon.appiconset/Contents.json`):**
  - Xcode 15+ single-size universal `ios` `1024x1024` slots:
    1. `AppIcon-Light-1024.png` (`1024x1024`, opaque, no alpha)
    2. `AppIcon-Dark-1024.png` (`1024x1024`, `"appearances": [{"appearance": "luminosity", "value": "dark"}]`)
    3. `AppIcon-Tinted-1024.png` (`1024x1024`, `"appearances": [{"appearance": "luminosity", "value": "tinted"}]`)
  - Plus marketing export `AppStoreMetadata/AppIcon-Marketing-1024.png` (`1024x1024`, sRGB PNG, no alpha) and legibility verification downsampled via `sips` to `29x29`, `60x60`, and `120x120` inspection thumbnails.

### 4.2 App Store Connect Screenshot Matrix & Automation Pipeline

Since `Pillow` (`PIL`) is not installed, `scripts/generate_assets.swift` uses native macOS **Swift + AppKit/CoreGraphics/CoreText** (`CGContext`) + `sips` (zero third-party dependencies).

**Target App Store Connect Dimensions (Portrait):**

| Slot | Display Size | Required Pixel Dimensions | Simulator Capture Device |
|---|---|---|---|
| iPhone 6.9" (Primary) | 6.9" | `1320 x 2868` (or `1290 x 2796`) | `iPhone 17 Pro Max` (scaled/framed to `1320x2868` & `1290x2796`) |
| iPhone 6.5" | 6.5" | `1284 x 2778` | `iPhone 17 Pro Max` / `iPhone 17` framed |
| iPhone 5.5" | 5.5" | `1242 x 2208` | `iPhone 17` / compact layout framed |
| iPad 13" | 13" | `2064 x 2752` | `iPad Pro 13-inch (M5)` |

**5-Screen Marketing Storyboard (per device size):**
1. **Screen 1 (Hero):** Radar Overview with Urgent Trial Countdown (`"Catch free trials before they charge"`).
2. **Screen 2 (AI OCR):** Receipt Scanner extracting price, cycle & date (`"Scan any receipt. 100% on-device."`).
3. **Screen 3 (Calendar):** Visual Monthly Billing Calendar (`"See every upcoming renewal at a glance"`).
4. **Screen 4 (Honest Cancel):** 1-Tap Verified Cancel Guide + Savings Counter (`"Honest cancel guides. Track every dollar saved."`).
5. **Screen 5 (Insights + Pay-Once):** Category Spend Charts & Pay-Once Pro (`"Own it once. Zero bank logins. 20+ languages."`).

**Automated Capture & Compositing Flow (`scripts/capture_screenshots.sh`):**
1. Builds the app for Simulator via `xcodebuild build-for-testing` or `xcodebuild build`.
2. Boots target Simulator (`iPhone 17 Pro Max` / `iPad Pro 13-inch (M5)`), installs `.app` with `xcrun simctl install`.
3. Launches the app with deterministic launch arguments: `-uitest-demo-data -uitest-skip-onboarding -uitest-screen <radar|scanner|calendar|cancel|insights>` (and optional `-AppleLanguages (en)` / `(vi)` / `(ja)`).
4. Sets clean simulator status bar (`xcrun simctl status_bar booted override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4`).
5. Captures raw screen via `xcrun simctl io booted screenshot <raw.png>`.
6. Invokes `swift scripts/generate_assets.swift --composite` to wrap each raw screenshot in a sleek beveled device frame over a calm gradient backdrop with localized headline typography, outputting exact PNGs at `1320x2868`, `1290x2796`, `1284x2778`, `1242x2208`, and `2064x2752`.
