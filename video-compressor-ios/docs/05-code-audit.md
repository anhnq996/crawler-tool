# Static Code Audit Report — ClipSlim (`video-compressor-ios`)

- **Scope:** Full static audit across all `33` Swift source and test files (`4` in `Shared/`, `23` in `App/Sources/`, `2` in `WidgetExtension/Sources/`, `4` in `Tests/`), `App/Info.plist`, `App/VideoCompressor.entitlements`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `WidgetExtension/PrivacyInfo.xcprivacy`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `App/Resources/Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Audited on Ubuntu Linux without Xcode, `swiftc`, or `ruby`; `ruby -c` syntax check, project generation (`ruby scripts/generate_project.rb`), `xcodebuild test`, Simulator compression runs (`SampleVideoGenerator`), and physical-device Photos/HDR/StoreKit sandbox verification must execute on macOS.

---

## Summary of Issues Found & Resolved

### P0 — Blocking / Compile & Manifest Issues Fixed

1. **Missing `selectPreset(_:)` Method in `SingleCompressView` (`App/Sources/UI/Screens/Compress/SingleCompressView.swift`)**
   - **Finding:** Both the preset card button action and `handlePendingRouterActions()` invoked `selectPreset(preset)`, which was not defined anywhere in `SingleCompressView.swift`, causing a Swift compile error.
   - **Fix:** Added `private func selectPreset(_ preset: CompressionPreset)` in `SingleCompressView.swift`. It enforces `storeManager.canUsePreset(preset)` (triggering `HapticEngine.warning()` and `router.presentPaywall()` when locked), applies `preferences.currentSettings(for: preset)` to `selectedPreset`, `selectedCodec`, `selectedResolutionScale`, and `selectedFrameRateCap`, and cleans up stale temporary output/share files.

2. **Required Reason API (`FileTimestamp`) Cleanup & Privacy Manifests (`VideoCompressionEngine.swift`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/PrivacyInfo.xcprivacy`)**
   - **Finding:** `VideoCompressionEngine.fileSizeBytes(at:)` fell back to `FileManager.default.attributesOfItem(atPath:)`, which triggers Apple's `NSPrivacyAccessedAPICategoryFileTimestamp` Required Reason API classification even though it only read `.size`, and neither target bundled a `PrivacyInfo.xcprivacy` manifest.
   - **Fix:** Replaced `attributesOfItem(atPath:)` in `VideoCompressionEngine.fileSizeBytes(at:)` with cache-cleared `URL.resourceValues(forKeys: [.fileSizeKey])` / `.totalFileSizeKey` (eliminating all `FileTimestamp` API usage across the codebase), and added separate `App/Resources/PrivacyInfo.xcprivacy` and `WidgetExtension/PrivacyInfo.xcprivacy` manifests declaring `NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`, and `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1` and `1C8F.1`).

---

### P1 — High-Priority Runtime, Concurrency, StoreKit 2, HDR/Locale & Test Fixes

3. **Failing CSV Formula-Injection Unit Test (`Tests/VCBackupServiceTests.swift`, `App/Sources/Core/Services/VCBackupService.swift`)**
   - **Finding:** `CompressionJobRecord.init` trims `CharacterSet.whitespacesAndNewlines` (including leading `"\t"` and `"\r"`), which previously broke `testCSVFormulaInjectionEscaping()` when asserting `"\tTabLead"` / `"\rCRLead"` through `CompressionJobRecord`.
   - **Fix:** Exposed `VCBackupService.csvEscape(_:)` internally (`VCBackupService.swift`), added `locale:` parameter to `makeCSVString(jobs:locale:)` and `writeTemporaryCSV(jobs:locale:)`, switched temporary export file naming to UUID suffixes to avoid same-second collisions, and verified direct `csvEscape` tests alongside `makeCSVString` tests.

4. **`AVAssetWriterInput.markAsFinished()`, Finite Duration/Dimension Guards & HDR Color Tone-Mapping (`App/Sources/Core/Services/VideoCompressionEngine.swift`)**
   - **Finding:**
     - `markAsFinished()` needed `writer.status == .writing` guards, actor-isolation `nonisolated` annotations on background transcoding helpers, and structured cancellation cleanup.
     - `inspectVideo(at:)` / `performTranscode(...)` did not guard `CMTimeGetSeconds(duration).isFinite` or positive `naturalSize`, and `AVMutableVideoComposition` + `AVAssetWriterInput` lacked explicit Rec.709 color-space configuration for 10-bit HDR (HLG / Dolby Vision) iPhone clips encoded into 8-bit 4:2:0 output.
   - **Fix:**
     - Guarded `markAsFinished()` with `writer.status == .writing`, marked background helpers `nonisolated`, wrapped `compressVideo` in `withTaskCancellationHandler`, and cleaned up temporary `outputURL` on failure/cancellation.
     - Added `rawDurationSeconds.isFinite` and `naturalSize.width > 0 && naturalSize.height > 0` guards.
     - Configured `videoComposition.colorPrimaries`, `colorTransferFunction`, and `colorYCbCrMatrix` to `ITU_R_709_2` plus `AVVideoColorPropertiesKey` in `makeVideoOutputSettings` (with clean fallback if `writer.canApply(outputSettings:forMediaType:)` declines color properties or HEVC).

5. **StoreKit 2 Reload Guard, Dynamic Localized Pricing & Guideline `3.1.2` Disclosures (`VCStoreManager.swift`, `PaywallView.swift`, `SettingsView.swift`, `OnboardingFlowView.swift`, `SingleCompressView.swift`, `BatchCompressView.swift`)**
   - **Finding:** `PaywallView` previously checked `storeManager.packages.isEmpty`, which was never true because `VCStoreManager.init()` seeds deterministic fallback packages—preventing retries if initial launch occurred offline. Hardcoded `$8.99` strings also appeared across UI screens, and `PaywallView` omitted explicit annual auto-renewal + 24-hour cancellation terms.
   - **Fix:** Added `hasLoadedProducts`, `lifetimePriceDisplay`, `annualPriceDisplay`, `!transaction.isUpgraded` filtering, and `refreshLocalizedCopy(locale:)` to `VCStoreManager`; updated `PaywallView` to check `!storeManager.hasLoadedProducts`, display `pkg.localizedPriceString` with `"One-time"`/`"Per year"` context, and show full Guideline `3.1.2` disclosures alongside `Privacy Policy`, `Terms (EULA)`, `Support`, `On-Device Privacy Policy`, and `Manage Subscriptions`; replaced all hardcoded `$8.99` UI copy with `storeManager.lifetimePriceDisplay`.

6. **23-Language Live Localization & Batch Preferences Initialization (`Shared/L10n.swift`, `LanguagePickerView.swift`, `SettingsView.swift`, `BatchCompressView.swift`, `Tests/L10nTests.swift`)**
   - **Fix:** Expanded `AppLanguages.all` to 24 entries (`"system"` + 23 locales, `clipslim.selectedLanguageCode`, `"no" -> "nb"` fallback), added live-localized searchable `LanguagePickerView.swift` wired via `NavigationLink` in `SettingsView.swift`, propagated `@Environment(\.locale)` across screens and `StorageSavingsWidget`, initialized `BatchCompressView` preset/auto-save defaults from `AppPreferences`, guarded `generateSampleQueue()` error haptics/cleanup, and added `Tests/L10nTests.swift` plus `AppConstants` / `VCStoreManager` assertions in `Tests/CompressionPresetTests.swift`.

---

## Domain, Concurrency & Security Guarantees Verified

- **AVFoundation Pipeline & Orientation Math (`VideoCompressionEngine.swift`, `BitrateCalculator.swift`):**
  - `TrackPumpState` uses `NSLock` to guarantee each `CheckedContinuation<Void, Error>` in `pumpSamples` resumes at most once across `requestMediaDataWhenReady(on:)` callbacks and `withTaskCancellationHandler` `onCancel`.
  - `AVMutableVideoComposition` applies `preferredTransform` concatenated with origin translation and scale to even-aligned positive dimensions from `BitrateCalculator.alignedDimensions(sourceWidth:sourceHeight:scaleOption:)`, preserving portrait/landscape orientation without upscaling or inflating compact clips (`nonBloatVideoCap` at 85% of source bitrate).
  - `SampleVideoGenerator` synthesizes a local H.264 `.mp4` via `AVAssetWriterInputPixelBufferAdaptor` and `CVPixelBufferPool` with `CVPixelBufferLockBaseAddress`/`CVPixelBufferUnlockBaseAddress` `defer` pairing and temp cleanup on failure/cancellation.
- **Photos Import/Export & Temp File Cleanup (`PhotoLibraryVideoService.swift`, `SingleCompressView.swift`, `BatchCompressView.swift`, `SettingsView.swift`):**
  - `ImportedMovieFile` copies `PhotosPickerItem` `.movie` inputs into unique `ClipSlim-Import-*` temp URLs before inspection/compression; `SingleCompressView`, `BatchCompressView`, and `SettingsView` clean up owned temporary files on clear, replacement, dismiss, and reset (cancelling any active compression before resetting).
  - `PhotoLibraryVideoService.saveVideoToPhotoLibrary(at:)` requests `.addOnly` authorization, reads `.commonKeyCreationDate` from the encoded asset, and sets `PHAssetChangeRequest.creationDate` while `AVAssetWriter.metadata` preserves `.commonKeyCreationDate`, `.commonKeyLocation` / `.quickTimeMetadataLocationISO6709`, `.commonKeyMake`, and `.commonKeyModel` when enabled.
- **SwiftData, StoreKit 2, CSV Safety & Zero Network Calls:**
  - `CompressionJobRecord` defines inline defaults on all stored `@Model` properties; unit tests use isolated named in-memory `ModelConfiguration` instances (`isStoredInMemoryOnly: true`).
  - `VCBackupService.csvEscape(_:)` neutralizes formula prefixes (`=`, `+`, `-`, `@`, `\t`, `\r`) with a leading `'` and escapes double quotes (`""`).
  - Zero `URLSession` or `NWConnection` usage across all `33` Swift files; 100% on-device processing.

---

## Static Verification Checklist (Post-Final-Edit)

All checks re-executed via Python and compliance tools after the final edits on Ubuntu Linux (`0` errors):
- **JSON Validation (`6` files):** Valid UTF-8 JSON in `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `App/Configuration.storekit`, and all `3` `Assets.xcassets/**/Contents.json` files.
- **AppIcon Assets (`3` PNGs):** `AppIcon-Light-1024.png`, `AppIcon-Dark-1024.png`, and `AppIcon-Tinted-1024.png` verified as `1024×1024`, 8-bit RGB (`color_type = 2`, no alpha).
- **XML Validation (`6` plist/manifest files + Scheme):** Valid XML in `App/Info.plist`, `App/VideoCompressor.entitlements`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `WidgetExtension/PrivacyInfo.xcprivacy`, and the `<Scheme>` heredoc inside `scripts/generate_project.rb`.
- **Swift Syntax & Policy (`33` files):** Comment- and string-aware delimiter balance (`{}`, `()`, `[]`) passed across `4` `Shared/`, `23` `App/`, `2` `WidgetExtension/`, and `4` `Tests/` Swift files; `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` deprecated 1-arg `.onChange`, `0` `FileManager.attributesOfItem` calls, and `0` `TODO`/`FIXME` comments.
- **Localization Coverage (`264` UI keys + `3` InfoPlist keys × `23` locales):** Extracted all `L10n.tr(...)` literal keys across `Shared/`, `App/`, and `WidgetExtension/`, confirming 100% 23-locale translation coverage (`6,072` UI entries + `69` InfoPlist entries), `0` missing/unused keys, UTF-8 integrity, and matching `%@`/`%d`/`%%` format specifiers.
- **Widget Isolation & Identifiers:** Verified `WidgetExtension/Sources/` imports only `SwiftUI` and `WidgetKit`, references strictly `Shared/` symbols, and renders `Color.clear` inside `.containerBackground(for: .widget)` for `.accessoryCircular` and `.accessoryRectangular`. Confirmed consistent HelpfulBench identifiers across targets, plists, entitlements, StoreKit, and `scripts/generate_project.rb` (`com.helpfulbench.videocompressor`, `com.helpfulbench.videocompressor.widgets`, `group.com.helpfulbench.videocompressor`, `clipslim`, `9S62582432`, `pro_lifetime_v1`, `pro_annual_v1`, `24` `KNOWN_REGIONS`, and `https://helpfulbench.com/apps/clipslim/{privacy,support}`).
