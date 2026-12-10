# ClipSlim — On-Device Video Compressor (iOS & WidgetKit)

**ClipSlim** is an ad-free, 100% offline, hardware-accelerated video compressor for iOS 17+ built exclusively with native Apple frameworks (**SwiftUI**, **SwiftData**, **AVFoundation**, **PhotosUI / Photos**, **Charts**, **StoreKit 2**, **WidgetKit**) — **zero cloud servers, zero ads, zero external SPM dependencies**.

Built directly from PakTool niche & pain-point research (`data/exports/run_30_video-compressor.md`) to solve every major 1★ complaint against incumbent video compressor apps:
- **Zero Ads & Zero Cloud Errors:** All compression runs locally on your iPhone/iPad via `AVAssetReader` + `AVAssetWriter` (`VideoToolbox` hardware HEVC / H.264), never uploading private videos to external servers.
- **Exact Social & Email Fit Presets (Free):** One-tap `Balanced HEVC`, `Discord < 10 MB`, `WhatsApp < 16 MB`, and `Email < 25 MB` presets stay 100% free with zero watermarks and zero ads, guarded against bloating files larger than the original.
- **Preserves Orientation & Metadata:** Correctly applies `preferredTransform` for portrait/landscape videos, aligns dimensions to even multiples of 2, and preserves capture date and GPS location metadata when requested.
- **Built-in Simulator Sample Generator:** Synthesizes a real 3-second HD `.mp4` locally via `AVAssetWriter` + `CVPixelBuffer` so single and batch compression flows can be tested immediately in the iOS Simulator without importing personal photos.
- **Honest StoreKit 2 Pricing (`$8.99` Lifetime / `$4.99/yr`):** `Transaction.currentEntitlements` + `AppStore.sync()` restore so Pro purchases are never lost across updates.

---

## Project Structure

- `Shared/` — Constants (`AppConstants`), live `en`/`vi` `L10n` switcher, `CompressionPreset` / `VideoCodecChoice` / `ResolutionScaleOption` / `FrameRateCapOption` / `ByteFormatting`, and `WidgetSnapshot` shared between App and Widget targets.
- `App/Sources/Core/` — SwiftData model (`CompressionJobRecord`), `CompressionSettings` / `VideoInspectionMetadata` / `CompressionResult` / `BatchQueueItem`, `AppPreferences`, `BitrateCalculator`, `VideoCompressionEngine` (+ `SampleVideoGenerator`), `PhotoLibraryVideoService`, `VCStoreManager`, `VCBackupService`, and `DemoDataSeeder`.
- `App/Sources/UI/` — Design System, Onboarding, Single Video Compressor, Pro Batch Queue, Storage Savings History & Swift `Charts`, Honest Paywall, and Settings.
- `WidgetExtension/` — Home Screen & Lock Screen Storage Savings widgets (`clipslim://`).
- `Tests/` — XCTest unit tests (`BitrateCalculatorTests`, `CompressionPresetTests`, `VCBackupServiceTests`).
- `scripts/generate_project.rb` — Reproducible `xcodeproj` generator targeting iOS 17.0, Swift 5.0, Automatic Signing (Team `9S62582432`).

---

## macOS Setup, Build & Test

> Note: Code was authored on Ubuntu Linux without Xcode installed. Run project generation, compilation, and tests on macOS:

```bash
cd video-compressor-ios
gem install xcodeproj   # if not already installed
ruby scripts/generate_project.rb
open VideoCompressor.xcodeproj
```

### Run Unit Tests via CLI (macOS)

```bash
xcodebuild test \
  -project VideoCompressor.xcodeproj \
  -scheme VideoCompressor \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

### Testing in iOS Simulator & on Physical iPhone
1. Use `App/Configuration.storekit` (attached to `VideoCompressor.xcscheme`) to test `$8.99` Lifetime & `$4.99/yr` Annual purchases and **Restore Purchases** locally in Xcode.
2. In the iOS Simulator (or without granting Photos access first), tap **Generate Sample Video** on the Compress or Batch screen to synthesize a real 3-second `1280×720` `.mp4` and run real `AVAssetReader` + `AVAssetWriter` hardware transcoding immediately.
3. On a real iPhone, select any 4K/60fps clip via `PhotosPicker`, compare before/after file size and savings percentage, and export back to Photos with preserved creation date and GPS location metadata.
