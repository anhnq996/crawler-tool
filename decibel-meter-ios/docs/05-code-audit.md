# Static Code Audit Report — DecibelLab (`decibel-meter-ios`)

- **Scope:** Full static audit across all 31 Swift source/test files (`4` `Shared/`, `8` `App/Sources/Core/`, `14` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `3` `Tests/`), `App/Info.plist`, `App/DecibelMeter.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Audited on Ubuntu Linux without Xcode/`swiftc`/`ruby`; runtime compilation, simulator UI tests, and physical iPhone microphone/StoreKit tests must run on macOS (`ruby scripts/generate_project.rb` then `xcodebuild test`).

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Blocking / Correctness Issues

- **0 P0 issues** identified (`0` missing symbols, `0` unbalanced delimiters, `0` Widget target isolation violations, `0` JSON/XML syntax failures).

---

### P1 — High-Priority Concurrency, State, Resource & Rendering Fixes

1. **`startLiveMeter(preferDemoIfDenied: false)` Left Demo Mode Running on Denied Mic Permission (`App/Sources/Core/Services/AudioMeterEngine.swift`)**
   - **Finding:** When Demo Mode was active (`isRunning == true`, `isDemoMode == true`) and the user tapped `Use Mic` in `LiveMeterView` or turned off `Demo Audio Signal` in `SettingsView` while `authorizationStatus != .authorized`, `startLiveMeter(preferDemoIfDenied: false)` previously set `lastErrorMessage` and returned early before stopping `demoTask`, clearing `isDemoMode`, or setting `isRunning = false`. Demo Mode remained active out of sync with `preferences.isDemoSignalEnabled == false`, and `LiveMeterView`'s `microphoneUnavailableBanner` (`!meterEngine.isRunning`) never displayed.
   - **Fix (`AudioMeterEngine.swift` lines 240–251):** In the `!preferDemoIfDenied` branch of `guard authorizationStatus == .authorized else`, added `tapBridge.stop()`, `stopDemoTaskOnly()`, `isDemoMode = false`, and `isRunning = false` before setting `lastErrorMessage`.

2. **Dangling Tap Cleanup if `AVAudioEngine.start()` Throws (`App/Sources/Core/Services/AudioMeterEngine.swift`)**
   - **Finding:** `AudioTapBridge.start(onSamples:)` installed the bus `0` tap on `inputNode` before calling `try audioEngine.start()`. If `audioEngine.start()` threw, `self.engine` and `self.hasInstalledTap` were not yet assigned, preventing `tapBridge.stop()` from removing the tap.
   - **Fix (`AudioMeterEngine.swift` lines 88–94):** Wrapped `audioEngine.prepare()` and `try audioEngine.start()` in a `do/catch` block that calls `inputNode.removeTap(onBus: 0)` before rethrowing on startup failure.

3. **Save Session Sheet Displayed Cumulative Live Stats Instead of Recorded Session Metrics (`App/Sources/Core/Services/AudioMeterEngine.swift` & `App/Sources/UI/Screens/Meter/LiveMeterView.swift`)**
   - **Finding:** `SaveSessionSheetView` previously displayed `meterEngine.laeqDB` and `meterEngine.maxDB` (cumulative live stats since launch or last reset) rather than the actual recorded session values saved by `finishAndSaveSession(...)`.
   - **Fix:** Added `recordingLAeqDB` (`AcousticDSP.laeq(fromSamples: sessionSamples.map(\.db) + sessionBucketValues)` falling back to `currentDB`) and `recordingMaxDB` (max over `sessionSamples.map(\.peakDB)` and `currentSecondPeakDB` falling back to `currentDB`) on `AudioMeterEngine` (`lines 159–171`), and updated `SaveSessionSheetView` (`LiveMeterView.swift` lines 866 & 872) to display `meterEngine.recordingLAeqDB` and `meterEngine.recordingMaxDB`.

4. **Onboarding Dismantled View Before Async Microphone Permission & Startup Completed (`App/Sources/UI/Screens/Onboarding/OnboardingFlowView.swift`)**
   - **Finding:** `startWithMicrophonePermission()` previously set `preferences.hasCompletedOnboarding = true` *before* `await meterEngine.requestMicrophonePermission()` and `await meterEngine.startLiveMeter(preferDemoIfDenied: true)`. Setting `hasCompletedOnboarding = true` immediately caused `RootContainerView` to swap out `OnboardingFlowView`, leaving post-`await` lines reading `@Environment` properties on a torn-down view struct behind the iOS permission prompt.
   - **Fix (`OnboardingFlowView.swift` lines 13, 215–256):** Added `@State private var isStarting = false` with `.disabled(isStarting)` on onboarding action buttons, captured local references (`prefs`, `context`, `engine`, `store`, `appRouter`) before awaiting, and moved `prefs.hasCompletedOnboarding = true` strictly *after* all `await` calls complete.

5. **Background-Thread `@State` Mutation in Timeline Replay & Async View Helpers (`App/Sources/UI/Screens/History/SessionDetailView.swift`, `LiveMeterView.swift`, `RoomMonitorView.swift`, `DecibelLabApp.swift`)**
   - **Finding:** Under `SWIFT_VERSION = 5.0` / iOS 17 SDK, `View` isolates `body`—not helper methods—to `@MainActor`. In `SessionDetailView.toggleReplay()`, `Task { ... }` resumed after `Task.sleep(for: .milliseconds(250))` off the main actor and mutated `@State` (`selectedIndex`, `isReplaying`).
   - **Fix:** Annotated `@MainActor` on `toggleReplay()` and `stopReplay()` and updated `replayTask = Task { @MainActor in ... }` (`SessionDetailView.swift` lines 445–475), and applied explicit `@MainActor` / `Task { @MainActor in ... }` annotations across async helper methods in `LiveMeterView.swift`, `RoomMonitorView.swift`, and `DecibelLabApp.swift`.

6. **`DecibelArcGaugeView` `AngularGradient` Double Rotation & Spectrum Floor (`App/Sources/UI/Screens/Meter/LiveMeterView.swift`)**
   - **Finding:** `DecibelArcGaugeView` applied `.stroke(AngularGradient(..., startAngle: .degrees(150), endAngle: .degrees(390)))` in unrotated `Circle().trim(from: 0, to: ...)` space (`0°..240°`) *before* `.rotationEffect(.degrees(150))`, clamping `0°..150°` to `zoneQuiet` green and preventing the arc from reaching `zoneExtreme` red at `130 dB`. Additionally, the 9-band FFT `BarMark` lacked an explicit `yStart:` anchor for the `20 dB` chart floor.
   - **Fix (`LiveMeterView.swift` lines 560–567 & 739–759):** Changed `AngularGradient` to `startAngle: .degrees(0), endAngle: .degrees(240)` before `.rotationEffect(.degrees(150))`, and updated `BarMark` to use `yStart: .value("Floor", AppConstants.minDisplayDB), yEnd: .value("dB", band.decibels)`.

---

## Architecture & Security Checks Verified

- **`AVAudioEngine` & `Accelerate`/`vDSP` Safety:** `AudioTapBridge` (`@unchecked Sendable` + `NSLock`) copies PCM buffers into `[Float]` on the audio thread and hops via `Task { @MainActor [weak self] in ... }` without mutating `@MainActor` state inside the render tap; `removeTap(onBus: 0)` runs before `activeEngine.stop()`. `AcousticDSP` uses `vDSP_rmsqv`, `vDSP_hann_window`, `vDSP_vmul`, `vDSP_create_fftsetup`, `vDSP_ctoz`, `vDSP_fft_zrip`, and `vDSP_zvmags` with `defer { vDSP_destroy_fftsetup(fftSetup) }`.
- **SwiftData, PDF/CSV/JSON & StoreKit 2:** `NoiseSession` and `NoiseSamplePoint` define default values and cascading relationships; `NoiseReportPDFService` uses `UIGraphicsPDFRenderer` (`612x792` bounds with pagination & footer), per-call `ISO8601DateFormatter` instances, RFC-4180 CSV quoting with leading `=,+,-,@,\t,\r` formula-injection escaping (checked raw and whitespace-trimmed), and UUID-deduplicated JSON backup/restore. `DMStoreManager` verifies `Transaction.currentEntitlements` (`revocationDate == nil` + expiration check) and `AppStore.sync()` restore; `PaywallView` injects `@Environment(\.modelContext)` into `DMSyncService.syncAll`; `ShareSheet` deletes temporary exported PDF/CSV/JSON files on dismiss; `AppRouter` uses `pendingPaywallAfterSheetDismiss` to avoid SwiftUI sheet collisions; unit tests use distinct named in-memory `ModelConfiguration` stores.

---

## Static Verification Checklist (Post-Final-Edit)

All checks passed via `python3` static verification on Ubuntu Linux after the final edits (**0 errors**):
- **JSON & Assets (`6` JSON, `3` PNG):** Validated `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `App/Configuration.storekit`, `Assets.xcassets/Contents.json`, `AccentColor.colorset/Contents.json`, `AppIcon.appiconset/Contents.json`, and verified 3 `1024x1024` PNG icons (`AppIcon-Light-1024.png`, `AppIcon-Dark-1024.png`, `AppIcon-Tinted-1024.png`).
- **XML & Project Config (`4` XML/plist + `<Scheme>` heredoc):** Validated `App/Info.plist`, `App/DecibelMeter.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, and the `textwrap.dedent`-cleaned `<Scheme>` heredoc in `scripts/generate_project.rb`.
- **Swift Delimiters & Rules (`31` `.swift` files):** Verified comment- and string-aware `{}`/`()`/`[]` balance across `4` `Shared/`, `8` `Core/`, `14` `UI/`, `2` `WidgetExtension/`, and `3` `Tests/` files; confirmed `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` `TODO`/`FIXME`, `0` 1-arg `.onChange` usages, clean Widget isolation (`Shared/` symbols only, `Color.clear` for `.accessoryCircular` & `.accessoryRectangular`), and consistent identifiers (`com.helpfulbench.decibelmeter`, `com.helpfulbench.decibelmeter.widgets`, `group.com.helpfulbench.decibelmeter`, `decibellab`, `9S62582432`, `pro_lifetime_v1`, `pro_annual_v1`, `DecibelMeter.xcodeproj`).
- **Localization (`295` keys / `352` calls):** Verified 100% EN+VI coverage, non-empty UTF-8 values, `0` unused/missing keys, and 100% matching format specifiers & argument counts across all `L10n.tr(...)` calls and `App/Resources/Localizable.xcstrings`.
