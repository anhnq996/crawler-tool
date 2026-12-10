# 01 — Product Strategy, Monetization & Positioning: PulseLog

**App:** **PulseLog** (`PulseLog: Blood Pressure Log`)  
**Repository:** `blood-pressure-tracker-ios/`  
**Market Evidence Input:** [`data/exports/run_15_blood-pressure-tracker.md`](../../data/exports/run_15_blood-pressure-tracker.md)  
**Target Platform:** iOS 17.0+ (SwiftUI, SwiftData, Apple Vision, Apple HealthKit, Swift Charts, StoreKit 2, WidgetKit)

---

## 1. Executive Summary & Locked Decisions

PulseLog is an ad-free, local-first, zero-account blood pressure & pulse diary built for patients, hypertension trackers, and adult caregivers tracking readings for themselves or aging parents. Every product decision directly answers validated 1★–3★ store complaints and Reddit/Hacker News pain signals from PakTool Run #15 (`110` store reviews, `54` community posts, `8` pain clusters; top cluster Opportunity `70.2/100`, Willingness to Pay `91.4/100`).

| # | Decision | Locked Choice |
|---|---|---|
| D1 | **Brand & Display Name** | **PulseLog** (`PulseLog: Blood Pressure Log`, 28/30 chars) |
| D2 | **Positioning** | *"Calm, private blood pressure tracking with 1-tap doctor PDF reports. Zero ads, zero accounts, pay once."* |
| D3 | **Identifiers** | App `com.helpfulbench.bptracker`, Widget `com.helpfulbench.bptracker.widgets`, Tests `com.helpfulbench.bptracker.tests`, App Group `group.com.helpfulbench.bptracker`, URL Scheme `pulselog` |
| D4 | **Monetization (Native StoreKit 2)** | **Hero:** Pay-Once Lifetime (`pro_lifetime_v1`, **$12.99**, Family Sharing ON) · **Anchor:** Annual (`pro_annual_v1`, **$6.99/yr**, Group `Pro`, no dark-pattern trial traps) |
| D5 | **Free Tier (Generous & Honest)** | Unlimited manual logging, full AHA/ACC categorization, 30-day history & trends, basic CSV export (last 30 days), morning/evening & medication reminders, 1 profile, 1 complimentary Monitor Camera OCR scan, Delete All Data |
| D6 | **Pro Tier (High-Value Clinical & Family Upgrade)** | Printable multi-page **Doctor PDF Report**, unlimited full-history access & CSV/JSON Backup + Restore, unlimited **BP Monitor Camera OCR** scanning, **Apple HealthKit** read/write sync, **Multi-Profile** (Self / Mom / Dad), Home & Lock Screen Widgets |
| D7 | **Locales** | Full **English (`en`)** and **Vietnamese (`vi`)** localization with instant in-app language switching (`Localizable.xcstrings` + `InfoPlist.xcstrings`) |
| D8 | **Medical Honesty Rule** | PulseLog is a **blood pressure logbook & companion** for cuff monitors (Omron, Beurer, Withings, etc.). Onboarding, Settings, Camera OCR, and PDF reports explicitly state that an iPhone camera/finger **cannot** measure blood pressure. |

---

## 2. Run #15 Market Evidence → Product Principles

| Validated Pain Signal (Run #15) | Competitor Failure Mode | PulseLog Solution |
|---|---|---|
| **Cluster #1 (Opp `70.2`, WTP `91.4`)**: *"Requires a subscription — Unable to access without signing up"*; *"Not free. $20 per month!"*; *"Show HN: offline-first, privacy-focused BP tracker"* | Incumbents charge $6.99/wk–$19.99/mo or hide basic manual logging behind hard paywalls. | **Unlimited manual logging is Free forever.** Pro is a transparent **$12.99 pay-once Lifetime** unlock (with an optional $6.99/yr anchor) powered by native StoreKit 2. |
| **Cluster #2 & #3 (Opp `60.5` / `53.7`, 72 mentions)**: *"dangerous and misleading ads saying 'pdf reader is out of date'"*; *"fake virus popups"*; *"maze of ads every time I add a reading"*; *"end stage renal disease… constant ads"* | Ad-heavy Android/iOS diaries inject scam full-screen interstitials immediately after saving a reading, endangering older patients. | **Zero ads, zero ad SDKs, zero third-party trackers.** Calm, senior-legible typography with WCAG AA+ contrast. |
| **Cluster #4 & #5 (Opp `51.7` / `49.9`)**: *"unable to export more than 1 year of data"*; *"creates a `.bak` file incompatible with any software"*; *"exported data can't be imported again"*; *"coercing you to pay to get your own data out"* | Proprietary `.bak`/`.bkc` formats, broken exports, 365-day caps, and missing restore. | **Standard open formats:** Free 30-day CSV export (RFC-4180 + formula-injection guarded), Pro full-history CSV, lossless **JSON Backup & Deduplicated Restore**, and a **printable multi-page Doctor PDF Report** ready for cardiology visits. |
| **Cluster #4 OCR Bug**: *"often reads the numbers wrong and/or swaps the diastolic and pulse"* | Naive OCR feeds raw sideways camera frames or misorders stacked LCD numbers without confirmation. | **EXIF-aware Vision OCR (`CGImagePropertyOrientation`)** + `BPReadingParser` enforcing strict `systolic > diastolic` & pulse-pressure checks + **mandatory user confirmation banner** before saving. |
| **Cluster #6 Misleading "Measure BP" Apps**: *"SCAM No BP — It's NAMED 'Blood Pressure' and ONLY measures RATE"*; *"doesn't have for u to take ur blood pressure"* | Scam apps imply phone cameras/flashlights measure BP, causing instant 1★ distrust and App Store Guideline 1.4.1 rejections. | **Radical clinical honesty:** Explicit onboarding companion card explaining that users log readings from a validated arm/wrist BP cuff (manually or by snapping the monitor LCD). |
| **Cluster #7 & #8 (Opp `47.3` / `42.5`)**: *"no accounts, no data collection, everything stays on your device"*; *"LogMyBP – a little blood pressure log utility I made for my parents"* | Mandatory cloud accounts, poor accessibility scaling on modern devices, single-user lock-in. | **100% local-first SwiftData**, zero account creation, optional on-device **Apple HealthKit** sync, Dynamic Type support, and **Multi-Profile** support (`Me`, `Mom`, `Dad`). |

---

## 3. Target Personas

1. **Hypertension Manager (50–75 yrs, Daily Logger):** Measures BP morning and evening on an Omron upper-arm cuff before seeing their cardiologist every 3 months. Needs huge, unmistakable Sys/Dia/Pulse inputs, zero scam ads, morning/evening reminders, and a clean printable PDF report.
2. **Family Caregiver (30–50 yrs, Multi-Profile):** Tracks readings for both Mom and Dad alongside their own occasional readings. Needs instant profile switching (`Self` / `Mom` / `Dad`) and reliable JSON backup when switching phones.
3. **Privacy-First Health Tracker (25–55 yrs, Apple Ecosystem):** Refuses to upload medical metrics to third-party servers. Wants local-first storage, optional Apple HealthKit two-way sync, transparent one-time pricing, and Home/Lock Screen widgets.

---

## 4. Feature Scope (v1.0 MVP)

### Core Free Features
- **Instant Manual Logging:** Large tactile numeric fields for Systolic (`mmHg`), Diastolic (`mmHg`), and Pulse (`bpm`), live AHA/ACC category pill, strict physiological validation (`systolic > diastolic`), Arm (`Left`/`Right`/`Wrist`), Posture (`Seated`/`Lying Down`/`Standing`), Context Tags (`Morning`, `Evening`, `After Medication`, `Before Medication`, `After Exercise`, `Stressed`, `After Coffee`, `Rested`, `Feeling Unwell`), Medication note, and Notes.
- **AHA/ACC Classification & Clinical Analytics:** Instant categorization (`Normal`, `Elevated`, `Stage 1`, `Stage 2`, `Hypertensive Crisis`), 7-day & 30-day averages, Morning vs. Evening split, Pulse Pressure (`SYS - DIA`), Mean Arterial Pressure (`MAP = DIA + (SYS - DIA) / 3`), and Trend Delta.
- **Reminders:** Daily Morning Measurement, Evening Measurement, and Medication reminders via `UNUserNotificationCenter` with `pulselog://log` deep links.
- **1 Complimentary Monitor OCR Preview:** Lets free users test pointing the camera at their digital BP cuff LCD before upgrading.
- **30-Day History & Basic CSV Export:** Never holds recent data hostage; includes 1-tap Delete All Data in Settings.

### Pro Features (`pro_lifetime_v1` $12.99 / `pro_annual_v1` $6.99/yr)
- **Printable Multi-Page Doctor PDF Report:** Clinical-grade US Letter report via `UIGraphicsPDFRenderer` with patient/profile header, overall & min/max averages, Morning vs. Evening surge analysis, AHA distribution breakdown, paginated readings table, and medical disclaimer.
- **Unlimited History & Full Export / Restore:** Access 90-day and All-Time trends, full-history CSV export, and lossless JSON Backup + deduplicated Restore.
- **Unlimited BP Monitor Camera OCR:** On-device Vision scanning of Omron/Beurer/A&D/Withings displays (Camera + Photo Library).
- **Apple HealthKit Sync:** Optional read & write of blood pressure correlations and heart rate samples directly to Apple Health.
- **Multi-Profile Family Tracking:** Create and switch between unlimited profiles (`Me`, `Mom`, `Dad`) with independent targets, trends, and PDF reports.
- **Live Home & Lock Screen Widgets:** Glanceable latest reading + 7-day average + 1-tap `pulselog://log` quick entry.

---

## 5. App Store Review & Compliance Guardrails

- **Guideline 1.4.1 (Medical / Health Accuracy):** Clear disclaimer in Onboarding, Settings, and PDF footer stating PulseLog is a personal logbook and informational companion—not a medical device, does not measure blood pressure with phone sensors, and does not provide medical diagnosis or treatment advice. Hypertensive Crisis (`>180` or `>120`) displays calm, prominent guidance to rest, re-check, and contact a clinician or emergency services.
- **Guideline 3.1.1 / 3.1.2 (In-App Purchases):** Native StoreKit 2 prices pulled dynamically from `Product.displayPrice`; Lifetime clearly labeled "One-time purchase · Family Sharing included"; Annual shows clear auto-renewal disclosure; Restore Purchases executes `AppStore.sync()` and verifies `transaction.revocationDate == nil`; Terms of Use (Apple Standard EULA) and in-app Privacy Policy sheet are always accessible.
- **Guideline 5.1.1 (Data Privacy & HealthKit):** `NSHealthShareUsageDescription`, `NSHealthUpdateUsageDescription`, and `NSCameraUsageDescription` are localized in `en` and `vi` with plain-language privacy explanations. Zero analytics SDKs; HealthKit data is never used for advertising or sent off-device.
