# 02 — UX Design System & Technical Architecture Blueprint

**App:** **ClosetCraft** (`com.helpfulbench.outfitplanner`)  
**Target:** iOS 17.0+ · Swift 5.0 · SwiftUI · SwiftData · Vision · CoreImage · StoreKit 2 · WidgetKit · Swift Charts  

---

## 1. Visual Design System (Editorial Minimalist Wardrobe)

### 1.1 Aesthetic Principles
1. **Warm Editorial Gallery:** Clothes should look like a curated lookbook, not a cluttered spreadsheet. Pair warm alabaster/stone canvases with crisp cutout garment PNGs on soft elevated cards.
2. **Zero Social Noise:** No likes, comments, feeds, or influencer banners. Every pixel serves your own closet, outfits, calendar, or packing list.
3. **Tactile & Direct Manipulation:** The Outfit Canvas feels fluid and predictable — dragging, pinching, rotating, and layering garments commits normalized coordinates cleanly without ever snapping back.
4. **Adaptive Light & Dark Mode:** High-contrast typography (`>= 4.5:1` WCAG AA) with warm terracotta editorial accents (`#9A4D32` light / `#E09172` dark).

### 1.2 Semantic Color Tokens (`ThemeColors.swift`)

| Token | Light Mode | Dark Mode | Usage |
|---|---|---|---|
| `bgPrimary` | `#FAF8F5` | `#11100F` | Root canvas background (warm paper / espresso charcoal) |
| `bgElevated` | `#FFFFFF` | `#1C1A18` | Garment cards, studio canvas card, sheets |
| `bgSubtle` | `#F1ECE6` | `#272421` | Search fields, filter pills, garment cutout stage |
| `hairlineBorder` | `#1C1917` @ `8%` | `#FFFFFF` @ `10%` | `1pt` crisp card borders |
| `textPrimary` | `#1C1917` | `#F7F4EF` | Titles, garment names, hero metrics |
| `textSecondary` | `#57534E` | `#A8A29E` | Brands, seasons, metadata |
| `textTertiary` | `#78716C` | `#78716C` | Captions, wear timestamps |
| `accentPrimary` | `#9A4D32` | `#E09172` | Primary CTAs, active chips, selected tab |
| `accentTint` | `#F8EBE6` | `#4A2518` @ `45%` | Active filter pill fills, Pro highlight |
| `statusClean` | `#2F6F4E` | `#63B58A` | Best cost-per-wear, packed progress |
| `statusLaundry` | `#B45309` | `#F59E0B` | Laundry basket badge |
| `statusUnworn` | `#9F1239` | `#FB7185` | Neglected / unworn garment alert |

### 1.3 Navigation & 4-Tab Information Architecture (`MainTabView`)
1. **Closet (`tshirt.fill`)** — Search, category chips (`All`, `Tops`, `Bottoms`, `Dresses`, `Outerwear`, `Shoes`, `Accessories`), season/color/tag/laundry filters, 2-column cutout grid, quick laundry toggle, `+` Add Garment.
2. **Outfits (`square.stack.3d.up.fill`)** — Saved Outfits gallery, **Smart Outfit Suggester** (Pin/Lock garments + Include Accessories toggle + Season/Occasion picker + Shuffle), and **Interactive Outfit Canvas Editor** (drag/scale/rotate/bring-to-front with zero snap-back).
3. **Plan (`calendar`)** — Segmented switch between **Wear Calendar** (monthly grid + multi-outfit-per-day time slots + 1-tap "Wear Today" updating wear counts) and **Trip Packing Lists** (build trip from outfits → auto-deduplicated garment checklist + extra travel essentials + live progress bar).
4. **Insights (`chart.bar.fill`)** — Total Closet Value, Best Cost-Per-Wear leaderboard, Unworn/Neglected pieces alert, Swift Charts Category & Color distribution, plus top-right Settings gear button (`SettingsView`: Morning reminder time, Language `en`/`vi`, Currency, Load Demo Closet, CSV Export, JSON Backup/Restore, Automatic Local Snapshot recovery, Privacy Policy).

---

## 2. System & Data Architecture

### 2.1 Target & Module Structure
- **`Shared/`** (compiled into BOTH `OutfitPlanner` App and `OutfitPlannerWidget` Extension):
  - `AppConstants.swift` — Bundle IDs, App Group (`group.com.helpfulbench.outfitplanner`), URL scheme (`closetcraft`), product IDs (`pro_lifetime_v1`, `pro_annual_v1`), free tier caps (`60` items / `25` outfits), deep link URL helpers.
  - `L10n.swift` — Instant in-app localization (`system`, `en`, `vi`) persisted across standard + App Group `UserDefaults`.
  - `CurrencyFormatting.swift` — Zero-decimal-aware currency formatter + strict decimal parser rejecting invalid inputs cleanly instead of silently saving `0`.
  - `WidgetSnapshot.swift` — Codable snapshot (`WidgetSnapshot`, `WidgetPlannedOutfit`, `WidgetGarmentThumb`) + `WidgetSnapshotStore` backed by App Group `UserDefaults` and shared thumbnail directory.
- **`App/Sources/Core/Models/`**:
  - `WardrobeEnums.swift` — `ClothingCategory`, `AccessoryType`, `Season`, `Occasion`, `OutfitTimeSlot`, `WardrobeColor` (with RGB distance & color-harmony scoring).
  - `CanvasLayerPlacement.swift` — Normalized `(0.05...0.95)` coordinates, clamped scale `(0.35...2.5)`, normalized rotation `(-180...180)`, `zIndex`, gesture delta commit helpers, and aesthetic `defaultLayout(for:)`.
  - `ClothingItem.swift` — SwiftData `@Model` (CloudKit-ready, zero `@Attribute(.unique)`, JSON-backed arrays for `seasons`, `occasions`, and `customTags` so tags never vanish).
  - `OutfitCombination.swift` — SwiftData `@Model` with JSON-backed `itemIDs` and `[CanvasLayerPlacement]`.
  - `OutfitLogEntry.swift` — SwiftData `@Model` supporting multiple entries per calendar day (`dayKey` + `timeSlot`).
  - `PackingList.swift` — SwiftData `@Model` referencing `outfitIDs`, `packedItemIDs`, and `[PackingExtraItem]`.
- **`App/Sources/Core/State/`**:
  - `AppPreferences.swift` — `@MainActor @Observable` preferences persisted in App Group `UserDefaults`.
- **`App/Sources/Core/Services/`**:
  - `ClosetImageStorage.swift` — Atomic PNG file storage inside App Group container (with Application Support fallback) so both Main App and Widget read crisp thumbnails without bloating SwiftData SQLite blobs.
  - `GarmentImageService.swift` — On-device iOS 17 Vision `VNGenerateForegroundInstanceMaskRequest` honoring `CGImagePropertyOrientation` (mapped from `UIImage.Orientation`), graceful fallback, and dominant `WardrobeColor` extractor.
  - `OutfitSuggestionEngine.swift` — Deterministic scorer combining season, occasion, color harmony, clean status (`!isInLaundry`), least-recently-worn rotation bias, `pinnedItemIDs`, and `includeAccessories` (distinct `AccessoryType` selection).
  - `WardrobeAnalyticsService.swift` — Total value, Cost-Per-Wear leaderboards, unworn/neglected alerts, category/color charts data, trip packing item deduplication & versatility counts, wear-count reconciliation.
  - `ClosetBackupService.swift` — Lossless JSON backup/restore (per-call `ISO8601DateFormatter`, ID deduplication, corrupt-entry sanitization), formula-safe CSV export (`=`, `+`, `-`, `@` guarded), and automatic rotating local snapshot recovery.
  - `ClosetNotificationScheduler.swift` — Daily repeating morning outfit reminder (`closetcraft://today` deep link) + test notification, localized via `L10n.tr(...)` and `L10n.activeLocale`.
  - `ClosetStoreManager.swift` — Pure native **StoreKit 2** (`@MainActor @Observable`) with `Transaction.updates` listener, `AppStore.sync()` + `transaction.revocationDate == nil` verification in restore, deterministic fallback packages, and Free-tier gate helpers.
  - `DemoDataSeeder.swift` — Generates 12 vector/SF-Symbol flat-lay PNG garments (including Accessories), 3 styled outfits, 3 wear logs (2 on the same day), and 1 trip packing list; returns exact inserted item count.

### 2.2 Real-Device Reliability Rules (Applied from Day 1)
1. **EXIF Orientation Safety:** Every camera/library photo maps `UIImage.Orientation` → `CGImagePropertyOrientation` before calling `VNImageRequestHandler(cgImage:orientation:)`.
2. **Fresh SwiftData Reads for Sync:** `ClosetSyncService` always queries `ModelContext` freshly instead of trusting a potentially stale SwiftUI `@Query` array right after a delete/import/seed, and cancels overlapping async notification tasks.
3. **Zero Snap-Back Canvas:** Gestures track transient drag/scale/rotation deltas separately in view state and commit via `CanvasLayerPlacement.applyTranslation(...)` / `applyScale(...)` / `applyRotation(...)` on `.onEnded`, immediately updating `outfit.updatePlacement(...)` and saving `ModelContext`.
4. **Foreground Notifications & Deep Links:** `ClosetCraftApp` attaches a `UNUserNotificationCenterDelegate` returning `[.banner, .sound, .badge]` in foreground and routing `closetcraft://` URLs via `AppRouter`.
5. **Safe Numeric Entry:** Price inputs use `CurrencyFormatting.parseDecimal(_:locale:)` with `@FocusState`, `.scrollDismissesKeyboard(.interactively)`, and a keyboard `Done` toolbar button.
6. **Automatic Local Snapshots:** Mutations periodically persist an atomic JSON snapshot (`ClosetBackupService.saveAutomaticLocalSnapshot(...)`) so wardrobe data is recoverable even after unexpected store issues.
