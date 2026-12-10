# CleanRoll — UX & Technical Architecture (`02-ux-and-architecture.md`)

---

## 1. Design Language: Clean Studio Minimalism

- **Aesthetic Inspiration:** Precision studio light-table paired with Apple Photos clarity.
- **Theme Support:** Warm Ivory (`#F8F9FA`) light canvas and Deep Graphite (`#0D0F14`) dark canvas with `#FFFFFF` / `#161A23` elevated cards.
- **Semantic Color Coding:**
  - **Mint Emerald (`#10B981`):** Keep, Best Shot badge, Safe Rescue, Reclaimed Storage.
  - **Vibrant Coral (`#F43F5E`):** Stage for deletion, Review Bin floating pill.
  - **Royal Indigo (`#4F46E5`):** Primary actions, Pro accent, used storage arc.
  - **Amber Gold (`#F59E0B`):** Blurry shots & daily quota notice.
  - **Sky Cyan (`#0EA5E9`):** Screenshots.

---

## 2. Information Architecture (4 Tabs + Safe Review Bin & Modals)

1. **`Dashboard` Tab (`StorageDashboardView`)**
   - Circular storage utilization ring showing Used, Free, and Reclaimable GB/MB.
   - Live chunked scan progress card with Cancel & Rescan controls.
   - 5 tappable cleanup opportunity cards (Exact Duplicates, Similar Bursts, Blurry Shots, Screenshots, Large Videos).
   - Lifetime Reclaimed & Daily Free Quota cards (`50/day` or `Unlimited`).
2. **`Smart Clean` Tab (`SmartCleanView`)**
   - Segmented horizontal category bar across all 5 cleanup categories.
   - Large tap-to-zoom cluster comparison cards (`152×176pt`) with green **Best** badge, per-cluster **Keep Best** & **Stage All** actions, and Pro **Auto-Mark All** banner.
   - `FullResComparisonSheetView`: pinch-to-zoom single full-resolution view + Pro **Side-by-Side Loupe** synchronized zoom & sharpness inspector.
   - `VideoCompressionSheetView`: local `AVAssetExportSession` compression (`Medium`, `720p`, `1080p`) for large videos (`>= 20 MB`).
3. **`Swipe` Tab (`SwipeDeclutterView`)**
   - Interactive drag-gesture card stack (Swipe Right = Keep, Swipe Left = Stage to Review Bin, Tap = Details, Free Undo button).
   - Filters by Category (`All`, `Duplicates & Similar`, `Blurry Shots`, `Screenshots`) and Month (`yyyy-MM`) + live MB staged counter.
4. **`Settings` Tab (`SettingsView`)**
   - Membership card, Restore Purchases, Manage Apple Subscriptions.
   - Sensitivity preset (`Strict` / `Balanced` / `Broad`), Protect Favorited Photos toggle, Haptic Feedback toggle, Demo Library toggle.
   - Live Language Picker (`System Default`, `English`, `Tiếng Việt`).
   - Cleaning History list, formula-safe CSV export, deduplicated JSON backup/restore, and Local-Only Privacy Policy sheet.
5. **Floating `ReviewBinSheetView` (`cleanroll://bin`)**
   - Always-free Rescue / Rescue All buttons, daily free quota indicator (offering "Clean First N Free Items" without holding items hostage), and single confirmed deletion trigger into Apple Photos' 30-day *Recently Deleted* album.

---

## 3. On-Device Computer Vision & Memory Architecture

- **Memory-Bounded Scanning (`PhotoLibraryScanner`):**
  - Iterates `PHAsset` identifiers in chunks of `40` items inside `autoreleasepool` on background `Task.detached`, fetching only `128×128` thumbnails with `isNetworkAccessAllowed = false`.
  - Releases raw pixel buffers immediately after computing 64-bit `dHash` and Laplacian variance; UI thumbnails use a capped `NSCache` (`140` entries / `24 MB`).
- **64-bit Perceptual dHash + Vision Feature Prints (`PerceptualHashService`):**
  - Downsamples `CGImage` to `9×8` 8-bit grayscale and encodes horizontal luminance gradients into `UInt64`, plus `VNGenerateImageFeaturePrintRequest` neural similarity helpers.
- **Laplacian Sharpness Estimator (`BlurDetectorService`):**
  - Computes 4-neighbor discrete Laplacian variance on a bounded `<= 160px` grayscale buffer and maps it monotonically onto `0...100%` sharpness.
- **Union-Find Clustering (`DuplicateClusterEngine`):**
  - Uses multi-index 16-bit & 8-bit hash bands + chronological burst windowing with Disjoint-Set union to prevent `O(N^2)` slowdowns on large libraries.
  - Deterministic Best-Shot scorer: `isFavorite > sharpnessScore > pixelCount > fileSizeBytes > creationDate > id`.
