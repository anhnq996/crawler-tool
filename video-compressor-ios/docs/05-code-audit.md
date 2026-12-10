# Static Code Audit Report — ClipSlim (`video-compressor-ios`)

- **Scope:** Full static audit across all `31` Swift source and test files (`4` in `Shared/`, `22` in `App/Sources/`, `2` in `WidgetExtension/Sources/`, `3` in `Tests/`), `App/Info.plist`, `App/VideoCompressor.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `App/Resources/Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Audited on Ubuntu Linux without Xcode, `swiftc`, or `ruby`; project generation (`ruby scripts/generate_project.rb`), `xcodebuild test`, Simulator compression runs (`SampleVideoGenerator`), and real-device Photos/StoreKit sandbox verification must execute on macOS.

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Blocking / Compile Issues Fixed

1. **Missing `selectPreset(_:)` Method in `SingleCompressView` (`App/Sources/UI/Screens/Compress/SingleCompressView.swift`)**
   - **Finding:** Both the preset card button action and `handlePendingRouterActions()` invoked `selectPreset(preset)`, which was not defined anywhere in `SingleCompressView.swift`, causing a Swift compile error.
   - **Fix:** Added `private func selectPreset(_ preset: CompressionPreset)` in `SingleCompressView.swift` (lines 769–788). It enforces `storeManager.canUsePreset(preset)` (triggering `HapticEngine.warning()` and `router.presentPaywall()` when locked), applies `preferences.currentSettings(for: preset)` to `selectedPreset`, `selectedCodec`, `selectedResolutionScale`, and `selectedFrameRateCap`, and cleans up stale temporary output/share files.

---

### P1 — High-Priority Runtime, Concurrency, Settings & Test Fixes

2. **Failing CSV Formula-Injection Unit Test (`Tests/VCBackupServiceTests.swift`, `App/Sources/Core/Services/VCBackupService.swift`)**
   - **Finding:** `CompressionJobRecord.init` sanitizes `fileName` via `CompressionJobRecord.sanitizeFileName(_:)`, which trims `CharacterSet.whitespacesAndNewlines` (including leading `"\t"` and `"\r"`). As a result, `VCBackupServiceTests.testCSVFormulaInjectionEscaping()` previously passed `fileName: "\tTabLead"` into `CompressionJobRecord(fileName:...)` and asserted `"\"'\tTabLead\""` in `makeCSVString(jobs:)`, which would fail when `xcodebuild test` runs on macOS.
   - **Fix:** Exposed `VCBackupService.csvEscape(_:)` with `internal` visibility (`static func csvEscape(_ raw: String) -> String` at `VCBackupService.swift:203`), kept `makeCSVString` formula-injection tests for `=CMD`, `+SUM`, `-1+1`, and `@import`, and added direct assertions for `VCBackupService.csvEscape("\tTabLead") == "\"'\tTabLead\""` and `VCBackupService.csvEscape("\rCRLead") == "\"'\rCRLead\""` in `Tests/VCBackupServiceTests.swift`.

3. **`AVAssetWriterInput.markAsFinished()` Safety, Actor Isolation & Cancellation Cleanup (`App/Sources/Core/Services/VideoCompressionEngine.swift`)**
   - **Finding:**
     - `pumpSamples` previously called `writerInput.markAsFinished()` unconditionally on cancellation, reader failure, and append failure; if `writer.cancelWriting()` on `rwQueue` or an encoder error had already moved `writer.status` out of `.writing`, calling `markAsFinished()` risks an AVFoundation `NSInternalInconsistencyException`.
     - `pumpSamples`, `makeVideoOutputSettings`, `extractPreservedMetadata`, and `fileSizeBytes` were implicitly `@MainActor`-isolated inside `@MainActor public final class VideoCompressionEngine`.
     - Structured task cancellation on `compressVideo` and cancellation arriving during `writer.finishWriting` were not re-checked before returning `CompressionResult` or the generated sample URL, and `!writer.startWriting()` did not remove `outputURL`.
   - **Fix:**
     - Guarded every `markAsFinished()` call in `pumpSamples` and `SampleVideoGenerator.generateSampleVideo` with `if writer.status == .writing`.
     - Marked `pumpSamples`, `makeVideoOutputSettings`, `extractPreservedMetadata`, and `fileSizeBytes` as `nonisolated`.
     - Wrapped `try await task.value` in `compressVideo` with `withTaskCancellationHandler { ... } onCancel: { task.cancel() }`, added `try Task.checkCancellation()` and `Task.isCancelled` checks after `writer.finishWriting` in both `performTranscode` and `SampleVideoGenerator`, and removed `outputURL` before throwing if `!writer.startWriting()`.

4. **Live Settings Propagation & Pro / Busy Gating (`App/Sources/UI/Screens/Compress/SingleCompressView.swift`)**
   - **Finding:** `SingleCompressView` cached `useCleanAudioBitrate` in local `@State` during `initializeDefaultsIfNeeded()` with no in-screen toggle, ignoring subsequent changes to `Clean Audio Bitrate (96 kbps)` in `SettingsView`. Additionally, `advancedOptionsCard` checked `selectedPreset == .customTargetMB || storeManager.canCustomizeCodecAndResolution()`, and the inline `Generate Simulator Sample Video` card button lacked a `.disabled(isPreparingSource || engine.isCompressing)` modifier.
   - **Fix:** Removed the stale `@State private var useCleanAudioBitrate` so `activeSettings` reads `preferences.useCleanAudioBitrate` directly, added `.onChange(of: preferences.preserveMetadata)` and `.onChange(of: preferences.stripAudio)` sync handlers, restricted `advancedOptionsCard` to `if storeManager.canCustomizeCodecAndResolution()`, and disabled the inline sample-generation button while preparing or compressing.

---

## Domain, Concurrency & Security Guarantees Verified

- **AVFoundation Pipeline & Orientation Math (`VideoCompressionEngine.swift`, `BitrateCalculator.swift`):**
  - `TrackPumpState` uses `NSLock` to guarantee each `CheckedContinuation<Void, Error>` in `pumpSamples` resumes at most once across `requestMediaDataWhenReady(on:)` callbacks and `withTaskCancellationHandler` `onCancel`.
  - `AVMutableVideoComposition` applies `preferredTransform` concatenated with origin translation and scale to even-aligned positive dimensions from `BitrateCalculator.alignedDimensions(sourceWidth:sourceHeight:scaleOption:)`, preserving portrait/landscape orientation without upscaling or bloating small clips (`nonBloatVideoCap` at 85% of source bitrate).
  - `SampleVideoGenerator` synthesizes a local H.264 `.mp4` via `AVAssetWriterInputPixelBufferAdaptor` and `CVPixelBufferPool` with `CVPixelBufferLockBaseAddress`/`CVPixelBufferUnlockBaseAddress` `defer` pairing and temp cleanup on failure/cancellation.
- **Photos Import/Export & Temp File Cleanup (`PhotoLibraryVideoService.swift`, `SingleCompressView.swift`, `BatchCompressView.swift`, `SettingsView.swift`):**
  - `ImportedMovieFile` copies `PhotosPickerItem` `.movie` `FileRepresentation` inputs into unique `ClipSlim-Import-*` temp URLs before inspection/compression; `SingleCompressView` and `BatchCompressView` clean up source, stale output, and owned `ShareSheet` temp copies on clear, replacement, and dismiss.
  - `PhotoLibraryVideoService.saveVideoToPhotoLibrary(at:)` requests `.addOnly` authorization, reads `.commonKeyCreationDate` from the encoded asset, and sets `PHAssetChangeRequest.creationDate` while `AVAssetWriter.metadata` preserves `.commonKeyCreationDate`, `.commonKeyLocation` / `.quickTimeMetadataLocationISO6709`, `.commonKeyMake`, and `.commonKeyModel` when enabled.
- **SwiftData, StoreKit 2, CSV Safety & Zero Network Calls:**
  - `CompressionJobRecord` defines inline defaults on all stored `@Model` properties; `VCBackupServiceTests` uses isolated named in-memory `ModelConfiguration` instances (`isStoredInMemoryOnly: true`).
  - `VCStoreManager` monitors `Transaction.updates`, validates `Transaction.currentEntitlements` (`revocationDate == nil` and non-expired), supports `AppStore.sync()` restore, and `PaywallView` passes `modelContext` into `VCSyncService.syncAll(preferences:isPro:modelContext:)`.
  - `VCBackupService.csvEscape(_:)` neutralizes formula prefixes (`=`, `+`, `-`, `@`, `\t`, `\r`) with a leading `'` and escapes double quotes (`""`).
  - Zero `URLSession` or `NWConnection` usage across all `31` Swift files; 100% on-device processing.

---

## Static Verification Checklist (Post-Final-Edit)

All checks re-executed via `python3` after the final edits on Ubuntu Linux (`0` errors):
- **JSON Validation (`6` files):** Valid UTF-8 JSON in `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `App/Configuration.storekit`, and all `3` `Assets.xcassets/**/Contents.json` files.
- **AppIcon Assets (`3` PNGs):** `AppIcon-Light-1024.png`, `AppIcon-Dark-1024.png`, and `AppIcon-Tinted-1024.png` verified as `1024×1024`, 8-bit RGB (`color_type = 2`, no alpha).
- **XML Validation (`4` files + Scheme):** Valid XML in `App/Info.plist`, `App/VideoCompressor.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, and the dedented `<Scheme>` heredoc inside `scripts/generate_project.rb`.
- **Swift Syntax & Policy (`31` files):** Comment- and string-aware delimiter balance (`{}`, `()`, `[]`) passed across `4` `Shared/`, `22` `App/`, `2` `WidgetExtension/`, and `3` `Tests/` Swift files; `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` deprecated 1-arg `.onChange`, `0` iOS 18-only APIs, and `0` `TODO`/`FIXME` comments.
- **Localization Coverage (`250` keys):** Re-extracted all `295` `L10n.tr(...)` call sites (`250` unique literal keys) across `Shared/`, `App/`, and `WidgetExtension/`, confirming 100% `en` + `vi` translation coverage, UTF-8 integrity, and matching `%@`/`%d`/`%%` format specifiers against `App/Resources/Localizable.xcstrings`.
- **Widget Isolation & Identifiers:** Verified `WidgetExtension/Sources/` imports only `SwiftUI` and `WidgetKit`, references strictly `Shared/` symbols, and renders `Color.clear` inside `.containerBackground(for: .widget)` for `.accessoryCircular` and `.accessoryRectangular`. Confirmed consistent identifiers across targets, plists, entitlements, StoreKit, and project generator: `com.helpfulbench.videocompressor`, `com.helpfulbench.videocompressor.widgets`, `group.com.helpfulbench.videocompressor`, `clipslim`, `9S62582432`, `pro_lifetime_v1`, `pro_annual_v1`, and `VideoCompressor.xcodeproj`.
