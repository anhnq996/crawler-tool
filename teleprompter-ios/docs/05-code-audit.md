# Static Code Audit Report — CueLens (`teleprompter-ios`)

- **Scope:** Full static audit across all `35` Swift source/test files (`4` `Shared/`, `10` `App/Sources/Core/`, `16` `App/Sources/UI/`, `2` `WidgetExtension/Sources/`, `3` `Tests/`), `App/Info.plist`, `App/Teleprompter.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Authored and audited on Ubuntu Linux without Xcode/`swiftc`/`ruby`; runtime compilation, Simulator UI tests, and physical iPhone camera/speech/StoreKit verification must run on macOS (`ruby scripts/generate_project.rb` then `xcodebuild test`).

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Blocking / Correctness Issues

- **0 P0 issues** identified (`0` missing symbols, `0` unbalanced delimiters, `0` Widget target isolation violations, `0` JSON/XML syntax failures, `0` legacy identifiers).

---

### P1 — High-Priority Concurrency, Lifecycle & Hardware Pipeline Fixes

1. **Delegate-Driven `AVCaptureMovieFileOutput` Finalization & Preview Generation Guard (`App/Sources/Core/Services/CameraRecorderEngine.swift`, `App/Sources/UI/Screens/Settings/SettingsView.swift`)**
   - **Findings:**
     - Polling for `fileSize(at:) > 0` during `stopRecordingAndSave()` risked observing an unfinalized `.mov` before `fileOutput(_:didFinishRecordingTo:from:error:)` flushed the QuickTime `moov` header.
     - `CaptureSessionBridge.configureAndStart` previously returned early on `guard let self else { return }` without resolving `completion`, risking a leaked `withCheckedContinuation`.
     - `startPreviewSession` lacked a generation token against concurrent `stopPreviewSession()`, and did not prompt `requestCameraAndMicrophonePermissions()` when `cameraAuthStatus == .notDetermined` after Demo Camera was disabled in Settings.
   - **Resolutions (`CameraRecorderEngine.swift` & `SettingsView.swift`):**
     - Replaced file polling with `NSLock`-synchronized `stopMovieRecording(onFinish:)` + `lastFinishedResult` cache in `CaptureSessionBridge`, guaranteed `completion(.failure(...))` when `self == nil` in `configureAndStart`, added `previewGeneration` + `isFinalizingRecording`/`shouldStopSessionAfterFinalize` guards on `CameraRecorderEngine`, prompted permissions cleanly when `cameraAuthStatus == .notDetermined && !preferDemoIfUnavailable`, and surfaced `cameraEngine.lastErrorMessage` in `SettingsView`.

2. **`SFSpeechRecognizer` Stale Task Cancellation & Authorization Race Guard (`App/Sources/Core/Services/VoiceTrackingEngine.swift`, `App/Sources/UI/Screens/Studio/PrompterStudioView.swift`)**
   - **Findings:**
     - Calling `stop()` while `requestSpeechAuthorization()` was suspended could allow `start(...)` to resume and start an orphaned mic tap.
     - Cancelling an old `SFSpeechRecognitionTask` during `restartRecognitionWindow(generation:)` shared `sessionGeneration`, allowing late `onError`/`isFinal` callbacks from the superseded task to trigger duplicate restarts or fall back to Constant WPM while a newer recognition task was active.
   - **Resolutions (`VoiceTrackingEngine.swift` & `PrompterStudioView.swift`):**
     - Added lock-protected `activeTaskToken` and `completedTaskToken` in `SpeechCaptureBridge` (incremented on every `start` and `stop`) so late/duplicate callbacks from cancelled or completed `SFSpeechRecognitionTask` instances are dropped deterministically.
     - Incremented `sessionGeneration` before `await requestSpeechAuthorization()`, validated `activeGeneration == sessionGeneration` upon resume, and stored `VoiceTrackingEngine.start(...)` inside `PrompterStudioView.scrollLoopTask`.

3. **Background / Disappear Recording Finalization & State Capture (`App/Sources/UI/CueLensApp.swift`, `App/Sources/UI/Screens/Studio/PrompterStudioView.swift`)**
   - **Finding:** Moving the app to `.background` while recording previously called `cameraEngine.stopPreviewSession()` directly without inserting a `RecordingTake` record (leaving orphaned `.mov` files and keeping `isPlaying == true`), and `finishRecordingAndSaveTake()` read view properties across `await`.
   - **Resolution (`CameraRecorderEngine.swift`, `CueLensApp.swift`, `PrompterStudioView.swift`):**
     - Added `ActiveRecordingMetadata` and atomic `@MainActor finalizeAndSaveTake(into:targetScript:fallbackTitle:)` on `CameraRecorderEngine`.
     - Captured `modelContext`, `preferences`, `storeManager`, and `activeScript` synchronously before `await`, finalized and saved active recordings inside a `UIApplication.shared.beginBackgroundTask` block on `scenePhase == .background` before tearing down the capture session, and paused `isPlaying`/countdown on `scenePhase != .active`.

---

## Architecture & Security Checks Verified

- **`AVFoundation` & `Speech` Concurrency:** `CaptureSessionBridge` and `SpeechCaptureBridge` isolate mutable session/request/tap state under `NSLock`, execute `AVCaptureSession` operations on a dedicated serial `DispatchQueue`, remove `AVAudioEngine` bus `0` taps before stopping and on startup error, and hop all callbacks to `@MainActor` via `Task { @MainActor [weak self] in ... }`.
- **Security-Scoped File Access:** `ScriptImportParser.importScript(from:)` and `SettingsView.handleJSONImport(_:)` wrap `Data(contentsOf:)` with `url.startAccessingSecurityScopedResource()` and `defer { if accessed { url.stopAccessingSecurityScopedResource() } }`.
- **SwiftData, Local Imports & StoreKit 2:** `TeleprompterScript` and `RecordingTake` initialize all stored fields with defaults, store relative `videoFileName` values inside `Documents/CueLensTakes/`, and clean up video files on delete. `ScriptBackupService` deduplicates script UUIDs on restore. `CLStoreManager` verifies `Transaction.currentEntitlements` (`revocationDate == nil` + expiration check) and supports `AppStore.sync()` restore. `OnboardingFlowView` sets `hasCompletedOnboarding = true` strictly after async permission/setup awaits complete.

---

## Static Verification Checklist (Post-Final-Edit)

All checks passed via `python3` static verification on Ubuntu Linux after the final edits (**0 errors**):
- **JSON & Assets (`6` JSON, `3` PNG):** Validated `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `App/Configuration.storekit` (`pro_lifetime_v1` `$14.99` NonConsumable, `pro_annual_v1` `$6.99` `P1Y`, `_developerTeamID: "9S62582432"`, `version: 3.0`), `Assets.xcassets/Contents.json`, `AccentColor.colorset/Contents.json`, `AppIcon.appiconset/Contents.json`, and 3 `1024x1024` PNG icons (`AppIcon-Light-1024.png`, `AppIcon-Dark-1024.png`, `AppIcon-Tinted-1024.png`).
- **XML & Project Config (`4` plist/entitlements + `<Scheme>` heredoc):** Validated `App/Info.plist` (`ITSAppUsesNonExemptEncryption: false`, `NSCameraUsageDescription`, `NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription`, `NSPhotoLibraryAddUsageDescription`), `App/Teleprompter.entitlements` & `WidgetExtension/WidgetExtension.entitlements` (`com.apple.security.application-groups` ONLY), `WidgetExtension/Info.plist`, and `Teleprompter.xcscheme` XML in `scripts/generate_project.rb` (`SWIFT_VERSION = '5.0'`, `IPHONEOS_DEPLOYMENT_TARGET = '17.0'`, `DEVELOPMENT_TEAM = '9S62582432'`, `KNOWN_REGIONS = %w[Base en vi]`, `Localizable.xcstrings` in both App and Widget targets).
- **Swift Delimiters & Rules (`35` `.swift` files):** Verified comment/string-aware `{}`/`()`/`[]` balance across `4` `Shared/`, `10` `Core/`, `16` `UI/`, `2` `WidgetExtension/`, and `3` `Tests/` files; confirmed `0` `Dictionary(uniqueKeysWithValues:)`, `0` `String(localized:)` outside `Shared/L10n.swift`, `0` 1-arg `.onChange`, `0` `TODO`/`FIXME`, unique `AppLanguages.storageKey` (`cuelens.selectedLanguageCode`), and Widget target isolation (`Shared/` only, `Color.clear` on `.accessoryCircular`/`.accessoryRectangular`).
- **Localization (`242` keys / `283` calls):** Verified 100% EN+VI coverage, non-empty UTF-8 values, `0` missing/unused keys, and matching format specifiers & argument counts across `Localizable.xcstrings` and `InfoPlist.xcstrings`.
