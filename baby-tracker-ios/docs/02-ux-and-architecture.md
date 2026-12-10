# CribNote — UX & Technical Architecture (`02-ux-and-architecture.md`)

---

## 1. Design Language: Warm Nursery Calm

- **Adaptive Daylight & 3 AM Night Nursery Palette (`ThemeColors`):**
  - **Night Nursery Dark Mode:** Low-glare `#0F1419` canvas, `#182028` cards, `#212B36` elevated buttons so parents checking a feed at 3 AM never get blinded.
  - **Daylight Cream Mode:** Warm cream `#FBF9F6` canvas with crisp `#FFFFFF` cards.
  - **Semantic Domain Accents:** Sage-Teal `#0D9488` primary, Warm Amber `#D97706` feeding, Indigo `#6366F1` sleep, Sky `#0284C7` diaper hydration, Soft Rose `#EC4899` pumping, Emerald `#10B981` WHO growth.

---

## 2. Information Architecture (4 Tabs + Quick-Log Modals)

1. **`Today` Tab (`DashboardView`)**
   - Active Baby Switcher pill with age (`3m 0d`, `6w 2d`).
   - **Persistent Breastfeeding Timer Card:** Side-by-side **Left (`L`)** and **Right (`R`)** buttons driven by `TimelineView(.periodic(from: .now, by: 1))` against wall-clock `Date` offsets (`BabyTimerEngine`). Tapping an active side pauses it; tapping the opposite side banks the running segment and starts the other side immediately; tapping **Next** toggles next-side recommendation freely.
   - **Sleep Tracker Card:** 1-tap **Start Nap** / **Start Night**, Nap↔Night switcher while active, Pause/Resume, **Wake & Save**.
   - **1-Tap Quick-Log Strip:** **Bottle** (`oz`/`mL` presets), **Wet**, **Dirty**, **Mixed** (1-tap save with immediate Undo banner), **Pump**.
   - **Wake Window & Last Feed Card:** Age-aware AAP wake-window progress bar + countdown + last feed summary.
   - **Today at a Glance Grid:** Feeds, Sleep hours (Nap + Night), Diapers (`Wet / Dirty`), Pumped volume.
2. **`Timeline` Tab (`TimelineLogView`)**
   - Chronological day-grouped feed (`All`, `Feeding`, `Sleep`, `Diaper`, `Pumping`, `Growth`) with swipe-to-delete and manual past-entry logging.
3. **`Growth` Tab (`TrendsGrowthView`)**
   - `7 Days` / `14 Days` toggle, `Swift Charts` stacked Nap/Night sleep bar chart, Feeds/Day bar chart, interactive **WHO 0–24m Growth Percentile Curves** (`Weight`, `Length`, `Head Circumference` with `P3`, `P50`, `P97` reference bands), and 1-tap **Pediatrician Visit Summary PDF** export.
4. **`Settings` Tab (`SettingsView`)**
   - Pro status & `AppStore.sync()` Restore Purchases, multi-baby management, **Partner Sync Pack (`.cribnote`)** export/import merge, Pediatrician PDF / CSV / JSON backups, smart `UserNotifications` reminders, `oz`/`mL` & `Imperial`/`Metric` units, in-app `en`/`vi` language switcher, Sample Data seeder, and Reset All Data.

---

## 3. Core Architecture & Data Safety

- **SwiftData Schema (`6` `@Model` entities):** `BabyProfile` cascades (`deleteRule: .cascade`) to `FeedingLog`, `SleepSession`, `DiaperLog`, `PumpingLog`, and `GrowthMeasurement`. Zero `@Attribute(.unique)` and default values on all stored fields.
- **Persistent Timer State Machine (`BabyTimerEngine`):** Stores `PersistedNursingState`, `PersistedSleepState`, and `nextRecommendedSideByBaby` in App Group `UserDefaults` (`group.com.helpfulbench.babytracker`), computing live durations from `Date()` deltas so timers survive backgrounding and app kills cleanly.
- **WHO LMS Percentile Engine (`WHOGrowthCalculator`):** Interpolates WHO 0–24 month Boys/Girls LMS parameters (`L`, `M`, `S`) to compute Z-scores, percentiles (`0.1–99.9`), and `P3`/`P15`/`P50`/`P85`/`P97` curve bands.
- **Partner Sync Pack (`.cribnote`) & Exports (`BabyExportSyncService`):**
  - `.cribnote` JSON archive deduplicates babies and all 5 log types by `UUID` and resolves edits deterministically via `incoming.updatedAt > existing.updatedAt`.
  - PDF rendering uses `UIGraphicsPDFRenderer` (`612×792` US Letter) with daily sleep bar chart, WHO growth table, and paginated care logs.
  - CSV escaping protects all text columns against formula injection (`=`, `+`, `-`, `@`, `\t`, `\r` raw and whitespace-trimmed) with per-call `ISO8601DateFormatter`.
- **StoreKit 2 & WidgetKit Isolation:** `CNStoreManager` checks `Transaction.currentEntitlements` (`revocationDate == nil` + expiration) and `AppStore.sync()`; `BabyTrackerWidget` imports only Apple frameworks + `Shared/` symbols and uses `Color.clear` for Lock Screen accessory backgrounds.
