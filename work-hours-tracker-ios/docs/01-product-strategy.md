# ShiftLedger — Product Strategy (`01-product-strategy.md`)

**Market Basis:** PakTool Niche & Pain-Point Research Run #51 (`data/exports/run_51_work-hours-tracker.md` — 8 keywords, 28 iOS / 14 Android apps, 92 negative 1★–3★ reviews, 83 community posts, 26 unsolved requests, 8 pain clusters).

---

## 1. Why ShiftLedger (`0đ Server`) Wins

- **Severe Subscription Fatigue & Broken Lifetime Promises:**
  - Pain Clusters #1 and #2 (**Subscription Fatigue & Pricing Friction**) score **68.5/100** (`87.5/100` WTP) and **68.3/100** (`86.4/100` WTP) across 36 mentions.
  - Incumbent apps charge **$29.99–$94.90/yr** (`Hours - Tracker & Time Clock`, `Atto`) or revoked earlier lifetime purchases and broke **Restore Purchases** (`Hours Tracker Time Tracking`, `Hours Keeper`).
- **Intrusive Ads & Forced Login Walls:**
  - Pain Cluster #3 (**Intrusive Ads & Aggressive Paywalls**) scores **60.4/100** — users report pop-up ads blocking basic time tracking and apps forcing account creation before revealing paywalls.
- **Zero Server & Zero Ongoing API Cost:**
  - `SwiftData`, `CoreLocation`, `MapKit`, `UserNotifications`, `UIGraphicsPDFRenderer`, and `StoreKit 2` execute 100% locally on-device with zero backend servers, making a **$12.99 Pay-Once Lifetime Pro** unlock sustainably profitable forever.

---

## 2. Top Pain Points Directly Extracted from Run #51 Evidence

| Pain Cluster / Evidence (Run #51) | Real User Quotes & Complaints | ShiftLedger Solution |
|---|---|---|
| **Subscription Fatigue & Revoked Lifetime** (`68.5` / `68.3`) | *"this app should be $10 all in one time fee. $60 a year? Seriously?"* / *"restore purchase button is fake"* | **Honest $12.99 Lifetime Pro** (`pro_lifetime_v1`) + `$5.99/yr` Annual (`pro_annual_v1`) verified via StoreKit 2 `Transaction.currentEntitlements` & `AppStore.sync()`. |
| **Intrusive Ads & Forced Sign-Up** (`60.4`) | *"too many pop up ads"* / *"makes you sign up before finding out it's not free"* | **Zero Ads Forever & Zero Accounts:** 1 job + full live clock-in/out, breaks, and overtime work free with zero ads. |
| **Rigid Pay Periods & Start Weekdays** (`50.2` / `48.9`) | *"Doesn't let you choose the day of the week to start calculating your 40 hours. mine starts on Thursdays."* / *"no option for monthly or bi-monthly"* | **Custom Start Weekday (`Mon–Sun`) + 4 Schedules:** Weekly, Bi-Weekly (with anchor date), Semi-Monthly (`1–15` / `16–EOM`), and Monthly. |
| **Overnight Shifts & Auto Break Gaps** (`55.7` / `50.2`) | *"split up shifts that go over midnight"* / *"doesn't allow automatic lunch or break deduction"* | **Midnight Calendar Splitting + Auto-Break Rule:** Exact day-slice apportionment + configurable auto unpaid break after N hours without double-deducting logged breaks. |
| **After-Tax Surprises & Daily Stipends** (`r/HowToMen`, `Blake Stiffler`) | *"tired of seeing surprises on pay day"* / *"option to add $20 per day for expenses"* | **After-Tax Net Pay Estimator + Daily Stipend:** Federal/State/FICA withholding presets + tax-free daily expense stipend per worked day. |
| **Data Loss & Export Lock-In** (`51.0` / `49.6`) | *"MY 2022 DATA WAS ERASED"* / *"accidentally deleted entries, never asked if I was sure"* | **Confirmation Guards + PDF/CSV/JSON:** Delete confirmations, multi-page PDF timesheets, formula-safe CSV, and UUID-deduplicated JSON backup/restore. |

---

## 3. Product Positioning & Honest Monetization

### Core Brand Promise
> **"Your shifts, overtime, and real paycheck estimate. Zero ads. Zero accounts. Pay once, keep forever."**

### Free vs. Pro (`pro_lifetime_v1` `$12.99` / `pro_annual_v1` `$5.99/yr`)

| Capability | Free Tier | ShiftLedger Pro |
|---|---|---|
| Ads, Trackers & Forced Accounts | **0 ads forever** | **0 ads forever** |
| Job Profiles | **1 active job** (+ demo samples) | **Unlimited jobs & side hustles** |
| Live Time Clock, Breaks & Persistent Timers | **100% Unlimited** | **100% Unlimited** |
| Daily & Weekly Overtime (`1.5x`/`2.0x`), Overnight Splits & Auto Breaks | **100% Included** | **100% Included** |
| Custom Pay Periods (Weekly/Bi-Weekly/Semi-Monthly/Monthly, Mon–Sun) | **100% Included** | **100% Included** |
| Work-Site Geofence Arrival/Departure Reminders | — | **Unlocked** |
| After-Tax Net Pay & Withholding Estimator | — | **Unlocked** |
| PDF Payroll Timesheets, Formula-Safe CSV & JSON Backup Export | — | **Unlocked** |
| Home & Lock Screen Shift Widgets | — | **Unlocked** |
