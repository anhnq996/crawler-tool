# 01 — Product Strategy, Monetization & ASO

**Owner:** product-strategist · **Phase:** 1 (Product Analysis) · **Date:** 2026-12-09
**Inputs:** [`docs/niche-analysis.md`](../../docs/niche-analysis.md), [`docs/raw/run_7_subscription-tracker.md`](../../docs/raw/run_7_subscription-tracker.md)
**Consumers:** devil-advocate (critique and final plan), ux-architect, and the Phase 2 workers (ios-core, ios-ui, l10n-specialist, asset-designer, ios-verifier)

> Every decision in this doc points back to the PakTool evidence (Run #7: 88 reviews rated 1★–3★, 100 community posts, 8 pain clusters, top cluster Opp **79.7**, WTP **100**). Items marked **[DECISION]** need to be locked in `03-final-plan.md`. Items marked **[VERIFY]** need a factual check before release.

---

## 0. TL;DR: proposals to lock

| # | Decision | Proposal |
|---|---|---|
| D1 | App name | **Kanso** (App Store title: `Kanso: Subscription Tracker`, 27/30 chars). Backups in order: **Brink**, **Subsight** |
| D2 | Positioning | *"Every subscription and free trial on one calm screen. No bank login, no account, pay once."* |
| D3 | Bundle / IDs | Brand-agnostic so a rename costs nothing: `com.helpfulbench.subtracker` (+ `.widgets`), App Group `group.com.helpfulbench.subtracker`, iCloud `iCloud.com.helpfulbench.subtracker` |
| D4 | RevenueCat | Entitlement `pro` · Offering `default` · Packages `$rc_lifetime` → `pro_lifetime_v1` (non-consumable, **US $14.99**, hero), `$rc_annual` → `pro_annual_v1` (auto-renew, **US $7.99/yr**, anchor, no free trial) · Subscription group `Pro` |
| D5 | Free tier | 5 active items (subscriptions + trials). Canceled/archived items don't count. Full 3-stage trial alerts, 1 reminder per subscription, catalog, cancel guides, multi-currency, monthly/yearly totals, CSV export, "Delete all data" |
| D6 | Pro tier | Unlimited items, Smart Scan (Vision OCR plus a bulk import from a screenshot of Apple's Subscriptions screen), custom multi-stage reminders, all widgets, Insights charts, JSON backup/restore, custom categories, iCloud sync once shipped |
| D7 | Locales | **23 app locales**: `en` (base, US), `en-GB`, `vi`, `ja`, `ko`, `de`, `fr`, `es`, `it`, `pt-BR`, `pt-PT`, `nl`, `pl`, `sv`, `da`, `nb`, `fi`, `cs`, `tr`, `zh-Hans`, `zh-Hant`, `th`, `id`. App Store metadata adds the `es-MX` slot, which the US storefront also indexes |
| D8 | Differentiators | (1) **Deadline-aware** trial radar (Apple/Google trials must be canceled ≥24h before they end, so we alert against that deadline). (2) **Honest cancel routing** that asks "where are you billed?" first. (3) **Screenshot bulk import** of Apple's Subscriptions screen. (4) Zero-decimal-correct multi-currency. (5) Regional catalogs for 23 locales |

### Debate-round resolutions (after devil-advocate #8). These override the sections below
- **Agreed cuts for v1.0:** no live ECB fetch (§4.4 becomes a bundled `rates.json` with an "as of" date plus a manual per-currency override, fully offline); no `.timeSensitive` (the 2h alert uses `.active`); no `BGAppRefreshTask` (the rolling ≤60 reschedule runs on launch, foreground and edit, and the last scheduled slot is an "Open Kanso to keep your reminders active" nudge); no custom categories (10 built-in only). All four move to the v1.1 backlog.
- **RevenueCat sentinel:** `appl_REPLACE_WITH_REVENUECAT_PUBLIC_KEY`. Placeholder guard: `isEmpty || contains("REPLACE") || contains("PLACEHOLDER")` → mock packages when StoreKit returns `[]`.
- **Legal links:** Terms = Apple Standard EULA `https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`. Privacy = in-app sheet **and** the same text hosted at a public URL, because App Store Connect requires a Privacy Policy URL at submission.
- **Screenshots:** 5 frames (frames 5 and 6 of §6.2 merge into "Every currency. One clear total. Pay once.").
- **Build:** `SWIFT_VERSION = 5.0`; the widget reads a `WidgetSnapshot` JSON from the App Group (see 02).

---

## 1. Market evidence → product principles

| Evidence (Run #7) | Principle | Where it shows up |
|---|---|---|
| *"Subscription app that wants you to pay a subscription. JFC"*, *"said free, just what I need another subscription"* (cluster #1: Opp 79.7, WTP 100, 56 mentions) | **Pay once is the hero.** No weekly/monthly plans. The annual plan is only a cheap anchor | Paywall, App Store subtitle, onboarding screen 3 |
| *"keeps disconnecting my bank"*, *"Certain it actually Sold My Info"*, *"I refuse to give my bank details"*, *"doesn't work for prepaid"* (cluster #2: Opp 78.8) | **No bank linking, ever. No account.** Subscription data stays on the device | Onboarding screen 1, privacy pledge in Settings |
| *"The link to cancel subs is broken. Every time!"*, *"Web page not available. THIS IS A SCAM"*, *"doesn't actually cancel"* | **Never promise auto-cancel.** Route by billing channel, use verified links, fall back to steps when a link breaks, report broken links in 1 tap | Cancel Guide sheet, catalog QA |
| *"I spent hours filling in all the information"*, *"only found 4 of my many subscriptions"* | **Adding items must be fast.** Use the catalog and Smart Scan, which bulk-imports from a screenshot | Quick Add flow |
| *"Was never alarmed… free trial has ended, so no refund?"*, the $50 auto-renewal story (r/SaasDevelopers) | **The free-trial radar is the core feature,** with multi-stage alerts that work against the cancel deadline | Overview banner, notifications, widgets |
| ASO gap `subscription tracker ai` Opp **57.4** (7/10 apps have <1k reviews, 3 apps are weak) | **On-device "AI" scan,** with zero server cost | Subtitle "AI Scan…", Smart Scan feature |
| SubChecks reached $1–2k with 60+ customers, Vexly sold 27 lifetime licenses, SubBuddy's first lifetime sale came from being privacy-first | Indie devs can make money here **if** they pair pay-once with privacy | Business model |

### Competitive reality check
The privacy + pay-once space is **no longer empty** on iOS. Web search turns up apps like Renewly and Subwise that already market no bank login, one-time Pro and screenshot import **[VERIFY]**, plus Bobby (4.75★, 8k ratings, last updated 2025-12) and Chronicle (4.83★). Privacy and pay-once alone won't win. We stand out through what those apps don't combine:
1. **A deadline-aware trial radar** (§2.1). Nobody else explains the 24h rule.
2. **Honest cancel routing** by billing channel, with link QA (§2.3). This answers the most common 1★ theme head-on.
3. **Bulk import from an Apple Subscriptions screenshot** (§2.2). Typing in 10 subscriptions becomes a 10-second job.
4. **Real global quality:** 23 locales, regional catalogs (JP/KR/VN/EU), and correct zero-decimal currency handling. Most competitors are US-English only.

---

## 2. Brand identity & positioning

### 2.1 Name: **Kanso** (recommended)
*Kanso* (簡素) is the Japanese design principle of simplicity, of removing clutter. That is exactly our promise: clear out recurring-charge clutter, with an honest and minimal app.

| Criterion | Kanso | Brink (backup 1) | Subsight (backup 2) |
|---|---|---|---|
| Meaning / story | Simplicity, calm control. Works with the calm fintech UI | "Catch every charge **at the brink**." Strong trial metaphor, but tense in tone | "Sight of your subs." Clear but generic |
| Distinctiveness in category | High. No subscription tracker found under this name | High | **Low**: crowded `Sub-` prefix (Subby, Subwise, Subtle, Submo…) |
| Pronounceable in 23 locales | ✅ JP カンソ, KR 칸소, VN "Kan-xô", zh 坎索. 2 syllables, no negative meaning found | ✅ but awkward in JP/KR/TH | ✅ |
| Title fit (≤30) | `Kanso: Subscription Tracker` = 27 | `Brink: Subscription Tracker` = 27 | `Subsight: Subscription Tracker` = 30 |
| Trademark risk | Medium: unrelated "Kanso" apps exist (focus, calorie) **[VERIFY]** | Medium: Brink's (security brand) | Low–medium |
| Icon story | ✅ **Ensō** (円相) brush ring = countdown ring = radar sweep | Edge/cliff (harder to draw) | Eye/radar (cliché) |

**Name gate [VERIFY] before Phase 2 ships metadata:**
1. Reserve `Kanso: Subscription Tracker` in App Store Connect. If taken, fall back to `Kanso – Subscription Tracker`, then to the backup names.
2. Run quick knockout searches: USPTO (class 9/36), EUIPO, J-PlatPat, KIPRIS.
3. Because the bundle ID, product IDs and entitlement are **brand-agnostic** (D3/D4), a rename only touches display strings and the icon wordmark. No code risk.

### 2.2 Positioning
- **Category:** Subscription & free-trial tracker (Finance primary, Productivity secondary).
- **Positioning statement:** *For people who keep getting surprised by renewals and forgotten free trials, Kanso is the calm subscription tracker that warns you before every charge and shows you exactly how to cancel. Unlike bank-linking or subscription-priced trackers, it needs no login and no bank access, and you pay once.*
- **Tagline (EN):** "Never pay for a forgotten trial again."
- **Four pillars,** used on onboarding screens, screenshot captions and paywall bullets:
  1. 🛡 **No bank login. No account.** Your list stays on your iPhone.
  2. ⏰ **Free-Trial Radar.** Alerts at 3 days, 24 hours and 2 hours before the *cancel deadline*.
  3. ✂️ **Honest cancel guides.** The right link for how you're billed, plus steps. We never pretend to cancel for you.
  4. 💎 **Pay once.** Lifetime Pro, not another subscription.
- **Voice:** calm, honest, a little dry. No dark patterns, no fake urgency, no countdown timers on the paywall.

### 2.3 Privacy claim wording (compliance-critical)
RevenueCat processes an anonymous app user ID and the purchase receipt, and the optional exchange-rate fetch calls a public endpoint. So we **must not** claim "no data collected at all".
- ✅ Approved claim: *"Your subscriptions never leave your device. No bank login, no account, no ads, no trackers."*
- App Privacy label: declare **Purchases → Purchase History** (App Functionality, not linked, no tracking), following RevenueCat's App Store privacy guidance **[VERIFY at submission]**. Everything else: Data Not Collected. No analytics SDK in v1.0.

---

## 3. Personas

| Persona | Market | Job to be done | Must-have |
|---|---|---|---|
| **Trial-hopper Tara** (24, US) | US/UK | Try ChatGPT Plus, Duolingo and a Peloton trial without getting charged | 3-stage trial alerts, deadline accuracy, quick cancel link |
| **Privacy-first Paul** (38, DE) | EU/Nordics | Get control of 15+ Abos without giving an app his bank access | Local-first storage, no account, CSV/JSON export, EUR totals |
| **Sabusuku Saki** (29, JP) | JP | サブスク整理: cut fixed costs (固定費) and see her yearly total | ¥ with no decimals, JP catalog (U-NEXT, ABEMA, d-anime), 買い切り (pay once) |
| **Minh the multi-currency pro** (27, VN) | VN/SEA | Pays ChatGPT/Spotify in **USD** and Netflix/FPT Play in **VND** | Per-item currency, VND formatted `149.000 ₫`, one combined total in the base currency |
| **Ji-woo** (31, KR) | KR | 정기결제 tracking across Coupang Wow, Naver Plus, TVING, YouTube | ₩ with no decimals, KR catalog, payment-day (결제일) calendar |

---

## 4. Feature scope: v1.0 MVP (complete and sellable)

Legend: **F** = Free, **P** = Pro, ★ = hero feature shown in screenshots.

### 4.1 ★ Free-Trial Radar & smart notifications
- **Item types:** `subscription` and `trial`. A trial has `trialEndDate`, an optional `priceAfterTrial` and `billedVia`.
- **Deadline-aware math:**
  - `billedVia ∈ {appStore, googlePlay}`: **cancel deadline = trial end − 24h.** Apple and Google renew automatically unless you cancel at least 24h before the period ends. Show this rule in-line: *"Apple requires canceling 24h before the trial ends. We've set your alerts accordingly."*
  - `billedVia ∈ {website, carrier, other}`: cancel deadline = trial end (the user can adjust it).
- **Default alert stages (F, trials):** 3 days, 24h and 2h before the **deadline**, at a smart time of day: 09:00 local for day-based alerts, exact time for the 2h alert. The 2h alert uses `interruptionLevel = .timeSensitive` (add the Time Sensitive Notifications capability).
- **Subscriptions (F):** one renewal reminder, default 1 day before at 09:00.
- **Custom reminders (P):** up to 5 stages per item. Presets: 7d, 3d, 1d, same day, 2h. Custom time of day, plus a global default schedule.
- **Notification actions:** `Open Cancel Guide`, `Mark as Canceled`, `Snooze 1h`. Copy is honest and specific: *"Paramount+ trial: 24h left to cancel before $7.99 is charged."* (the amount comes from the user's own data)
- **Engineering constraint (requirement for ios-core):** iOS allows only **64 pending local notifications per app.** Keep a rolling budget of ≤60, nearest-first. Reschedule on launch, on foreground, after every edit, and in a `BGAppRefreshTask`. Trial alerts take priority over renewal reminders when the budget is tight.
- **Lifecycle:** a trial whose end date passes without "Mark as Canceled" converts to `subscription` automatically, with the next renewal = trial end + cycle. The UI marks it *"Trial converted, now $X/mo"*.

### 4.2 ★ Fast Add: catalog + Smart Scan
**Catalog (F):** 60+ services (§8) with name, category, brand colour, default cycle, `billedVia` options, a regional manage URL, and region tags so the list sorts by device region first. Selecting a service fills in name, colour, category, cycle and cancel info. The user types the price, and the currency defaults to the service's regional currency or the base currency.
- **No price prefill** in v1.0. Stale prices lead to "wrong price" 1★ reviews, and Smart Scan already covers speed.
- **No third-party logos bundled** (Guideline 5.2.1 IP risk). Use **monogram avatars** (first letter or two, on the brand-ish colour) plus category SF Symbols. Screenshots must not show real brand logos either.

**Smart Scan (P), on-device and zero server cost:**
1. **Single receipt/screenshot:** PhotosPicker or camera → Vision `VNRecognizeTextRequest` (`.accurate`, language correction on, `recognitionLanguages` from the user's locale with an `en` fallback, checked at runtime with `supportedRecognitionLanguages()`). A heuristic parser then extracts:
   - merchant: fuzzy match against catalog names and aliases (e.g. "Google *YouTube", "APPLE.COM/BILL", "NETFLIX.COM")
   - amount + currency: symbols `$ € £ ¥ ₩ ₫ ₺ ฿ zł kr Kč CHF R$ Rp` and ISO codes. Locale-aware decimal and thousands separators, so `1.234,56`, `1,234.56`, `149.000 ₫` and `¥1,500` all parse
   - cycle keywords in all 23 locales: "/mo, monthly, per month, 月額, 월, tháng, monatlich, mensuel, mensual, mensile, mensal, maandelijks, miesięcznie, månadsvis, månedlig, kuukausi, měsíčně, aylık, 每月, 每月/月付, รายเดือน, bulanan", plus the yearly equivalents
   - dates: renewal/"renews on"/"next billing"/次回更新/다음 결제/gia hạn
   - The result is a **confirm sheet**. Nothing is saved without user review.
2. **★ Bulk import from Apple's Subscriptions screenshot:** the user screenshots *Settings → Apple Account → Subscriptions* and Smart Scan finds every row (service name + "Renews <date>" / "Expires <date>" + price where shown) and offers a multi-select import. This is our *subscription tracker ai* hook: "Import all your App Store subscriptions in 10 seconds." Guidance in-app: an illustrated 2-step "How to take the screenshot". Item `billedVia = appStore` is set automatically.
3. **Free preview hook:** free users can run **one** scan so the "aha" moment happens before the paywall. Results are importable within the 5-item limit.
4. **v1.1 stretch (not in v1.0):** on Apple Intelligence devices (iOS 26+), use the **Foundation Models** framework to structure the OCR text more reliably, behind `#available` with the regex parser as fallback. Still on-device and $0.

**Marketing compliance:** in-app the feature is called **"Smart Scan"**. "AI" appears in the subtitle and keywords only, because Vision text recognition is on-device machine learning and that claim is defensible. Never write "AI cancels" or "AI finds your subscriptions automatically".

### 4.3 ★ Honest 1-Tap Cancel Guide (F)
The flow, in a sheet opened from item detail, the notification action or the widget deep link:
1. **"How are you billed for {Service}?"** Preselect the stored `billedVia`. Options: App Store · Google Play · {Service} website · Phone carrier / bundle · Other.
2. **Route:**
   - App Store → open `https://apps.apple.com/account/subscriptions` (lands in the system Subscriptions screen), plus 3 steps: *Tap {Service} → Cancel Subscription → Confirm.*
   - Google Play → `https://play.google.com/store/account/subscriptions`
   - Website → the catalog's regional `manageURL`, plus a 2–4 step checklist from the catalog
   - Carrier/Other → the steps text plus a "Search help page" button (opens a web search for "{Service} cancel subscription {region}")
3. **"Did it work?"** → **Mark as Canceled**: set `canceledAt`, keep it active until period end, and log savings. Or **Link broken? Report**: opens a pre-filled `mailto:` with the service ID, locale and app version. No tracking.
4. Copy rule (hard requirement): never use "We cancel for you", "Auto-cancel" or "1-click cancel" in the UI or metadata. In the UI the button is **"Open cancel page"**, which is honest. The marketing name "1-Tap Cancel Guide" is fine because it is a guide.
- **Catalog QA [VERIFY] (requirement for ios-core/ios-verifier):** every `manageURL` gets a `lastVerified` date and a scripted HTTP check (HEAD/GET, following redirects, expecting 200 or 30x to a login page) before each release. If a link fails, the sheet shows the steps and help-search fallback instead of a dead link.

### 4.4 ★ Multi-currency (F)
- **Data model:** `amount: Decimal` (never `Double`) + `currencyCode: String` (ISO 4217) per item. The base currency is chosen in onboarding (default `Locale.current.currency`).
- **Supported at launch (≥30):** USD, EUR, GBP, JPY, KRW, VND, CHF, CAD, AUD, NZD, SEK, NOK, DKK, PLN, CZK, HUF, TRY, CNY, TWD, HKD, SGD, THB, IDR, MYR, PHP, INR, BRL, MXN, ILS, ZAR, AED, SAR. More are allowed via any `Locale.Currency.isoCurrencies` code.
- **Zero-decimal handling (hard requirement):**
  - Use the ISO 4217 minor units for **input and storage rounding:** JPY, KRW, VND, CLP, ISK = 0 digits.
  - **Display override = 0 fraction digits** for JPY, KRW, VND, CLP, ISK **and** HUF, TWD, IDR. These have ISO minor unit 2, but in real life prices are whole numbers: `Rp 99.000`, not `Rp 99.000,00`.
  - The input field for zero-decimal currencies uses a numeric keypad with no decimal key and shows live grouping (`149.000 ₫`, `₩14,900`, `¥1,500`).
  - Format with `Decimal.FormatStyle.Currency(code:)` in the **user's locale** (a German user sees `15,49 $`, while a US user with EUR items sees `€15.49`).
- **Normalisation for totals:** monthly = weekly × 52/12, monthly × 1, quarterly ÷ 3, semi-annual ÷ 6, yearly ÷ 12, every N days × (365.25/N)/12. Yearly = monthly × 12.
- **Exchange rates, with no server and no key:**
  1. A bundled snapshot `rates.json` (EUR-based, refreshed at every app release, with an "as of" date) so the app works offline from first launch.
  2. An optional daily refresh from the **ECB reference-rates XML** (`https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml`, public, no key, no user data sent). It covers USD, JPY, GBP, CHF, SEK, NOK, DKK, PLN, CZK, HUF, TRY, AUD, CAD, NZD, CNY, HKD, SGD, THB, IDR, KRW, INR, BRL, MXN, MYR, PHP, ILS, ZAR, ISK, RON, BGN **[VERIFY list]**.
  3. **VND, TWD, AED, SAR and CLP are not in the ECB set.** Use bundled rates plus a **per-currency manual override** ("1 USD = 25,400 VND") in Settings → Currencies.
  - The UI always labels converted totals as approximate: "≈ $142.30/mo · rates as of 9 Dec".

### 4.5 Local-first data, export, iCloud readiness
- **SwiftData** on-device store inside the App Group container, so widgets can read it.
- **CloudKit-ready schema from day 1** (all attributes optional or defaulted, no `@Attribute(.unique)`, optional inverse relationships), so iCloud sync can ship in v1.1 as a Pro toggle without a migration. **v1.0: sync off.**
- **Export:** CSV of all items is **Free**. It builds trust and fits "your data is yours"; it costs us nothing, and the Pro gate sits elsewhere. **JSON backup + Import/Restore = Pro.** **[DECISION: CSV free vs Pro]**. The user brief lists Export under Pro. I recommend CSV free and JSON+restore Pro, because an "app holds my data hostage" 1★ costs more than a few conversions.
- **Delete all data** (F): one button in Settings with confirmation. There is no account to delete, which answers the *"unable to delete account"* 1★ head-on.

### 4.6 Widgets (WidgetKit), Pro
| Family | Content |
|---|---|
| `systemSmall` | Next charge: avatar, name, "in 2d", amount |
| `systemMedium` | Monthly total (base currency) + next 3 charges |
| `accessoryCircular` | Ring gauge of days left on the most urgent trial |
| `accessoryRectangular` | "Netflix · tomorrow · $15.49" |
| `accessoryInline` | "Next: Spotify in 3d" |
- Free users who add a widget see a tasteful **locked state** ("Unlock with Pro") with a deep link to the paywall. It is never blank.
- Timeline refresh: on data change (`WidgetCenter.shared.reloadAllTimelines()`) and at midnight.

### 4.7 Supporting features (v1.0)
- **Overview totals:** monthly and yearly in the base currency (F).
- **Insights tab (P):** category donut, 12-month forecast, yearly vs monthly savings hints, **"Saved so far"** counter (canceled items × months since cancel) and **"Trials caught"** count. Free users see a blurred preview with an upgrade CTA. The "Saved so far" number also shows on Overview for free users because it drives word of mouth.
- **Calendar (F):** month grid of upcoming charges.
- **Categories (F: 10 built-in, P: custom).** Built-in: Streaming, Music, AI & Productivity, Cloud & Storage, Gaming, News & Reading, Health & Fitness, Education, Utilities & Telecom, Other.
- **Item fields:** name, amount, currency, cycle, first/next billing date, type (subscription/trial), trial end, billedVia, category, payment method label (free text, e.g. "Visa ••42", never real card data), notes, manage URL override.
- **Review prompt:** `requestReview` only after a **positive moment** (a trial marked canceled before its deadline, or 3rd item added + ≥3 days of use). Never right after the paywall. At most 3 per 365 days (system limit).

### 4.8 Explicitly OUT of v1.0 (scope discipline)
Bank/Plaid linking (never) · email inbox scanning (never; privacy) · accounts or login · Android · Apple Watch · App Intents/Shortcuts (v1.1) · Share Extension for receipts (v1.1) · iCloud sync toggle (v1.1) · price-increase detection (v1.2) · family cost split (v1.2) · Foundation Models parsing (v1.1) · alternate app icons (v1.1).

---

## 5. Monetization via RevenueCat

### 5.1 Free vs Pro
| Capability | Free | Pro |
|---|:-:|:-:|
| Active items (subscriptions + trials) | **5** | **Unlimited** |
| Canceled/archived history | Unlimited | Unlimited |
| Trial Radar 3-stage alerts (3d/24h/2h before deadline) | ✅ | ✅ |
| Subscription renewal reminders | 1 per item | Up to 5 stages, custom times |
| Catalog (60+) & Honest Cancel Guides | ✅ | ✅ |
| Multi-currency + base-currency totals | ✅ | ✅ |
| Calendar | ✅ | ✅ |
| "Saved so far" counter | ✅ | ✅ |
| Smart Scan (receipt OCR + Apple Subscriptions bulk import) | 1 trial scan | ✅ Unlimited |
| Home & Lock Screen widgets | Locked preview | ✅ |
| Insights charts & 12-month forecast | Blurred preview | ✅ |
| CSV export | ✅ | ✅ |
| JSON backup / restore | — | ✅ |
| Custom categories | — | ✅ |
| iCloud sync (v1.1) | — | ✅ |

**Why 5:** the research suggests 5–7. The median user tracks 8–12 subscriptions **[assumption]**, so 5 lets someone fully trust the app with their biggest charges and trials, while a typical user hits the limit within the first session, often during the Smart Scan bulk import, which is the highest-intent moment. Trials stay fully free so the core promise ("never pay for a forgotten trial") is never paywalled. That protects the rating.

### 5.2 RevenueCat configuration (lock in 03-final-plan)
| Object | ID | Notes |
|---|---|---|
| Project | `Kanso iOS` | Display only |
| Public SDK key | `appl_REPLACE_WITH_REVENUECAT_PUBLIC_KEY` | **Placeholder.** If the key starts with `appl_REPLACE`, the app must skip `Purchases.configure` and use a **mock/StoreKit-config purchase manager** so the Simulator and review builds never crash (Guideline 2.1) |
| Entitlement | **`pro`** | The single entitlement that unlocks everything |
| Offering | **`default`** (current) | Optional later: `launch_1999` for RevenueCat Experiments |
| Package `$rc_lifetime` | → **`pro_lifetime_v1`** | **Non-consumable.** Hero. Family Sharing **ON** (generous, on brand) |
| Package `$rc_annual` | → **`pro_annual_v1`** | Auto-renewable, 1 year, subscription group **`Pro`**, **no free trial** (the free tier is the trial) |
| Local testing | `Kanso.storekit` with both products at US prices | For Simulator purchase/restore tests |

- Product IDs are **brand-agnostic and versioned** (`_v1`), so a price change uses a new product ID and the name can change without touching IDs.
- **Paywall requirements (Guideline 3.1.1/3.1.2):** price from `StoreProduct.localizedPriceString` (never hard-coded), the "One-time purchase" label on Lifetime, auto-renew terms on Annual ("$7.99/year, renews automatically, cancel anytime in Settings ≥24h before renewal"), **Restore Purchases**, links to Terms of Use (Apple standard EULA is fine) and Privacy Policy, and a close button that is always visible. No fake timers, no pre-checked annual.
- **Paywall triggers:** adding a 6th active item · tapping Smart Scan after the free scan · opening Insights · enabling custom reminders · JSON backup · tapping a locked widget · Settings → "Kanso Pro". **No hard paywall at launch.** Onboarding ends on the app, not on the paywall.
- **Default selection on the paywall:** **Lifetime preselected**, badge "Best value · Pay once". Annual is shown below as "Prefer a small yearly price?"

### 5.3 Pricing & psychology
**Hero: Lifetime US $14.99. Anchor: Annual US $7.99.**
- **Anchor/decoy:** Lifetime ≈ 1.9× Annual, which makes *"Pay once, own it forever; costs less than 2 years"* an easy decision. The annual plan mostly exists to make Lifetime look obviously good, and to give price-sensitive users a low-commitment way in.
- **Against the market:** competitors charge $4.99/week (iOS "Cancel Subscriptions & Manager"), $5.99–$99, or $9/month. At $14.99 once, we cost less than **one forgotten Netflix renewal** ($15.49 Standard) **[VERIFY current US price]**. Use that line on the paywall: *"Kanso pays for itself the first time it saves you from a trial charge."*
- **Price ladder:** launch at $14.99. Once there are ≥200 ratings at ≥4.6★, run a RevenueCat Experiment against **$19.99** (new product `pro_lifetime_v2`). In-app copy never says "launch price ends soon" (no fake urgency).
- **Why not $9.99:** too close to "cheap utility" and leaves money on the table in US/EU, given WTP 100 and lifetime-sale evidence at $19.99 (Subby, Android). **Why not $29.99+:** 2.3× the annual price breaks the anchor and hurts JP/KR/VN conversion.

**Regional price targets.** Set them manually in App Store Connect per storefront. These are targets: pick the **nearest available Apple price point**. VAT is included where it applies.

| Storefront | Lifetime | Annual | Rationale |
|---|---|---|---|
| 🇺🇸 US | $14.99 | $7.99 | Base |
| 🇬🇧 UK | £12.99 | £6.99 | VAT-inclusive, ends in .99 |
| 🇪🇺 Eurozone (DE/FR/ES/IT/NL/PT/FI…) | €14.99 | €7.99 | Parity pricing is normal and trusted in the EU |
| 🇨🇭 CH | CHF 14.00 | CHF 8.00 | Swiss round pricing |
| 🇸🇪 SE / 🇳🇴 NO / 🇩🇰 DK | 149 kr / 169 kr / 109 kr | 79 kr / 89 kr / 59 kr | Local round numbers |
| 🇵🇱 PL / 🇨🇿 CZ | 59,99 zł / 349 Kč | 29,99 zł / 179 Kč | ~PPP-adjusted |
| 🇯🇵 JP | ¥2,000 | ¥1,000 | **買い切り (pay once) is a top selling point in JP.** Round yen points; ¥2,000 is an easy "one coffee-shop lunch ×2" decision |
| 🇰🇷 KR | ₩15,000 | ₩8,800 | KR users pay for utilities, but compare against ₩4,900/mo plans; keep under ₩20k |
| 🇻🇳 VN | 149.000 ₫ | 69.000 ₫ | PPP: local utilities sell at 49k–199k ₫. Above 199k ₫ conversion collapses **[assumption]** |
| 🇹🇼 TW | NT$390 | NT$190 | |
| 🇹🇭 TH | ฿299 | ฿149 | |
| 🇮🇩 ID | Rp 99.000 | Rp 49.000 | |
| 🇧🇷 BR / 🇵🇹 PT | R$ 39,90 / €12.99 | R$ 19,90 / €6.99 | PPP |
| 🇹🇷 TR | ₺199,99 | ₺99,99 | Inflation: review every quarter |
| 🇨🇦 CA / 🇦🇺 AU | C$19.99 / A$22.99 | C$10.99 / A$12.99 | |

> **China mainland storefront: exclude at launch.** Paid apps there need an **ICP filing number** in App Store Connect **[VERIFY]**. Keep `zh-Hans` for SG/MY/US Chinese speakers and for cross-localization indexing. Revisit for v1.2.

### 5.4 Business KPIs (targets for the first 90 days)
| Metric | Target |
|---|---|
| Install → first item added | ≥ 70% |
| Notification opt-in | ≥ 60% (ask **after** the user adds their first trial or subscription, with a pre-prompt explaining why) |
| Free → Pro conversion (lifetime of user) | 4–7% |
| Lifetime : Annual mix | ≥ 70 : 30 |
| Rating | ≥ 4.7★ |
| Refund rate | < 3% |

---

## 6. Global localization matrix (23 app locales)

**Rules for l10n-specialist / ios-ui:**
- A `Localizable.xcstrings` + `InfoPlist.xcstrings` String Catalog covering all 23 locales, with **plural variants** (e.g. "%lld days left": JP/KO/VI/ZH/TH/ID have one form; PL/CS have one/few/many/other).
- Never concatenate strings. Use `String(localized:)` with interpolation. Format dates with `Date.FormatStyle` (relative "in 2 days" via `RelativeDateTimeFormatter` or `.relative(presentation:)`).
- **Truncation budget:** design for +35% text length (DE/FI/NL/PL/CS run longest). Buttons use `minimumScaleFactor(0.8)` and wrap to 2 lines rather than truncate.
- Xcode locale code for Norwegian is **`nb`**. The App Store metadata locale is **`no`**.
- Service names stay untranslated. Category names and cancel steps are localized.

| # | Locale (Xcode) | App Store locale | Base currency default | Key regional services in catalog | Primary ASO terms (native) |
|---|---|---|---|---|---|
| 1 | `en` (US, base) | en-US (+ es-MX slot) | USD | Netflix, Hulu, Max, Peacock, Paramount+, Spotify, ChatGPT Plus, Amazon Prime, Planet Fitness, SiriusXM | subscription tracker, cancel subscriptions, free trial reminder, bill tracker |
| 2 | `en-GB` | en-GB | GBP | NOW, BritBox, Disney+, Spotify, Amazon Prime UK, TV Licence | subscription manager, direct debit tracker, free trial alerts |
| 3 | `vi` | vi | VND | FPT Play, VieON, Galaxy Play, K+, Zing MP3, MyTV, Netflix VN, YouTube Premium, ChatGPT (USD) | quản lý gói đăng ký, theo dõi đăng ký, hủy gói, nhắc thanh toán, dùng thử miễn phí |
| 4 | `ja` | ja | JPY | U-NEXT, ABEMA Premium, dアニメストア, DAZN, LINE MUSIC, Amazon Prime JP, Nintendo Switch Online | サブスク管理, 解約, 固定費, 家計簿, 無料体験, 買い切り |
| 5 | `ko` | ko | KRW | Coupang Wow, Naver Plus Membership, TVING, Wavve, Melon, Genie Music, YouTube Premium | 구독 관리, 정기결제, 해지, 가계부, 무료체험 |
| 6 | `de` | de-DE | EUR | RTL+, Joyn PLUS+, WOW, DAZN, Spotify, Amazon Prime DE | Abo-Verwaltung, Abos kündigen, Vertragsmanager, Fixkosten |
| 7 | `fr` | fr-FR | EUR | Canal+, Deezer, OCS/Max, Molotov, Disney+ | gestion d'abonnements, résilier, suivi des dépenses |
| 8 | `es` | es-ES (+ es-MX metadata) | EUR (MX: MXN) | Movistar Plus+, Filmin, Atresplayer, Spotify; MX: Vix, Blim | gestor de suscripciones, cancelar suscripción, control de gastos |
| 9 | `it` | it | EUR | DAZN, NOW, TIMVISION, Mediaset Infinity | gestione abbonamenti, disdetta, spese ricorrenti |
| 10 | `pt-BR` | pt-BR | BRL | Globoplay, Deezer, Amazon Prime BR, iFood Clube, Mercado Pago Meli+ | controle de assinaturas, cancelar assinatura, mensalidade |
| 11 | `pt-PT` | pt-PT | EUR | RTP Play, Opto SIC, Spotify | gestor de subscrições, cancelar subscrição |
| 12 | `nl` | nl-NL | EUR | Videoland, NLZiet, Ziggo GO | abonnementen beheren, opzeggen |
| 13 | `pl` | pl | PLN | Player.pl, Polsat Box Go, Canal+ Online, Legimi | menedżer subskrypcji, abonamenty, anulować |
| 14 | `sv` | sv | SEK | Viaplay, Storytel, BookBeat, SVT (free) | prenumerationer, säga upp, abonnemang |
| 15 | `da` | da | DKK | Viaplay, TV 2 Play, Mofibo | abonnementer, opsig abonnement |
| 16 | `nb` | no | NOK | Viaplay, TV 2 Play, Strim | abonnementer, si opp abonnement |
| 17 | `fi` | fi | EUR | Ruutu+, Elisa Viihde, BookBeat | tilaukset, peruuta tilaus, kuukausimaksut |
| 18 | `cs` | cs | CZK | Voyo, Oneplay, Skylink | předplatné, zrušit předplatné, správce předplatného |
| 19 | `tr` | tr | TRY | BluTV/Max, Exxen, Gain, TOD, Spotify TR | abonelik takibi, abonelik iptal, harcama |
| 20 | `zh-Hans` | zh-Hans | CNY (SG: SGD) | iQIYI, Tencent Video, Youku, Bilibili 大会员, QQ Music | 订阅管理, 自动续费, 取消订阅, 记账 |
| 21 | `zh-Hant` | zh-Hant | TWD (HK: HKD) | KKBOX, friDay影音, LINE TV, myVideo, Viu | 訂閱管理, 自動續訂, 取消訂閱, 記帳 |
| 22 | `th` | th | THB | TrueID, AIS Play, Viu, WeTV, iQIYI | จัดการค่าสมาชิก, ยกเลิกสมาชิก, ทดลองใช้ฟรี |
| 23 | `id` | id | IDR | Vidio, Spotify ID, GoPay Plus, Netflix ID, WeTV | pengelola langganan, berhenti langganan, pengingat tagihan |

### 6.1 App Store metadata for priority markets (length-checked: title/subtitle ≤30, keywords ≤100 chars)
Keyword rules: comma-separated with no spaces after commas, no words already used in the title or subtitle, **no competitor or third-party trademarks** (Guideline 2.3.7), and no "cancel subscriptions" promise in the title (Guideline 2.3.1; we guide, we don't cancel). App Store Connect counts characters, but recheck CJK/Thai fields in ASC before submitting.

| Locale | Title | Subtitle | Keywords |
|---|---|---|---|
| en-US | `Kanso: Subscription Tracker` | `AI Scan, Trial & Bill Reminder` | `cancel,free,trials,manager,renewal,recurring,expense,budget,money,saver,receipt,alert,spending` |
| es-MX (US cross-index) | `Kanso: Suscripciones y Gastos` | `Recordatorio de pruebas gratis` | `suscripcion,cancelar,gastos,pagos,recurrentes,renovacion,presupuesto,ahorro,recibo,escaner,ia,alerta` |
| en-GB | `Kanso: Subscription Tracker` | `Trial Alerts & Bill Reminders` | `cancel,direct,debit,manager,renewal,recurring,expense,budget,money,saver,receipt,scan,ai,reminder` |
| de-DE | `Kanso: Abo-Verwaltung & Kosten` | `Probeabo-Alarm, KI-Beleg-Scan` | `abos,kündigen,vertrag,abonnement,kosten,ausgaben,haushaltsbuch,erinnerung,verlängerung,fixkosten,ki` |
| fr-FR | `Kanso: Gestion d'Abonnements` | `Essais gratuits & rappels IA` | `abonnement,résilier,suivi,dépenses,budget,facture,renouvellement,prélèvement,rappel,économies,reçu` |
| es-ES | `Kanso: Gestor de Suscripciones` | `Alertas de pruebas gratis e IA` | `suscripción,cancelar,gastos,pagos,recurrentes,renovación,presupuesto,ahorro,recibo,escáner,alerta` |
| it | `Kanso: Gestione Abbonamenti` | `Avvisi prove gratuite, scan IA` | `abbonamento,disdetta,disdire,spese,budget,rinnovo,pagamenti,ricorrenti,promemoria,risparmio,ricevuta` |
| pt-BR | `Kanso: Controle de Assinaturas` | `Alerta de teste grátis e IA` | `assinatura,cancelar,gastos,pagamentos,recorrentes,renovação,orçamento,economia,lembrete,mensalidade` |
| ja | `Kanso: サブスク管理・解約リマインダー` | `買い切り・無料体験の期限通知` | `サブスク,定期購入,解約,家計簿,固定費,節約,支出,更新,通知,レシート,スキャン,AI,トライアル,月額,年額` |
| ko | `Kanso: 구독 관리 & 정기결제` | `무료체험 알림, AI 영수증 스캔` | `구독,해지,가계부,고정비,지출,절약,갱신,알림,영수증,스캔,월정액,무료체험,결제일,구독료` |
| vi | `Kanso: Quản lý gói đăng ký` | `Nhắc hết hạn dùng thử, quét AI` | `theo dõi,đăng ký,hủy gói,chi tiêu,thanh toán,định kỳ,gia hạn,nhắc,tiết kiệm,hóa đơn,subscription` |
| zh-Hans | `Kanso: 订阅管理与续费提醒` | `免费试用到期提醒 · AI 扫描` | `订阅,自动续费,取消订阅,记账,支出,账单,会员,提醒,省钱,试用,预算,收据,扫描` |
| zh-Hant | `Kanso: 訂閱管理與續訂提醒` | `免費試用到期提醒 · AI 掃描` | `訂閱,自動續訂,取消訂閱,記帳,支出,帳單,會員,提醒,省錢,試用,預算,收據,掃描` |
| nl-NL | `Kanso: Abonnementen Beheren` | (l10n) | `abonnementen,opzeggen,abonnement,beheer,kosten,uitgaven,herinnering,proefperiode,budget,besparen` |
| pl | `Kanso: Menedżer Subskrypcji` | (l10n) | `subskrypcje,abonament,anulować,wydatki,budżet,przypomnienie,odnowienie,okres próbny,oszczędzanie` |
| tr | `Kanso: Abonelik Takibi` | (l10n) | `abonelik,iptal,takip,harcama,bütçe,hatırlatıcı,yenileme,ücretsiz deneme,fatura,tasarruf` |
| id | `Kanso: Pengelola Langganan` | (l10n) | `langganan,berhenti,pengingat,tagihan,pengeluaran,anggaran,uji coba gratis,perpanjangan,hemat` |
| th | `Kanso: จัดการค่าสมาชิกรายเดือน` | (l10n) | `สมาชิก,ยกเลิก,รายเดือน,ค่าใช้จ่าย,แจ้งเตือน,ทดลองใช้ฟรี,บิล,งบประมาณ,ประหยัด` |
| sv/da/no/fi/cs/pt-PT | l10n-specialist derives these from §6 terms using the same rules | | |

> Note: `subscription` in the VN keyword field is deliberate. VN users often search in English. Check the cross-localization indexing table in Apple's current docs **[VERIFY]**. The US storefront is known to index `es-MX` in addition to `en-US`, so the `es-MX` slot buys extra US keywords.

### 6.2 Screenshot caption set (EN master, 6 frames, in this order)
1. **"Never pay for a forgotten trial again"**: Overview with the urgent trial banner
2. **"Alerts before the cancel deadline, not after"**: notification stack (3d / 24h / 2h)
3. **"Import all your subscriptions in seconds"**: Smart Scan bulk import from the Apple Subscriptions screenshot
4. **"Honest cancel guides. The right link, every time"**: Cancel Guide sheet
5. **"Every currency. One clear total."**: mixed USD/VND/JPY list with the base total
6. **"No bank login. No account. Pay once."**: paywall/privacy pledge + widgets

Screenshots use **fictional or monogram avatars only** (no real logos). Sample data per locale uses that locale's regional services and currency (e.g. the JP set shows U-NEXT ¥2,189 **[VERIFY]**, the VN set shows FPT Play + ChatGPT $20).

---

## 7. Onboarding & conversion funnel (product requirements for ux-architect)
1. **Screen 1:** "No bank login. No account." (privacy pillar) → Continue
2. **Screen 2:** "Catch trials before the deadline" (animated ensō countdown ring)
3. **Screen 3:** "Pay once, not monthly". Mention Pro exists without hard-selling. **No paywall.**
4. **Setup:** base currency (auto-detected, changeable) → *"Add your first subscription"* (catalog grid of the top 12 regional services + Smart Scan tile) → **notification pre-prompt right after the first item** ("We'll remind you 24h before Netflix renews. Allow notifications?") → system prompt.
5. **Aha moment:** Overview shows the monthly total + next charge. If a trial was added, the countdown banner appears.
6. **Pro moments:** 6th item · Smart Scan (after the free scan) · Insights · widget. The soft paywall after the bulk import shows "We found 9 subscriptions. Free covers 5. Unlock all with a one-time purchase."

---

## 8. Starter service catalog (60+ entries, for ios-core `catalog.json`)
Schema per entry: `id`, `name`, `aliases[]` (for OCR matching), `category`, `regions[]` (`global` or ISO country), `defaultCycle`, `billedViaOptions[]`, `manageURL` (per-region override map), `cancelSteps` (string keys → localized), `brandColorHex`, `lastVerified`.
Confidence: **A** = stable, well-known management URL. **B** = verify the URL with the link-check script before release. If unsure, use the provider's help center.

| id | Name | Category | Regions | Manage / cancel URL | Conf. |
|---|---|---|---|---|---|
| apple_subscriptions | App Store (any app) | Utilities | global | https://apps.apple.com/account/subscriptions | A |
| google_play | Google Play (any app) | Utilities | global | https://play.google.com/store/account/subscriptions | A |
| icloud_plus | iCloud+ | Cloud | global | https://apps.apple.com/account/subscriptions (+ steps: Settings → Apple Account → iCloud → Manage) | A |
| apple_one | Apple One | Streaming | global | https://apps.apple.com/account/subscriptions | A |
| apple_music | Apple Music | Music | global | https://apps.apple.com/account/subscriptions | A |
| apple_tv | Apple TV+ | Streaming | global | https://apps.apple.com/account/subscriptions | A |
| apple_arcade | Apple Arcade | Gaming | global | https://apps.apple.com/account/subscriptions | A |
| netflix | Netflix | Streaming | global | https://www.netflix.com/cancelplan | A |
| spotify | Spotify Premium | Music | global | https://www.spotify.com/account/subscription/ | A |
| youtube_premium | YouTube Premium / Music | Streaming | global | https://www.youtube.com/paid_memberships | A |
| disney_plus | Disney+ | Streaming | global | https://www.disneyplus.com/account | A |
| amazon_prime | Amazon Prime | Shopping | global (regional domains) | https://www.amazon.com/gp/primecentral (`.co.uk`, `.de`, `.co.jp`, `.fr`, `.es`, `.it`… per region) | A |
| prime_video | Prime Video (standalone) | Streaming | global | https://www.primevideo.com/settings | B |
| hulu | Hulu | Streaming | US | https://secure.hulu.com/account | A |
| max | Max | Streaming | US, EU, LATAM | https://www.max.com/account (verify per region) | B |
| paramount_plus | Paramount+ | Streaming | US, UK, EU | https://www.paramountplus.com/account/ | B |
| peacock | Peacock | Streaming | US | https://www.peacocktv.com/account | B |
| crunchyroll | Crunchyroll | Streaming | global | https://www.crunchyroll.com/account/membership | B |
| dazn | DAZN | Streaming | JP, DE, IT, ES, global | https://www.dazn.com/myaccount | B |
| audible | Audible | Reading | global | https://www.audible.com/account (regional domains) | B |
| kindle_unlimited | Kindle Unlimited | Reading | global | https://www.amazon.com/kindle-dbs/ku/ku-central | A |
| chatgpt_plus | ChatGPT Plus / Pro | AI & Productivity | global | Web: https://chatgpt.com (Settings → Subscription → Manage). If bought in iOS app → App Store route | B |
| claude_pro | Claude Pro | AI & Productivity | global | https://claude.ai/settings/billing | B |
| gemini_google_one | Google One / Gemini (AI Premium) | AI & Productivity | global | https://one.google.com/settings | B |
| perplexity_pro | Perplexity Pro | AI & Productivity | global | https://www.perplexity.ai/settings/account | B |
| midjourney | Midjourney | AI & Productivity | global | https://www.midjourney.com/account | B |
| github_copilot | GitHub Copilot | AI & Productivity | global | https://github.com/settings/billing | A |
| microsoft_365 | Microsoft 365 | AI & Productivity | global | https://account.microsoft.com/services | A |
| adobe_cc | Adobe Creative Cloud | AI & Productivity | global | https://account.adobe.com/plans | A |
| canva_pro | Canva Pro | AI & Productivity | global | https://www.canva.com/settings/billing-and-teams | B |
| notion | Notion Plus | AI & Productivity | global | Settings → Billing in app; help center | B |
| dropbox | Dropbox | Cloud | global | https://www.dropbox.com/account/plan | A |
| one_password | 1Password | Utilities | global | https://my.1password.com (Billing) | B |
| nordvpn | NordVPN | Utilities | global | https://my.nordaccount.com/billing/ | B |
| expressvpn | ExpressVPN | Utilities | global | https://www.expressvpn.com/subscriptions | B |
| duolingo | Duolingo Super | Education | global | Mostly App Store billed → App Store route; web: settings | B |
| headspace | Headspace | Health & Fitness | global | https://www.headspace.com/subscriptions | B |
| calm | Calm | Health & Fitness | global | App Store route / https://www.calm.com/account | B |
| strava | Strava | Health & Fitness | global | https://www.strava.com/account | B |
| peloton | Peloton App | Health & Fitness | US, UK, DE | https://members.onepeloton.com/preferences/subscriptions | B |
| xbox_game_pass | Xbox Game Pass | Gaming | global | https://account.microsoft.com/services | A |
| playstation_plus | PlayStation Plus | Gaming | global | https://www.playstation.com (Account → Subscriptions) | B |
| nintendo_online | Nintendo Switch Online | Gaming | global | https://accounts.nintendo.com (Shop menu → auto-renew) | B |
| linkedin_premium | LinkedIn Premium | AI & Productivity | global | https://www.linkedin.com/premium/manage/ | B |
| patreon | Patreon | Other | global | https://www.patreon.com/settings/memberships | B |
| now_uk | NOW | Streaming | GB, IT | https://www.nowtv.com/gb/account (IT: nowtv.it) | B |
| britbox | BritBox | Streaming | GB | https://www.britbox.co.uk/account | B |
| canal_plus | Canal+ | Streaming | FR, PL | https://www.canalplus.com (Espace client) | B |
| deezer | Deezer | Music | FR, BR, global | https://www.deezer.com/account/subscription | B |
| rtl_plus | RTL+ | Streaming | DE | https://plus.rtl.de/mein-konto | B |
| viaplay | Viaplay | Streaming | SE, NO, DK, FI, NL, PL | https://viaplay.com/account | B |
| storytel | Storytel | Reading | SE, global | https://www.storytel.com/account | B |
| videoland | Videoland | Streaming | NL | https://www.videoland.com/account | B |
| u_next | U-NEXT | Streaming | JP | https://video.unext.jp (アカウント・契約 → 解約) | B |
| abema | ABEMAプレミアム | Streaming | JP | App Store route / https://abema.tv/account | B |
| d_anime | dアニメストア | Streaming | JP | https://animestore.docomo.ne.jp (解約) | B |
| line_music | LINE MUSIC | Music | JP, TW | App Store route / LINE MUSIC settings | B |
| coupang_wow | 쿠팡 와우 멤버십 | Shopping | KR | https://www.coupang.com (마이쿠팡 → 와우 멤버십 해지) | B |
| naver_plus | 네이버플러스 멤버십 | Shopping | KR | https://nid.naver.com/membership/my | B |
| tving | TVING | Streaming | KR | https://www.tving.com/my/membership | B |
| wavve | Wavve | Streaming | KR | https://www.wavve.com/my/subscription | B |
| melon | Melon | Music | KR | https://www.melon.com/mymusic (이용권 관리) | B |
| fpt_play | FPT Play | Streaming | VN | https://fptplay.vn (Tài khoản → Quản lý gói) | B |
| vieon | VieON | Streaming | VN | https://vieon.vn (Tài khoản → Gói dịch vụ) | B |
| galaxy_play | Galaxy Play | Streaming | VN | https://galaxyplay.vn (Tài khoản) | B |
| zing_mp3 | Zing MP3 VIP | Music | VN | https://zingmp3.vn (Tài khoản → VIP) | B |
| k_plus | K+ | Streaming | VN | https://kplus.vn (Hỗ trợ) | B |
| iqiyi | iQIYI | Streaming | CN, TW, TH, SEA | https://www.iq.com (Account → VIP) | B |
| kkbox | KKBOX | Music | TW, HK, JP | https://www.kkbox.com/member | B |
| bilibili | Bilibili 大会员 | Streaming | CN | App Store route / app settings | B |
| trueid | TrueID | Streaming | TH | https://www.trueid.net (Account) | B |
| vidio | Vidio | Streaming | ID | https://www.vidio.com/subscriptions | B |
| custom | Custom… | any | global | user-entered | — |

**Generic rule for every entry:** if `billedVia == appStore`, ignore `manageURL` and use the App Store route. Most iOS-originated signups for Duolingo, Calm, ABEMA, ChatGPT and Tinder are App Store billed, which makes this the most common correct answer.

---

## 9. App Store Review risk register (product side)
| Risk | Guideline | Mitigation (owner) |
|---|---|---|
| Crash or no-op purchase with a placeholder RevenueCat key | 2.1 | Detect the `appl_REPLACE` prefix → StoreKit-config/mock manager. Paywall stays functional in the Simulator (ios-core) |
| Missing Restore, terms or price clarity | 3.1.1 / 3.1.2 | Paywall checklist in §5.2 (ios-ui) |
| "Cancels subscriptions" claims | 2.3.1 / 2.3.7 | Copy rules in §4.3 and §6.1; title never says "cancel" (l10n, ios-ui) |
| Third-party logos in app or screenshots | 5.2.1 | Monogram avatars only (ios-ui, asset-designer) |
| Photos/Camera/Notifications usage strings | 5.1.1 | Localized `NSCameraUsageDescription` (no `NSPhotoLibraryUsageDescription` is needed with PhotosPicker, which runs out of process); notification pre-prompt (ios-core, l10n) |
| Privacy label mismatch with RevenueCat | 5.1.2 | §2.3 wording + label (product, submission) |
| Thin "web wrapper" / minimum functionality | 4.2 | Native widgets, notifications, OCR and charts give clear native value |
| China ICP | Local law | Exclude CN mainland at launch (§5.3) |

---

## 10. Open decisions for the debate round
1. **[DECISION] Name:** Kanso vs Brink vs Subsight. I recommend Kanso because of its icon story and distinctiveness.
2. **[DECISION] CSV export free?** I recommend yes (trust); JSON backup/restore stays Pro.
3. **[DECISION] Annual plan at all?** I recommend keeping it as a $7.99 anchor with no trial. The alternative is Lifetime-only, which is the purest brand but loses the decoy effect and price-sensitive buyers.
4. **[DECISION] Free scan quota:** 1 free Smart Scan (recommended) vs 0.
5. **[DECISION] Bundle prefix:** `com.helpfulbench.subtracker` (brand-agnostic) unless the user has a registered developer org prefix.
6. **[DECISION] Deployment target:** iOS 17 (SwiftData, interactive widgets, `.timeSensitive`) as ux-architect proposes. Product needs nothing above iOS 17 for v1.0.
