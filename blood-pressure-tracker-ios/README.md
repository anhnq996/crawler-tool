# PulseLog — Blood Pressure Tracker (iOS)

**PulseLog** is a calm, ad-free, 100% local-first blood pressure and pulse diary for iOS 17+ built with SwiftUI, SwiftData, Swift Charts, Apple Vision, Apple HealthKit, StoreKit 2, and WidgetKit — with **zero ads, zero mandatory accounts, and zero external SPM dependencies**.

> **Medical Disclaimer:** PulseLog is a personal logbook and companion for validated cuff blood pressure monitors (such as Omron, Beurer, Withings, and A&D). PulseLog **does not** measure blood pressure with your iPhone camera or finger and does not provide medical diagnoses.

---

## Key Features

- **Fast, Senior-Legible Manual Logging:** Large tactile Systolic / Diastolic / Pulse entry with strict physiological validation (`systolic > diastolic`), Arm, Posture, Context Tags, Medication note, and free-form notes.
- **AHA / ACC Classification & Clinical Analytics:** Automatic categorization (`Normal`, `Elevated`, `Stage 1`, `Stage 2`, `Hypertensive Crisis`), 7D/30D/90D/All averages, Morning vs. Evening split, Pulse Pressure, Mean Arterial Pressure (MAP), and Trend Delta.
- **On-Device BP Monitor Camera OCR (Apple Vision):** Scan digital cuff LCDs with full EXIF `CGImagePropertyOrientation` handling, noise stripping, strict `systolic > diastolic` validation, and mandatory user verification so Diastolic and Pulse are never silently swapped.
- **Printable Multi-Page Doctor PDF Report (Pro):** Clinical US Letter summary generated on-device via `UIGraphicsPDFRenderer` with overall/min-max KPIs, Morning vs. Evening averages, AHA category distribution, paginated readings table, and medical disclaimer.
- **Open Exports & Lossless Backup:** Formula-injection-guarded CSV export (Free 30-day / Pro full history) and deduplicated JSON Backup & Restore (Pro).
- **Apple HealthKit Sync (Pro):** Optional on-device two-way sync of blood pressure correlations and heart rate samples.
- **Multi-Profile Family Caregiving (Pro):** Switch cleanly between `Me`, `Mom`, `Dad`, and other family members with independent targets and reports.
- **Reminders & Widgets:** Repeating Morning, Evening, and Medication notifications with `pulselog://log` deep links, plus Home Screen & Lock Screen WidgetKit widgets.
- **Honest StoreKit 2 Pricing:** Pay-Once Lifetime (`pro_lifetime_v1`, `$12.99`, Family Sharing) + optional Annual (`pro_annual_v1`, `$6.99/yr`).
- **Instant Bilingual Support:** Full English (`en`) and Vietnamese (`vi`) localization with live in-app language switching.

---

## macOS Build, Test & Run Instructions

### Prerequisites
- macOS with Xcode 15.4+ / 16+ / 26+ (iOS 17.0+ SDK)
- Ruby `xcodeproj` gem (`gem install xcodeproj` if not already installed)

### 1. Generate the Xcode Project
```bash
cd blood-pressure-tracker-ios
ruby scripts/generate_project.rb
```

This creates `BloodPressureTracker.xcodeproj` with 3 targets (`BloodPressureTracker`, `BloodPressureTrackerWidget`, `BloodPressureTrackerTests`), Automatic Signing for Team `9S62582432`, and a shared scheme pre-linked to `App/Configuration.storekit`.

### 2. Run Unit Tests on Simulator
```bash
xcodebuild test \
  -project BloodPressureTracker.xcodeproj \
  -scheme BloodPressureTracker \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGNING_ALLOWED=NO
```
*(Adjust `name=iPhone 16 Pro` / `iPhone 17 Pro` to match an installed Simulator on your Mac.)*

### 3. Open in Xcode & Run on Physical iPhone
```bash
open BloodPressureTracker.xcodeproj
```
1. Select your physical iPhone as the run destination (Signing is preconfigured with `CODE_SIGN_STYLE = Automatic` and `DEVELOPMENT_TEAM = 9S62582432`).
2. Press **⌘R** to build and launch.
3. Verify:
   - Manual BP logging & live AHA badge updates
   - Monitor Camera OCR (Camera + Photo Library) with explicit confirmation banner
   - Morning / Evening / Medication reminders + `"Send Test Reminder"`
   - StoreKit 2 local test purchases & Restore Purchases via `App/Configuration.storekit`
   - Doctor PDF Report preview & ShareSheet
   - Apple HealthKit read/write sync
   - Home Screen & Lock Screen Widget updates

---

## Project Architecture

See the full design & contract docs:
- [01-product-strategy.md](docs/01-product-strategy.md)
- [02-ux-and-architecture.md](docs/02-ux-and-architecture.md)
- [03-final-plan.md](docs/03-final-plan.md)
