# CribNote — Baby Feeding, Sleep, Diaper & Growth Tracker (iOS & WidgetKit)

**CribNote** is an ad-free, privacy-first baby tracker for iOS 17+ built entirely with native Apple frameworks (**SwiftUI**, **SwiftData**, **Swift Charts**, **StoreKit 2**, **UserNotifications**, **WidgetKit**) — **zero cloud servers, zero accounts, zero ads, zero external SPM dependencies**.

Built directly from PakTool niche & pain-point research (`data/exports/run_49_baby-tracker.md`) to solve the top 1★–3★ complaints against incumbent baby trackers:
- **1 Baby Free Forever — Zero Sudden Paywall Shock:** Track unlimited Left/Right nursing, bottles (`oz`/`mL`), solids, naps/night sleep, diapers, pumping, and WHO growth percentiles for 1 baby completely free with zero ads.
- **Persistent L/R Breastfeeding & Sleep Timers (Fixes "Stuck on Right Breast"):** `BabyTimerEngine` persists wall-clock timestamps and segment accumulations immediately to App Group `UserDefaults`, letting parents freely start, pause, resume, or switch between **Left** and **Right** anytime without timer drift or locked side state.
- **Age-Aware Wake Windows & WHO 0–24m Curves:** Calculates age-adjusted wake-window sweet spots and interpolates WHO Child Growth Standards (`LMS` Weight, Length, Head Circumference) behind `Swift Charts`.
- **0đ-Server Partner Sync Pack (`.cribnote`) & Pediatrician PDFs:** Optional `$12.99` Pay-Once Lifetime (or `$5.99/yr` Annual) unlocks multi-baby profiles, UUID-deduplicated `.cribnote` Partner Sync Pack sharing via AirDrop/iMessage/Files, print-ready `UIGraphicsPDFRenderer` Pediatrician Visit Summary PDFs, RFC-4180 formula-safe CSV logs, smart feed/nap reminders, and Home & Lock Screen Widgets.

---

## Project Structure

- `Shared/` (`4` files) — `AppConstants`, `L10n` (`en`/`vi`), `BabyEnums`, and `WidgetSnapshot` compiled into both `BabyTracker` and `BabyTrackerWidget`.
- `App/Sources/Core/` (`13` files) — SwiftData models (`BabyProfile`, `FeedingLog`, `SleepSession`, `DiaperLog`, `PumpingLog`, `GrowthMeasurement`), `AppPreferences`, `BabyTimerEngine`, `WHOGrowthCalculator`, `BabyExportSyncService`, `BabyNotificationScheduler`, `CNStoreManager`, and `DemoDataSeeder`.
- `App/Sources/UI/` (`14` files) — Warm Nursery Calm design system, Onboarding, One-Handed Quick-Log Dashboard, Filterable Timeline, Growth & Trends (`Swift Charts`), Honest Paywall, and Settings.
- `WidgetExtension/` (`2` files) — Home Screen (Small & Medium) and Lock Screen (`accessoryCircular` & `accessoryRectangular`) status widgets (`cribnote://`).
- `Tests/` (`4` files) — XCTest suites (`BabyTimerEngineTests`, `WHOGrowthCalculatorTests`, `BabyExportSyncServiceTests`, `BabyNotificationSchedulerTests`) using distinct named in-memory `ModelConfiguration` stores.
- `scripts/generate_project.rb` — Reproducible `BabyTracker.xcodeproj` generator targeting iOS 17.0, Swift 5.0, Automatic Signing (Team `9S62582432`).

---

## macOS Setup, Build & Test

> Note: Code was authored on Ubuntu Linux without Xcode installed. Run project generation and tests on macOS:

```bash
cd baby-tracker-ios
gem install xcodeproj   # if not already installed
ruby scripts/generate_project.rb
open BabyTracker.xcodeproj
```

### Run Unit Tests via CLI (macOS)

```bash
xcodebuild test \
  -project BabyTracker.xcodeproj \
  -scheme BabyTracker \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGN_ALLOWED=NO
```

### Testing Partner Sync (`.cribnote`) & StoreKit 2 Locally
1. Use **"Load Sample Baby & 7-Day Logs"** during onboarding or in Settings to populate a realistic 12-week-old profile (`Maya`) with 7 days of nursing, bottle, sleep, diaper, pumping, and WHO growth logs.
2. In **Settings → Partner Sync Pack**, export a `.cribnote` file and re-import it to verify UUID-deduplicated merging (`0` duplicates).
3. Use `App/Configuration.storekit` (attached to `BabyTracker.xcscheme`) to test `$12.99` Lifetime & `$5.99/yr` Annual purchases and **Restore Purchases** (`AppStore.sync()`).
