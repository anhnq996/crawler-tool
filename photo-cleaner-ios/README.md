# CleanRoll — On-Device Photo Cleaner & Deduplicator (iOS & WidgetKit)

**CleanRoll** is an ad-free, 100% offline Photo Cleaner & Deduplicator for iOS 17+ built entirely with native Apple frameworks (**SwiftUI**, **SwiftData**, **Photos**, **Vision**, **CoreImage/CoreGraphics**, **AVFoundation**, **StoreKit 2**, **WidgetKit**) — **zero cloud servers, zero ads, zero external SPM dependencies**.

Built directly from PakTool niche & pain-point research (`data/exports/run_22_photo-cleaner.md`) to eliminate every top 1★–3★ complaint against incumbent photo cleaner apps:
- **100% Free Full Scan & Free Review Bin Rescue:** Scan your entire camera roll offline before paying a cent. Rescue or unstage any photo from the Safe Review Bin **for free** — we never hold your staged trash hostage behind a paywall.
- **Two-Step Safe Review Bin + 30-Day Photos Recovery:** Swiping or auto-marking only queues items into the Safe Review Bin. Confirming deletion asks Apple Photos (`PHPhotoLibrary`) to move items to *Recently Deleted* where they remain recoverable for 30 days.
- **Memory-Bounded Large-Library Engine:** Uses 64-bit perceptual difference hashing (`9×8` dHash) + Apple Vision feature prints + Laplacian blur detection + Union-Find clustering inside bounded `40`-asset `autoreleasepool` chunks so 10,000+ photo libraries never OOM-crash.
- **Honest Free Tier (`50 items/day`) + Pay-Once Pro Lifetime (`$12.99`):** StoreKit 2 `Transaction.currentEntitlements` + `AppStore.sync()` restore, paired with an optional `$5.99/yr` Pro Annual option.

---

## Project Structure

- `Shared/` — `AppConstants`, `L10n` (`en`/`vi`), `ByteFormatting`, and `WidgetSnapshot` shared between App and Widget targets.
- `App/Sources/Core/` — SwiftData models (`CleaningHistoryEntry`, `ScanSessionRecord`), `PerceptualHashService`, `BlurDetectorService`, `DuplicateClusterEngine`, `DeviceStorageService`, `PhotoLibraryScanner`, `DemoPhotoLibraryProvider`, `VideoCompressorService`, `CleanerStoreManager`, `CleanerReportService`, `DemoDataSeeder`, and `AppPreferences`.
- `App/Sources/UI/` — Clean Studio Minimalism design system, Onboarding, Storage Dashboard, Smart Clean (with `FullResComparisonSheetView` Side-by-Side Loupe & `VideoCompressionSheetView`), Swipe Declutter, Safe Review Bin, Honest Paywall, and Settings.
- `WidgetExtension/` — Home Screen (Small & Medium) and Lock Screen storage widgets (`cleanroll://`).
- `Tests/` — XCTest unit tests (`PerceptualHashTests`, `BlurDetectorTests`, `DuplicateClusterEngineTests`, `CleanerReportServiceTests`).
- `scripts/generate_project.rb` — Reproducible `xcodeproj` generator targeting iOS 17.0, Swift 5.0, Automatic Signing (Team `9S62582432`).

---

## macOS Setup, Build & Test

> Note: Authored on Ubuntu Linux without Xcode installed. Run project generation and tests on macOS:

```bash
cd photo-cleaner-ios
gem install xcodeproj   # if not already installed
ruby scripts/generate_project.rb
open PhotoCleaner.xcodeproj
```

### Run Unit Tests via CLI (macOS)

```bash
xcodebuild test \
  -project PhotoCleaner.xcodeproj \
  -scheme PhotoCleaner \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

### Simulator & Real Device Testing
1. Grant **Photos** access when prompted (`NSPhotoLibraryUsageDescription`) to scan your real photo library 100% locally.
2. No physical device photos handy? Tap **"Try Demo Library"** in Onboarding or Settings to test duplicate clusters, similar bursts, blurry shots, screenshots, large video compression, Swipe Declutter, and the Safe Review Bin immediately.
3. Use `App/Configuration.storekit` (attached to `PhotoCleaner.xcscheme`) to test `$12.99` Lifetime & `$5.99/yr` Annual purchases and **Restore Purchases** locally in Xcode.
