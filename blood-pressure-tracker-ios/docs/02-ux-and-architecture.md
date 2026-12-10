# 02 — UX Design System & Technical Architecture Blueprint: PulseLog

**App:** **PulseLog** (`BloodPressureTracker`)  
**Target Platform:** iOS 17.0+ · Swift 5.0 (`SWIFT_VERSION = 5.0`) · 100% Native Apple Frameworks (Zero External SPM Dependencies)

---

## 1. Visual Design System (Clinical Calm & Senior-Legible Aesthetic)

### 1.1 Design Principles
1. **Clinical Calm Over Alarmist Clutter:** Patients often check blood pressure when already anxious ("white-coat anxiety"). Use airy neutral surfaces, clear `1pt` hairline borders, generous spacing (`16pt`–`20pt`), and steady clinical typography.
2. **Senior-Legible Hierarchy & Dynamic Type:** Primary blood pressure readings (`124/78`) use bold rounded tabular figures (`monospacedDigit`) with generous hit targets (`>= 44×44pt`) and clear high-contrast labels—never rely on color alone (always pair color with an AHA category badge + SF Symbol icon).
3. **Zero Friction Daily Logging:** Opening the app or tapping the widget jumps straight to 3 oversized tactile inputs (`SYS`, `DIA`, `PUL`) with `@FocusState` focus chaining, interactive keyboard dismissal (`.scrollDismissesKeyboard(.interactively)`), and an explicit keyboard toolbar **`Done`** button.
4. **Honest Clinical Signposting:** Every AHA/ACC category pill uses standardized clinical thresholds (`Normal`, `Elevated`, `Stage 1`, `Stage 2`, `Crisis`) and pairs crisis readings (`>180` or `>120`) with calm, unmistakable guidance.

### 1.2 Adaptive Color Palette (`ThemeColors.swift`)

| Semantic Token | Light Mode | Dark Mode | Usage |
|---|---|---|---|
| `bgPrimary` | `#F5F7FA` | `#0B0F17` | Root screen canvas |
| `bgElevated` | `#FFFFFF` | `#151B26` | Elevated cards, list rows, sheets |
| `bgSubtle` | `#EAEFF5` | `#1F2735` | Segmented pills, filter chips, input wells |
| `hairlineBorder` | `#0F172A` @ 8% | `#FFFFFF` @ 11% | Subtle `1pt` card dividers |
| `textPrimary` | `#0F172A` | `#F8FAFC` | Primary readings, headings |
| `textSecondary` | `#475569` | `#94A3B8` | Subtitles, timestamps, arm/posture metadata |
| `textTertiary` | `#64748B` | `#94A3B8` @ 80% | Disclaimers, units, footers |
| `brandPrimary` | `#1D4ED8` | `#60A5FA` | Primary CTAs, active tabs, accents |
| `brandTint` | `#EFF6FF` | `#1E3A8A` @ 30% | Selected chips, Pro accent backgrounds |
| `bpNormal` | `#15803D` | `#4ADE80` | AHA Normal (`<120 / <80`) |
| `bpElevated` | `#A16207` | `#FACC15` | AHA Elevated (`120–129 / <80`) |
| `bpStage1` | `#C2410C` | `#FB923C` | AHA Stage 1 (`130–139 / 80–89`) |
| `bpStage2` | `#DC2626` | `#F87171` | AHA Stage 2 (`≥140 / ≥90`) |
| `bpCrisis` | `#991B1B` | `#EF4444` | AHA Crisis (`>180 / >120`) |

### 1.3 Typography & Accessibility
- **Hero BP Reading:** `.system(size: 44, weight: .bold, design: .rounded)` + `.monospacedDigit()` + `.minimumScaleFactor(0.7)`.
- **Large Input Fields:** `.system(size: 32, weight: .bold, design: .rounded)` + `.monospacedDigit()`, `.numberPad` with keyboard toolbar `Done` button.
- **Body & Controls:** Dynamic Type native styles (`.headline`, `.body`, `.subheadline`, `.caption`), `lineLimit(2)` + `.minimumScaleFactor(0.85)` so Vietnamese (`vi`) strings (+20–30% longer) never clip.

---

## 2. Screen-by-Screen UX Flow

### 2.1 Onboarding (`OnboardingFlowView`) — 3 Calm Steps, Zero Forced Login
1. **Welcome & Medical Companion Clarity:** Introduces PulseLog's privacy-first promise (zero ads, zero accounts, 100% on-device) and displays a prominent, honest **Medical Companion Card** explaining that PulseLog logs readings from a physical blood pressure cuff and **does not** measure blood pressure with your iPhone camera or finger.
2. **Smart Capture & Doctor Reports:** Highlights 1-tap manual logging, on-device BP Monitor Camera OCR, and printable multi-page Doctor PDF reports.
3. **Quick Personal Setup:**
   - Optional morning (`8:00 AM`) / evening (`8:00 PM`) reminder toggle (requests notification permission only when toggled ON).
   - Optional Apple HealthKit info note (can enable anytime in Settings with Pro).
   - Primary CTA **"Start Tracking"** + secondary subtle button **"Explore with Sample Data"** (calls `DemoDataSeeder.seedIfNeeded` and syncs snapshot).

### 2.2 Main Navigation (`MainTabView`)
4-tab `TabView` + persistent quick-log `+` button and deep-link routing via `AppRouter`:
1. **Today (`DashboardView`)**:
   - Top profile switcher pill (`Me`, `Mom`, `Dad` — Pro multi-profile) + `+ Log` button.
   - **Latest Reading Hero Card:** Large `SYS / DIA mmHg`, Pulse `bpm`, AHA `BPCategoryBadge`, timestamp, arm/posture tags, and Crisis guidance banner if `.crisis`.
   - **Quick Actions Strip:** `"Log Reading"` (Manual) + `"Scan Monitor"` (Camera OCR).
   - **7-Day Summary Grid:** 7-Day Average card (`SYS/DIA`, category pill), Morning vs. Evening comparison card, Pulse Pressure & MAP card.
   - **Recent Readings Preview:** Last 5 entries with tap-to-inspect detail/edit.
2. **Trends (`TrendsView`)**:
   - Range picker (`7D`, `30D`, `90D (Pro)`, `All (Pro)`).
   - **Swift Charts Systolic/Diastolic Trend Chart:** Dual-series `LineMark` + `PointMark` with reference bands (`120` / `80` guidelines) over `BPPeriodSummary.dailyPoints`.
   - **AHA Category Distribution:** Color-coded horizontal breakdown bars with counts & percentages.
   - **Morning vs. Evening Split Card:** Side-by-side averages + morning surge indicator.
   - **Hemodynamics Card:** Average Pulse Pressure (`SYS - DIA`), Mean Arterial Pressure (`MAP`), and Period Trend Delta.
3. **History & Report (`HistoryExportView`)**:
   - Prominent **1-Tap Doctor PDF Report** card (Pro gated cleanly with preview/upgrade sheet; generates via `BPExportService.writeDoctorPDFFile` and opens ShareSheet / PDF preview).
   - Filter bar: Category chips (`All`, `Normal`, `Elevated`, `Stage 1`, `Stage 2`, `Crisis`) + Search notes/medication.
   - Grouped chronological readings list (Free tier shows last 30 days + respectful banner showing count of older readings preserved on-device and unlocked with Pro).
   - Tap reading → Detail / Edit sheet; Swipe trailing → Delete (with immediate fresh SwiftData sync via `BPSyncService`).
   - Quick Export menu: Doctor PDF Report (Pro), CSV Export (Free 30d / Pro All), JSON Backup & Restore (Pro).
4. **Settings (`SettingsView`)**:
   - **PulseLog Pro Card:** Free state (`"Unlock Lifetime Pro — Pay Once"`) or Active Pro badge + Restore Purchases (`"No account needed · Linked to Apple ID"`).
   - **Profiles Manager:** Switch, add, rename, or set targets (`120/80`) for `Me`, `Mom`, `Dad` (Pro unlocks >1 profile).
   - **Reminders:** Morning BP, Evening BP, Medication toggles + time pickers + `"Send Test Reminder"` (with Open Settings alert if denied).
   - **Apple HealthKit:** Sync toggle (Pro), `"Sync Now"` action, last-synced timestamp, graceful message when Health data is unavailable (e.g. iPad).
   - **Data & Backup:** Doctor PDF Report, CSV Export, JSON Backup, JSON Restore (`fileImporter`), Load Sample Data (checks returned inserted count so no false alert!), Delete All Data (with confirmation).
   - **Preferences & Legal:** In-App Language Picker (`System Default`, `English`, `Tiếng Việt`), Default Arm & Posture, Privacy Policy & Medical Disclaimer sheet, Support email (`mailto:` with clipboard fallback if Mail isn't configured), AHA Guidelines link (`SafariView` with strict `http`/`https` host check).

### 2.3 Quick Log & Monitor OCR Sheet (`LogReadingSheetView`)
- **Manual Entry Mode (default):**
  - 3 oversized numeric boxes (`Systolic`, `Diastolic`, `Pulse (Optional)`) using `@FocusState`, `.numberPad`, and keyboard toolbar `Done` button.
  - Strict validation via `BPFormatting.parseStrictPositiveInt` & `BPFormatting.isValidBloodPressure`: never silently saves `0` or swapped `systolic <= diastolic`; displays clear inline validation message.
  - Live AHA `BPCategoryBadge` preview updating as you type.
  - Date/Time picker, Arm picker, Posture picker, Context Tags wrap grid, Medication Note, and Notes.
- **Monitor OCR Mode (Camera + PhotosPicker):**
  - Checks `AVCaptureDevice.authorizationStatus(for: .video)` before opening camera; if `.denied`/`.restricted`, shows an alert with an `"Open Settings"` button.
  - Maps `UIImage.Orientation` → `CGImagePropertyOrientation` before calling `BPMonitorOCRService.shared.scanMonitor(from:orientation:preferredLanguages:)`.
  - **Mandatory Confirmation Banner:** Populates Systolic, Diastolic, and Pulse fields and displays a clear verification banner (highlighting any parser warnings & confidence) so the user verifies numbers against their cuff screen before tapping Save—eliminating swapped Diastolic/Pulse errors!

---

## 3. Technical Architecture & Folder Layout

```text
blood-pressure-tracker-ios/
├── README.md
├── .gitignore
├── docs/
│   ├── 01-product-strategy.md
│   ├── 02-ux-and-architecture.md
│   ├── 03-final-plan.md
│   └── 05-code-audit.md                     # Owned by @bp-auditor
├── scripts/
│   └── generate_project.rb                  # Deterministic Ruby xcodeproj generator
├── Shared/                                  # Compiled into BOTH App & WidgetExtension
│   ├── AppConstants.swift
│   ├── BPCategory.swift
│   ├── BPFormatting.swift
│   ├── L10n.swift
│   └── WidgetSnapshot.swift
├── App/
│   ├── Info.plist
│   ├── BloodPressureTracker.entitlements
│   ├── Configuration.storekit
│   ├── Resources/
│   │   ├── Assets.xcassets/
│   │   │   ├── Contents.json
│   │   │   ├── AccentColor.colorset/Contents.json
│   │   │   └── AppIcon.appiconset/Contents.json (+ Light/Dark/Tinted 1024px PNGs)
│   │   ├── InfoPlist.xcstrings
│   │   └── Localizable.xcstrings
│   └── Sources/
│       ├── Core/                            # Owned by @bp-architect-core
│       │   ├── Models/
│       │   │   ├── BPEnums.swift
│       │   │   ├── BPProfile.swift
│       │   │   └── BPReading.swift
│       │   ├── Services/
│       │   │   ├── BPAnalytics.swift
│       │   │   ├── BPExportService.swift
│       │   │   ├── BPMonitorOCRService.swift
│       │   │   ├── BPNotificationScheduler.swift
│       │   │   ├── BPReadingParser.swift
│       │   │   ├── BPStoreManager.swift
│       │   │   ├── DemoDataSeeder.swift
│       │   │   └── HealthKitSyncService.swift
│       │   └── State/
│       │       └── AppPreferences.swift
│       └── UI/                              # Owned by @bp-ui
│           ├── PulseLogApp.swift
│           ├── DesignSystem/
│           │   ├── ThemeColors.swift
│           │   ├── Typography.swift
│           │   ├── CardSurface.swift
│           │   ├── BPCategoryBadge.swift
│           │   ├── HapticEngine.swift
│           │   └── UIHelpers.swift
│           └── Screens/
│               ├── MainTabView.swift
│               ├── Onboarding/OnboardingFlowView.swift
│               ├── Dashboard/DashboardView.swift
│               ├── Log/LogReadingSheetView.swift
│               ├── Trends/TrendsView.swift
│               ├── History/HistoryExportView.swift
│               ├── Paywall/PaywallView.swift
│               └── Settings/SettingsView.swift
├── WidgetExtension/                         # Owned by @bp-ui
│   ├── Info.plist
│   ├── WidgetExtension.entitlements
│   └── Sources/
│       ├── PulseLogWidgetBundle.swift
│       └── LatestReadingWidget.swift
└── Tests/                                   # Owned by @bp-architect-core
    ├── BPAnalyticsTests.swift
    ├── BPExportServiceTests.swift
    ├── BPNotificationSchedulerTests.swift
    └── BPReadingParserTests.swift
```

---

## 4. Key Architectural Decisions & Real-Device Safeguards

1. **CloudKit-Ready SwiftData Models (Zero `@Attribute(.unique)`):** Both `BPProfile` and `BPReading` provide default values for every stored property so iCloud sync can be toggled on cleanly in v1.1 without breaking existing databases.
2. **Fresh-Fetch Widget & Reminder Sync (`BPSyncService`):** Never syncs SwiftUI's potentially stale `@Query` array right after a mutation. `BPSyncService` always fetches fresh `BPReading` and `BPProfile` records from `ModelContext`, cancels any in-flight reschedule `Task`, writes `WidgetSnapshot` via `WidgetSnapshotStore.save(...)`, and calls `WidgetCenter.shared.reloadAllTimelines()`.
3. **EXIF-Aware Vision OCR (`CGImagePropertyOrientation`):** `BPMonitorOCRService` accepts explicit `orientation: CGImagePropertyOrientation`, avoiding sideways 90°-rotated OCR failures on physical iPhone camera captures.
4. **HealthKit Authorization Safety:** Requests authorization strictly on `HKQuantityType` identifiers (`.bloodPressureSystolic`, `.bloodPressureDiastolic`, `.heartRate`)—never passing `HKCorrelationType(.bloodPressure)` to `requestAuthorization`, which triggers an uncatchable HealthKit exception on real iOS devices.
5. **Native StoreKit 2 (Zero SPM Bloat):** Eliminates third-party SDK setup friction, supports Xcode local testing via `App/Configuration.storekit`, verifies `transaction.revocationDate == nil`, and calls `AppStore.sync()` during Restore Purchases.
6. **Thread-Safe Date Formatting & CSV Security:** Every CSV/JSON export creates a fresh `ISO8601DateFormatter` per call (no shared mutable static formatter) and guards text fields against Excel/Sheets formula injection (`=`, `+`, `-`, `@`).
