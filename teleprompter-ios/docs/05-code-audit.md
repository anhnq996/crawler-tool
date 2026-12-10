# Static Code Audit Report — CueLens (`teleprompter-ios`)

- **Scope:** Full static audit across all `38` Swift source/test files (`4` `Shared/`, `10` `App/Sources/Core/`, `18` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `4` `Tests/`), `App/Info.plist`, `App/Teleprompter.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/PrivacyInfo.xcprivacy`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, `Teleprompter.xcodeproj`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Audited on Ubuntu Linux (`code-level audit only`; no `xcodebuild`, `swiftc`, or `ruby` binary on host). Runtime compilation, Simulator UI checks, and physical-device `AVCaptureSession`/`SFSpeechRecognizer`/StoreKit 2 testing must be run on macOS (`xcodebuild test -project Teleprompter.xcodeproj -scheme Teleprompter ...`).

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Blocking / Correctness Issues

- **0 P0 issues** remaining (`0` missing symbols, `0` unbalanced delimiters, `0` Widget target isolation violations, `0` JSON/XML/pbxproj integrity failures, `0` legacy identifiers).

---

### P1 — Hardware Pipeline, VoiceSync, Prompter Layout & UI Bug Fixes

1. **Camera Lens Switching Preset Negotiation, Audio Session & Lifecycle Hardening (`App/Sources/Core/Services/CameraRecorderEngine.swift`)**
   - **Findings:**
     - Switching from a `4K` back camera session to a `1080p` front camera left the high-resolution preset active before swapping `AVCaptureDeviceInput`, risking `canAddInput`/`canSetSessionPreset` failures.
     - `AVCaptureSession` defaulted to `automaticallyConfiguresApplicationAudioSession = true` and unconditionally configured `.playAndRecord` even when microphone permission was not yet authorized; `AVCaptureSessionWasInterruptedNotification` / `AVCaptureSessionRuntimeErrorNotification` were unobserved; unexpected movie-output completion (e.g., disk full or OS interruption without explicit stop) lacked a UI notification hook.
     - Recording size lookups used `FileManager.default.attributesOfItem(atPath:)` (flagged by Apple FileTimestamp Required Reason category) rather than URL resource values.
   - **Resolutions:**
     - `configureSessionSync` removes existing `activeVideoInput`, resets `sessionPreset = .high` cleanly, attaches `newVideoInput`, and negotiates `.hd4K3840x2160` → `.hd1920x1080` → `.high` afterward.
     - Disabled `session.automaticallyConfiguresApplicationAudioSession = false`, gated audio session `.playAndRecord` + audio input on `microphoneAuthStatus == .authorized`, added `SessionObserverBag` for runtime errors and session interruptions, wired `unexpectedFinishHandler`, returned `@discardableResult Bool` from `startRecording` guarding `isDemoCameraMode || isSessionRunning`, and switched file size checks to `url.resourceValues(forKeys: [.fileSizeKey])`.

2. **23-Locale `SFSpeechRecognizer` Resolution & Restart Guard (`App/Sources/Core/Services/VoiceTrackingEngine.swift`)**
   - **Findings:**
     - `SFSpeechRecognizer()` ignored the user's selected in-app language (`en-GB`, `ja`, `ko`, `zh-Hans`, `zh-Hant`, `nb`/`no`, etc.) when system locale differed.
     - Continuous 55-second window cycling (`restartRecognitionWindow`) lacked a rapid-restart breaker if `SFSpeechRecognizer` repeatedly errored immediately or became unavailable, and did not deactivate the shared `AVAudioSession` on stop.
   - **Resolutions:**
     - Added `VoiceTrackingEngine.speechLocaleCandidates(for:)` and `resolveSpeechRecognizer(for:)` matching `.autoupdatingCurrent` and all 23 supported app locales (including `no` → `nb-NO`, `zh-Hans` → `zh-CN`, `zh-Hant` → `zh-TW`/`zh-HK`) against `SFSpeechRecognizer.supportedLocales()`.
     - Added `consecutiveSpeechRestarts` loop guard, `!recognizer.isAvailable` fallback to Constant WPM, `isUsingExternalCameraAudio` tracking, and `AVAudioSession.setActive(false, options: .notifyOthersOnDeactivation)` on `stop()`.

3. **Prompter Multi-Paragraph Truncation, Mirror Y Pivot, Orientation & Performance (`App/Sources/UI/Screens/Studio/PrompterStudioView.swift`, `UIHelpers.swift`)**
   - **Findings:**
     - Placing the script `VStack` directly inside a height-clipped `.frame(height: height)` container truncated long multi-paragraph scripts and broke `Mirror Y` transform centering; drag gestures moved opposite to expectation under `mirrorVertical`; `VoiceSyncMatcher.tokenize` ran on every 60fps tick instead of caching word count; landscape camera orientation always mapped to `0°` regardless of `.landscapeLeft` vs `.landscapeRight`; foreground resume from background left hardware camera preview stopped.
   - **Resolutions:**
     - Anchored the prompter viewport with `Color.clear.frame(width: geo.size.width, height: geo.size.height).overlay(alignment: .top)` and `.fixedSize(horizontal: false, vertical: true)` inside `.scaleEffect` on the viewport box; inverted drag delta when `mirrorVertical` is active; cached `cachedWordCount` on script changes; switched on `windowScene.interfaceOrientation` inside `OrientationLockHelper.currentVideoRotationAngle(for: .landscape)` + subscribed to `UIDevice.orientationDidChangeNotification`; restarted camera preview on `scenePhase == .active`; isolated background recording task handoff via `@MainActor BackgroundTaskBox` (`CueLensApp.swift`); added `!take.isDeleted` guards and `accessibilityReduceMotion` checks; switched playback audio session to `.playback`/`.moviePlayback` in `TakeDetailView`.

4. **Sheet Dismissal Races, StoreKit Product Loading, Temp Share Cleanup & Dynamic 23-Language UI (`SettingsView.swift`, `ScriptsLibraryView.swift`, `LanguagePickerView.swift`, `CLStoreManager.swift`, `PaywallView.swift`)**
   - Resolved back-to-back `.sheet` presentation races (`showDocumentPicker` → `isCreatingNewScript`, `showBackupImporter` → result alert) via `onDismiss` queuing, cleaned up stale temporary share files before new exports, added explicit accessibility labels on icon/stepper buttons, expanded `Shared/L10n.swift` to all `24` `AppLanguages.all` entries (`"system"` + `23` locales with `"no" -> "nb"` fallback), added searchable localized `LanguagePickerView.swift`, added bundled localized `PrivacyPolicySheetView.swift`, tracked `hasLoadedStoreProducts` in `CLStoreManager.swift` so `PaywallView` retries live StoreKit loading if offline cold launch failed, updated `CLStoreManager.refreshLocalizedCopy(locale:)`, and updated `PaywallView` Guideline 3.1.2 disclosures (rendering Annual auto-renewal & 24h cancellation terms unconditionally whenever the Annual package is present).

---

## Architecture & Security Checks Verified

- **`AVFoundation` & `Speech` Concurrency:** `CaptureSessionBridge` and `SpeechCaptureBridge` isolate mutable session/request/tap state under `NSLock`, run `AVCaptureSession` work on a dedicated serial `DispatchQueue`, remove `AVAudioEngine` bus `0` taps cleanly, and hop callbacks safely to `@MainActor`.
- **Security-Scoped File Access:** `ScriptImportParser.importScript(from:)` and `SettingsView.handleJSONImport(_:)` balance `startAccessingSecurityScopedResource()` / `stopAccessingSecurityScopedResource()` via `defer`.
- **SwiftData, Local Imports & StoreKit 2:** No Required Reason APIs beyond `UserDefaults` (`CA92.1`, `1C8F.1`). Widget extension remains isolated (`Shared/` + Apple frameworks only).

---

## Static Verification Checklist (Post-Final-Edit, Linux Host)

All static verification checks passed on Ubuntu Linux after the final edits:
- **Xcode Project & Scheme (`Teleprompter.xcodeproj` + `scripts/generate_project.rb`):** `0` unresolved UUIDs across `158` objects, balanced delimiters, valid scheme XML targeting `Teleprompter` / `TeleprompterWidget` / `TeleprompterTests`, `24` `KNOWN_REGIONS`, `SWIFT_VERSION = 5.0`, `IPHONEOS_DEPLOYMENT_TARGET = 17.0`, Team `9S62582432`, separate App (`App/Resources/PrivacyInfo.xcprivacy`) and Widget (`WidgetExtension/PrivacyInfo.xcprivacy`) manifest bindings, and `Localizable.xcstrings` in both App and Widget resource phases.
- **Swift Delimiters & Guardrails (`38` `.swift` files):** Verified balanced `{}`/`()`/`[]` across all files, `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` 1-arg `.onChange`, unique `cuelens.selectedLanguageCode` key, and pure `Shared/` + Apple framework isolation in `WidgetExtension/`.
- **23-Language Localization Coverage (`L10nTests.swift`, `Localizable.xcstrings`, `InfoPlist.xcstrings`):** `268` active UI keys × `23` locales (`6,164` translated units) + `5` `InfoPlist` keys × `23` locales (`115` translated units) = `100%` coverage, `0` unused keys, `0` missing keys, and exact format specifier parity across all locales.
- **Compliance Checks (`validate-privacy-manifest.py`, `accessibility-audit.py`, `app-store-compliance-guard.sh`):** Privacy manifests valid (`exit 0`); Accessibility audit `critical=0 high=0 medium=0`; Compliance Guard `CLEAR. (critical=0 high=2 medium=2)`. See `docs/06-app-store-compliance-audit.md` for details.
