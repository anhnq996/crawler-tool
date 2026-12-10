# CribNote — Product Strategy (`01-product-strategy.md`)

**Market Basis:** PakTool Niche & Pain-Point Research Run #49 (`data/exports/run_49_baby-tracker.md` — 8 keywords, 20 iOS / 22 Android apps, 100 1★–3★ reviews, 71 community posts, 8 pain clusters).

---

## 1. Why CribNote (`0đ Server`) Wins

- **Severe Subscription Fatigue & Betrayal After Incumbent Paywall Pivots:**
  - Pain Clusters #1–#4 in Run #49 all center on **Subscription Fatigue & Pricing Friction** (`71.2`, `69.9`, `63.8`, `61.4/100`; **Willingness to Pay up to `100.0/100`**).
  - Parents gave *Nara Baby* 1★–3★ reviews (`2.99★` across 7,404 ratings) after it switched from free to `$9.99/month` / `$99.99` one-time, and rated *Baby Tracker.* poorly (`$23–$30/year`) after timers broke and paywall banners blocked logging.
- **High-Intent ASO Gaps from Run #49:**
  - `child tracker no subscription`: **43.8/100** (`12/12` monetized, `2` stale >365d).
  - `baby tracker and sleep`: **37.1/100** (`7/12` monetized, `2` weak `<4.2★`).
  - `baby tracker: newborn log`: **31.8/100** (`7/11` monetized).
- **Zero Server Cost (`0đ`) via `.cribnote` Partner Sync:**
  - Instead of running costly cloud sync servers that force `$10/mo` subscriptions, CribNote stores everything in local `SwiftData` and ships UUID-deduplicated `.cribnote` Partner Sync Packs shared over AirDrop, iMessage, or Files.

---

## 2. Top Pain Points Directly Extracted from Run #49 Evidence

| Pain Cluster (Run #49) | Score | Real User Quotes & Complaints | CribNote Solution |
|---|---:|---|---|
| **Subscription Fatigue & Sudden Paywall** | `71.2` / `69.9` | *"Nara is switching to $9.99/mo or $99.99 one time"* / *"discontinued any sort of free subscription"* | **1 Baby Free Forever (0 Ads)** + honest **$12.99 Lifetime** (or `$5.99/yr`) Pro upgrade for multi-baby, sync, PDFs & widgets. |
| **Broken Timers & Stuck L/R Breast** | `55.0` / `51.0` | *"timer no longer worked for feedings"* / *"able to start sleep timer, but not end it"* | **Persistent Wall-Clock `BabyTimerEngine`:** App Group `UserDefaults` persistence + free Left/Right switching, pause, resume, and next-side override. |
| **Partner Sync Failures & Account Friction** | `51.9` / `63.8` | *"sleep times are not syncing between family members"* / *"shared app for both parents"* | **`.cribnote` Partner Sync Pack (`0đ` Server):** Export & merge feeds, sleeps, diapers, pumping & growth by UUID + newer `updatedAt` timestamp without accounts. |
| **Cluttered UI & Slow 3 AM Entry** | `55.0/100` | *"need to click two buttons on the home screen..."* | **Warm Nursery Calm 1-Tap Dashboard:** Giant thumb-friendly L/R nursing, Nap/Night sleep, Wet/Dirty/Mixed diaper, and Bottle presets right on launch. |

---

## 3. Honest Monetization (`pro_lifetime_v1` `$12.99` / `pro_annual_v1` `$5.99/yr`)

| Capability | Free Tier | CribNote Pro |
|---|---|---|
| Ads, Trackers & Forced Cloud Sign-Up | **0 ads forever** | **0 ads forever** |
| Baby Profiles | **1 baby profile** | **Unlimited (Twins & Siblings)** |
| Persistent L/R Nursing, Bottle, Solids, Sleep, Diaper, Pumping & WHO Growth | **100% Unlimited** | **100% Unlimited** |
| Age-Aware Wake Windows & Swift Charts Trends | **Included** | **Included** |
| Partner Sync Pack (`.cribnote` AirDrop/iMessage/Files merge) | — | **Unlocked** |
| Pediatrician Visit Summary PDF (`UIGraphicsPDFRenderer`), CSV & JSON | — | **Unlocked** |
| Smart Feed & Nap `UserNotifications` Reminders | — | **Unlocked** |
| Home & Lock Screen Quick-Status Widgets | — | **Unlocked** |
