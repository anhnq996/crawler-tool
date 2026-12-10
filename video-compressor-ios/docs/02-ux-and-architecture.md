# ClipSlim — UX & Technical Architecture (`02-ux-and-architecture.md`)

---

## 1. Design Language: Studio Compression Utility

- **Visual Direction:** Clean darkroom / studio compression utility aesthetic combining high-contrast Indigo (`#4F46E5`) & Cyan (`#38BDF8`) accents with crisp before/after size badges (`Emerald #10B981` for storage saved, `Amber #F59E0B` for custom targets).
- **Simulator-Ready Experience:** Every compression flow works cleanly inside the iOS Simulator via `SampleVideoGenerator`, which renders a real 3-second `1280×720` H.264 `.mp4` locally using `AVAssetWriter` + `CVPixelBufferPool` so testers can run real `AVAssetReader` + `AVAssetWriter` transcoding without importing personal videos.

---

## 2. Information Architecture (4 Tabs + Modal Sheets)

1. **`Compress` Tab (`SingleCompressView`)**
   - `PhotosPicker` single-movie selector (`ImportedMovieFile` `FileRepresentation` copying securely to temp storage) + **Generate Simulator Sample Video** action.
   - Live Inspection Card: file name, duration, resolution (`W×H`), source codec, original file size, plus estimated output size & savings percentage computed via `BitrateCalculator`.
   - 5 Presets: `Balanced HEVC`, `Discord < 10 MB`, `WhatsApp < 16 MB`, `Email < 25 MB` (all Free), and `Custom Target MB` (`2–500 MB` slider + Codec/Resolution/FPS selectors, Pro).
   - Real-time linear progress bar, Cancel button, and Before/After summary card with **Save to Photos** (`PHAssetChangeRequest`), **Share** (`ShareSheet` with temp cleanup), and automatic `CompressionJobRecord` persistence + widget sync.
2. **`Batch` Tab (`BatchCompressView`)**
   - Pro Batch Queue supporting multi-select `PhotosPicker` or multi-clip sample generation.
   - Per-item inspection, progress tracking, sequential compression orchestration, cancel support, and cumulative MB saved summary.
3. **`History` Tab (`CompressionHistoryView`)**
   - KPI summary cards: Total Storage Saved, Total Compressed Videos, Average Size Reduction %.
   - Swift `Charts` storage-saved bar chart grouped by recent jobs/days.
   - Chronological job list with preset/codec badges, before → after sizes, and swipe-to-delete.
4. **`Settings` Tab (`SettingsView`)**
   - Membership card (`VCStoreManager` status + Upgrade / Restore Purchases / Manage Subscriptions).
   - Default Compression Preferences: Preserve Metadata (GPS & Creation Date), Clean Audio Bitrate (`96 kbps` vs `128 kbps`), Auto-Save to Photos, Haptics.
   - In-app instant Language Picker (`System`, `English`, `Tiếng Việt`).
   - Seed Demo History (`DemoDataSeeder`), CSV Export (formula-injection escaped), JSON Backup Export & Import, Reset All Data, and Local Privacy Policy sheet.

---

## 3. Core Transcoding & Bitrate Engineering

### `BitrateCalculator`
- **Even-Dimension Alignment:** Hardware H.264 and HEVC encoders require positive even width and height (`% 2 == 0`). `BitrateCalculator.alignedDimensions(sourceWidth:sourceHeight:scaleOption:)` scales proportionally by long edge without ever upscaling small inputs and aligns both axes to positive multiples of 2.
- **Target Size Bitrate Math:** Converts nominal MB limits with a `0.93` container/muxing safety factor (`targetBytes = targetMB * 1_000_000 * 0.93`) minus audio bitrate (`128 kbps` or `96 kbps`), clamped above `150 kbps` (`minVideoBitrateBps`) and capped below `85%` of source video bitrate so small inputs never inflate after compression.

### `VideoCompressionEngine`
- **Orientation-Safe Composition:** Builds an explicit `AVMutableVideoComposition` transforming `naturalSize` by `preferredTransform`, translating the bounding box back to `(0, 0)`, and scaling to `alignedSize` — preventing rotated or cropped portrait iPhone videos.
- **Thread-Safe Async Pumping:** Uses `AVAssetReaderVideoCompositionOutput` + optional `AVAssetReaderAudioMixOutput` (44.1 kHz stereo PCM) piped into `AVAssetWriter` (`shouldOptimizeForNetworkUse = true`) on a single serial `DispatchQueue` (`com.helpfulbench.videocompressor.rw`).
- **Single-Resume Cancellation Guarantee:** `TrackPumpState` protects each `CheckedContinuation<Void, Error>` with `NSLock` so `requestMediaDataWhenReady` and `withTaskCancellationHandler`'s `onCancel` can never double-resume a continuation, and errors/cancellations safely cancel reader/writer on `rwQueue` and delete temporary output files.
- **Metadata Preservation:** Clones `.commonKeyCreationDate`, `.commonKeyLocation`, `.commonKeyMake`, `.commonKeyModel` (plus QuickTime ISO 6709 location fallback) onto `AVAssetWriter.metadata` when `preserveMetadata == true`.

---

## 4. Persistence, StoreKit 2 & WidgetKit Architecture

- **SwiftData Schema:** `[CompressionJobRecord.self]` stored locally on-device with zero external sync dependencies.
- **StoreKit 2 (`VCStoreManager`):**
  - `Transaction.updates` listener starts at launch in `ClipSlimApp.init()`.
  - `refreshEntitlements()` validates `Transaction.currentEntitlements` (`revocationDate == nil` and valid expiration).
  - `restorePurchases()` runs `AppStore.sync()` before refreshing entitlements.
- **Widget Sync (`VCSyncService`):**
  - Always fetches fresh `CompressionJobRecord` rows from `ModelContext`, computes aggregate totals + latest job summary, encodes `WidgetSnapshot` into `group.com.helpfulbench.videocompressor`, and reloads `WidgetCenter.shared.reloadAllTimelines()`.
