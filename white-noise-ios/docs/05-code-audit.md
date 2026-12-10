# Static Code Audit Report — HushDrift (`white-noise-ios`)

- **Scope:** Full static audit across all 32 Swift source/test files (`4` `Shared/`, `8` `App/Sources/Core/`, `14` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `4` `Tests/`), `App/Info.plist`, `App/WhiteNoise.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Authored and statically verified on Ubuntu Linux without Xcode/`swiftc`/`ruby`; runtime compilation, simulator tests, and physical device `AVAudioEngine` / StoreKit 2 checks run on macOS (`ruby scripts/generate_project.rb` then `xcodebuild test`).

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Compile / API Issues Resolved

1. **Undefined `AppConstants.minMasterVolume` & `AppConstants.maxMasterVolume` (`Shared/AppConstants.swift`, `App/Sources/UI/Screens/Mixer/MixerView.swift`)**
   - **Finding:** `MixerView` bound the Master Output `Slider` to `AppConstants.minMasterVolume...AppConstants.maxMasterVolume`, which were not yet declared in `Shared/AppConstants.swift`.
   - **Fix (`Shared/AppConstants.swift`):** Added `public static let minMasterVolume: Double = 0.0` and `public static let maxMasterVolume: Double = 1.0`.

2. **Unlabeled `Slider` `onEditingChanged:` Closure (`App/Sources/UI/Screens/Timer/SleepTimerView.swift`)**
   - **Finding:** Custom duration `Slider(value:in:step:)` used an unlabeled trailing closure `{ editing in ... }`, which SwiftUI binds to `label:` (`() -> Label`) rather than `onEditingChanged: ((Bool) -> Void)`.
   - **Fix (`SleepTimerView.swift`):** Switched to explicit `onEditingChanged: { editing in ... }` parameter label.

---

### P1 — High-Priority Concurrency, Audio Lifecycle & State Fixes

1. **`AVAudioEngine` Node Detach Cleanup & Audio Interruption State (`App/Sources/Core/Services/SleepAudioEngine.swift`)**
   - **Finding:** In `startAudioEngineIfNeeded()`, `self.sourceNode` remained pointing at the old node if `engine.start()` threw, and a newly attached/connected `AVAudioSourceNode` was not detached on startup failure. In `handleAudioInterruption`, `wasPlayingBeforeInterruption` was only cleared if `.shouldResume` was present.
   - **Fix (`SleepAudioEngine.swift`):** Cleared `self.sourceNode = nil` immediately after detaching `existingNode`, wrapped `engine.prepare()` + `try engine.start()` in `do/catch` calling `engine.detach(node)` on error, cleared `wasPlayingBeforeInterruption = false` unconditionally inside `.ended` and in `play()`.

2. **Active Mix Reference Cleanup on Custom Mix Deletion (`App/Sources/UI/Screens/Presets/PresetsView.swift`, `App/Sources/UI/Screens/Settings/SettingsView.swift`)**
   - **Finding:** Deleting a custom mix left `audioEngine.activeMixID` pointing to the deleted `SavedSoundMix` UUID if it had been active.
   - **Fix (`PresetsView.swift`, `SettingsView.swift`):** Added `if audioEngine.activeMixID == mix.id { audioEngine.activeMixID = nil }` before deleting custom mixes.

3. **Invalid SF Symbol Name `"checkmark.moon.fill"` & iOS 17 Symbol Safety (`App/Sources/UI/Screens/Timer/SleepTimerView.swift`, `Shared/SoundEnums.swift`)**
   - **Finding:** `"checkmark.moon.fill"` is not a valid Apple SF Symbol.
   - **Fix:** Replaced with `"checkmark.circle.fill"`, and normalized `PresetCategory` symbols to universal `"moon.zzz.fill"` and `"waveform.path.ecg"`.

4. **SwiftData `#Predicate` Negation & View Helper `@MainActor` Isolation (`SaveMixSheetView.swift`, `SettingsView.swift`, `MixerView.swift`, `PresetsView.swift`, `SleepTimerView.swift`, `UIHelpers.swift`)**
   - **Finding:** Under `SWIFT_VERSION = 5.0` / iOS 17 SDK, `View` isolates `body` rather than helper methods to `@MainActor`.
   - **Fix:** Annotated `@MainActor` explicitly on view helper methods (`saveMix()`, `runExport()`, `cleanupTempShareFile()`, `handleJSONImport()`, `deleteUserData()`, `isPresetSelected()`, `categoryFilterPill()`, `filterChip()`, `presetCard()`), set `Task { @MainActor in ... }` in `HDSyncService.syncAll`, and normalized `#Predicate<SavedSoundMix> { $0.isBuiltInPreset == false }`.

5. **Natural vs. Manual Timer Fade Completion Flag (`App/Sources/Core/Services/SleepAudioEngine.swift`)**
   - **Finding:** Distinguishing natural sleep-timer completion from manual `pauseWithFade(...)` solely by `timerRemainingSeconds <= 0.5` could misclassify near-end manual pauses or minor audio/wall-clock skew.
   - **Fix:** Added explicit `fadeStopIsNaturalCompletion` flag set cleanly at fade trigger time and cleared on timer reset/extension or immediate stop.

---

## Architecture & Thread-Safety Checks Verified

- **Real-Time `AVAudioEngine` + `AVAudioSourceNode` Safety (`ProceduralSoundDSP.swift`, `SleepAudioEngine.swift`):**
  - `AudioRenderController` (`@unchecked Sendable`) uses `FixedSixLayers<RenderLayerControl>` stack-only value storage (zero heap allocations and zero ARC retains/releases on the CoreAudio render thread) and never touches `@MainActor` state inside the `AVAudioSourceNode` render callback.
  - Synthesizes all 9 procedural channels (White Noise, 16-row Voss-McCartney Pink Noise, Brown Noise, Green Noise, Box Fan, Steady Rain, Ocean Surf, Cabin Drone, Womb & Heartbeat), per-channel stereo 3-band RBJ Biquad EQ, sample-accurate S-curve/linear fade envelopes, and `tanh` soft-limiting.
  - `AVAudioSession` configured with `.playback` (`UIBackgroundModes: ["audio"]` in `App/Info.plist`) plus `interruptionNotification`, `routeChangeNotification`, `AVAudioEngineConfigurationChange`, `MPNowPlayingInfoCenter`, and `MPRemoteCommandCenter` bridged via `Task { @MainActor [weak self] in ... }`.
- **SwiftData, StoreKit 2, Backup & WidgetKit:**
  - `SavedSoundMix` and `SleepTimerSession` provide defaults on all stored attributes; `SoundBackupService` uses per-call `ISO8601DateFormatter` instances, UUID deduplication across containers, and RFC-4180 CSV formula-injection escaping (`=,+,-,@,\t,\r` raw and whitespace-trimmed).
  - `HDStoreManager` checks `Transaction.currentEntitlements` (`revocationDate == nil` + expiration check), listens to `Transaction.updates`, and runs `AppStore.sync()` on restore (`pro_lifetime_v1` `$9.99` / `pro_annual_v1` `$4.99`).
  - `OnboardingFlowView` mutates `preferences.hasCompletedOnboarding = true` strictly after async setup awaits complete.

---

## Static Verification Checklist (Post-Final-Edit)

Verified via `python3` on Ubuntu Linux after all edits (**0 errors**):
- **JSON & Assets (`6` JSON, `3` PNG):** `Localizable.xcstrings`, `InfoPlist.xcstrings`, `Configuration.storekit`, `Assets.xcassets/Contents.json`, `AccentColor.colorset/Contents.json`, `AppIcon.appiconset/Contents.json`, and 3 `1024x1024` PNG icons (`AppIcon-Light-1024.png`, `AppIcon-Dark-1024.png`, `AppIcon-Tinted-1024.png`).
- **XML & Project Config (`4` XML/plist + `<Scheme>` heredoc):** `App/Info.plist`, `App/WhiteNoise.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, and `WhiteNoise.xcscheme` heredoc in `scripts/generate_project.rb`.
- **Swift Delimiters & Static Cross-References (`32` `.swift` files):** Comment/string/interpolation-aware `{}`/`()`/`[]` balance across `4` `Shared/`, `8` `Core/`, `14` `UI/`, `2` `WidgetExtension/`, and `4` `Tests/` files; all `AppConstants.*`, `ThemeColors.*`, `AppTypography.*`, `SleepTimeFormatting.*` static member references verified defined; `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` `TODO`/`FIXME`, `0` 1-arg `.onChange` calls, strict Widget isolation (`Shared/` only, `Color.clear` for `.accessoryCircular`/`.accessoryRectangular`), consistent HelpfulBench IDs (`com.helpfulbench.whitenoise`, `com.helpfulbench.whitenoise.widgets`, `com.helpfulbench.whitenoise.tests`, `group.com.helpfulbench.whitenoise`, `hushdrift`, `9S62582432`, `pro_lifetime_v1`, `pro_annual_v1`, `WhiteNoise.xcodeproj`).
- **Localization (`226` keys / `264` calls):** 100% EN+VI coverage, non-empty UTF-8 strings, `0` unused/missing keys, and 100% matching format specifiers & argument counts.
