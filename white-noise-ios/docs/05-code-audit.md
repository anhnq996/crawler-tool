# Code Audit Report — HushDrift (`white-noise-ios`)

- **Scope:** Full code-level audit across all 33 Swift source/test files (`4` `Shared/`, `8` `App/Sources/Core/`, `15` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `4` `Tests/`), `App/Info.plist`, `App/WhiteNoise.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings` (`246` keys × `23` locales), `App/Resources/InfoPlist.xcstrings` (`1` key × `23` locales), `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/PrivacyInfo.xcprivacy`, `Assets.xcassets`, `scripts/generate_project.rb`, and `WhiteNoise.xcodeproj/project.pbxproj`.
- **Host Environment Note:** Audited and verified at code level on Ubuntu Linux without macOS Xcode / `xcodebuild` / `xcodeproj` Ruby gem; no runtime compilation, simulator test execution, or device `AVAudioEngine` / StoreKit 2 runtime checks were run on Linux. On macOS, run `ruby scripts/generate_project.rb` (or open `WhiteNoise.xcodeproj` directly) and execute `xcodebuild test`.

---

## Summary of Issues Found & Resolved (Baseline + Upgrade Audit)

### P0 — Compile / API Issues Resolved

1. **Undefined `AppConstants.minMasterVolume` & `AppConstants.maxMasterVolume` (`Shared/AppConstants.swift`, `App/Sources/UI/Screens/Mixer/MixerView.swift`)**
   - **Finding:** `MixerView` bound the Master Output `Slider` to `AppConstants.minMasterVolume...AppConstants.maxMasterVolume`, which were missing from `Shared/AppConstants.swift`.
   - **Fix (`Shared/AppConstants.swift`):** Defined `public static let minMasterVolume: Double = 0.0` and `public static let maxMasterVolume: Double = 1.0`.

2. **Unlabeled `Slider` `onEditingChanged:` Closure (`App/Sources/UI/Screens/Timer/SleepTimerView.swift`)**
   - **Finding:** Custom duration `Slider(value:in:step:)` used an unlabeled trailing closure `{ editing in ... }`, which binds to `label:` rather than `onEditingChanged:`.
   - **Fix (`SleepTimerView.swift`):** Switched to explicit `onEditingChanged: { editing in ... }`.

---

### P1 — Audio Engine, Concurrency, StoreKit 2, Localization & Lifecycle Fixes

1. **`AVAudioEngine` Node Detach Cleanup, Fade-In Envelope Start & Fallback Stop Deadline (`App/Sources/Core/Services/SleepAudioEngine.swift`)**
   - **Finding:**
     - In `startAudioEngineIfNeeded()`, `self.sourceNode` needed immediate clearing after detaching `existingNode` and `do/catch` detach cleanup if `engine.start()` failed.
     - In `handleAudioInterruption`, `wasPlayingBeforeInterruption` needed unconditional clearing in `.ended` and `play()`.
     - When starting from idle (`!isPlaying && !isFadingOut`) immediately after `stopImmediate()`, `scheduleFade(from: nil, ...)` could read a stale `dspBank.currentEnvelopeGain` if no render callback had run yet.
     - If CoreAudio failed to start or stalled during `pauseWithFade` / timer fade-out, `advanceTimerTick` waited exclusively on `telemetry.completedFadeStopEpoch`, leaving `isFadingOut` stuck `true`.
   - **Fix (`SleepAudioEngine.swift`):**
     - Cleared `self.sourceNode = nil` immediately after detaching `existingNode`, wrapped `engine.prepare()` + `try engine.start()` in `do/catch` to detach `node` on error, and cleared `wasPlayingBeforeInterruption = false` unconditionally in `.ended` and `play()`.
     - Passed `from: wasIdle ? 0.0 : nil` in `play()` so idle starts fade in cleanly from `0.0` while mid-fade resumes ramp smoothly from the current envelope.
     - Added `fadeStopDeadline` in `pauseWithFade` and timer auto-fade so `advanceTimerTick(now:)` completes stop cleanly after `rampDuration + 0.5s` if render telemetry stalls, while preserving `fadeStopIsNaturalCompletion` if a route change interrupts an active natural timer fade-out.

2. **StoreKit 2 Reload Gate & Error State Cleanup (`App/Sources/Core/Services/HDStoreManager.swift`, `App/Sources/UI/Screens/Paywall/PaywallView.swift`)**
   - **Finding:** `PaywallView.task` checked `if storeManager.packages.isEmpty`, which was always `false` because `HDStoreManager.init()` seeds `deterministicFallbackPackages()`. Thus, if launch `loadProducts()` failed while offline, opening Paywall later would not retry `Product.products(for:)`. Also, `restorePurchases()` could leave stale `errorMessage` if entitlement verification succeeded.
   - **Fix (`HDStoreManager.swift`, `PaywallView.swift`):** Added `hasLoadedStoreProducts` flag, updated `PaywallView.task` to check `if !storeManager.hasLoadedStoreProducts`, cleared `errorMessage` when `restorePurchases()` restores `isPro`, and cleared `statusBanner = nil` before purchase/restore attempts.

3. **Active Mix Reference Cleanup & Built-In Preset Live Re-Localization (`PresetsView.swift`, `SettingsView.swift`, `PresetCatalogSeeder.swift`, `SleepAudioEngine.swift`, `WhiteNoiseApp.swift`)**
   - **Finding:** Deleting an active custom mix left `audioEngine.activeMixID` pointing to a deleted UUID; additionally, switching app language live did not update `SleepAudioEngine.activeMixTitle` or built-in preset titles/subtitles stored in SwiftData.
   - **Fix:** Cleared `activeMixID` on custom mix deletion, added `PresetCatalogSeeder.refreshBuiltInPresetLocalizations(into:locale:)` (sharing `builtInSpecs(locale:)` with `seedBuiltInPresetsIfNeeded` without modifying user custom mixes) and `SleepAudioEngine.refreshLocalizedActiveMixTitleIfNeeded(locale:modelContext:)`, wired into both `LanguagePickerView` and `WhiteNoiseApp.onChange(of: preferences.selectedLanguageCode)`.

4. **23-Language Live Localization & Unlocalized Formatting Fixes (`Shared/L10n.swift`, `LanguagePickerView.swift`, `SleepTimerSession.swift`, `SleepTimerView.swift`, `MixerView.swift`, `QuickSoundscapeWidget.swift`)**
   - **Finding:** Expanded from 2 locales (`en`, `vi`) to Kanso's full 24-entry selector (`system` + 23 locales) with `storageKey = "hushdrift.selectedLanguageCode"`, default `"system"`, and `"no" -> "nb"` fallback. Audit also found unlocalized `SleepTimerSession.formatDuration` (`%dh %02dm`, `%dm %02ds`, `s`), `SleepTimerView` `startedAt.formatted(date:time:)` ignoring `@Environment(\.locale)`, `MixerView` `eqBandSlider` `String(format:)` ignoring `locale`, and `QuickSoundscapeWidget` line 290 hardcoded `Text("min")`.
   - **Fix:** Added searchable `LanguagePickerView.swift` routing all UI text through `L10n.tr(..., locale: locale)` and wired it into `SettingsView.swift`. Localized `SleepTimerSession.formatDuration(_:locale:)`, passed `locale` to `Date.FormatStyle` in `SleepTimerView.swift` and `String(format:locale:)` in `MixerView.swift`, and routed `QuickSoundscapeWidget`'s `"min"` unit through `L10n.tr("min", locale: activeLocale)`.

5. **Temp Export Cleanup, Accessibility & Swift 5.0 `@MainActor` Hardening (`SettingsView.swift`, `UIHelpers.swift`, `MixerView.swift`, `PresetsView.swift`, `OnboardingFlowView.swift`, `ThemeColors.swift`, `Typography.swift`)**
   - **Fix:** Added pre-export `cleanupTempShareFile()` in `SettingsView.runExport`, extracted shared `LocalAudioPrivacySheetView` into `UIHelpers.swift`, annotated `@MainActor` explicitly on view helpers, added VoiceOver `.accessibilityLabel` to all icon-only buttons, respected `@Environment(\.accessibilityReduceMotion)` in `MixerView` and `OnboardingFlowView`, adopted Dynamic Type relative fonts, and supported high-contrast traits in `ThemeColors`.

---

## Architecture & Concurrency Verification

- **Real-Time `AVAudioEngine` + `AVAudioSourceNode` Safety (`ProceduralSoundDSP.swift`, `SleepAudioEngine.swift`):**
  - `AudioRenderController` (`@unchecked Sendable`) uses `FixedSixLayers<RenderLayerControl>` stack-only value storage (zero heap allocations or ARC traffic on the stereo CoreAudio render thread) and never accesses `@MainActor` state inside the `AVAudioSourceNode` render callback.
  - `AVAudioSession` configured with `.playback` (`UIBackgroundModes: ["audio"]`), handling `interruptionNotification`, `routeChangeNotification` (gentle pause on headphone disconnect), `AVAudioEngineConfigurationChange`, `MPNowPlayingInfoCenter`, and `MPRemoteCommandCenter` bridged via `Task { @MainActor [weak self] in ... }`.
- **WidgetKit Isolation (`WidgetExtension/Sources/`):**
  - `QuickSoundscapeWidget.swift` and `WhiteNoiseWidgetBundle.swift` import only `SwiftUI` and `WidgetKit` (plus `Shared/` symbols; zero `Core/` or `SwiftData` references) and render `Color.clear` inside `.containerBackground(for: .widget)` for `.accessoryCircular` and `.accessoryRectangular`.
- **SwiftData & Backup Safety (`SavedSoundMix.swift`, `SleepTimerSession.swift`, `SoundBackupService.swift`):**
  - All `@Model` attributes have default values; `SoundBackupService` uses per-call `ISO8601DateFormatter` instances, UUID deduplication across containers, `isFinite` guards on numeric fields, and RFC-4180 CSV formula-injection escaping (`=`, `+`, `-`, `@`, `\t`, `\r` raw and whitespace/newline-trimmed).

---

## Static Verification Summary (Post-Final-Edit, Linux)

- **Swift Delimiters & Code Rules (`33` `.swift` files):** 100% balanced `{}`/`()`/`[]` outside comments/strings; `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` 1-arg `.onChange`, `0` `TODO`/`FIXME`, `0` legacy non-HelpfulBench / `com.example` bundle ID references.
- **Localization (`App/Resources/Localizable.xcstrings` & `App/Resources/InfoPlist.xcstrings`):** `246` `L10n.tr` keys in `Localizable.xcstrings` + `CFBundleDisplayName` in `InfoPlist.xcstrings` verified 100% translated across all `23` locales (`0` missing, `0` unused, `100%` format specifier parity).
- **Project & Compliance Checks:** `WhiteNoise.xcodeproj/project.pbxproj` (`148` objects, `24` `knownRegions`, `SWIFT_VERSION = 5.0`, `IPHONEOS_DEPLOYMENT_TARGET = 17.0`, `DEVELOPMENT_TEAM = 9S62582432`, `LanguagePickerView.swift` + App/Widget `PrivacyInfo.xcprivacy` in respective build phases) and `scripts/generate_project.rb` match; `validate-privacy-manifest.py` exits `0`; `accessibility-audit.py` reports `critical=0 high=0 medium=0 low=9`; `app-store-compliance-guard.sh` reports **`CLEAR.`** (`critical=0 high=1 medium=2`).
