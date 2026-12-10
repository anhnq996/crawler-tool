# CueLens — UX & Technical Architecture (`02-ux-and-architecture.md`)

---

## 1. Design Language: Creator Studio Optics

- **Visual Surfaces:** Cinema Obsidian dark palette (`#090D16` canvas, `#111827` cards, `#1A2333` controls) + Daylight Studio Slate light mode (`#F5F7FB` canvas, `#FFFFFF` cards), paired with Studio Indigo (`#4F46E5`), Lens Cyan (`#06B6D4`), Rec Crimson (`#EF4444`), and Voice Emerald (`#10B981`).
- **4-Tab Architecture + Onboarding & Paywall Sheets:**
  1. **`Scripts` (`ScriptsLibraryView` & `ScriptEditorSheet`):** Searchable script cards, category chips, `[PAUSE]`/`[SMILE]`/`[BREATH]` cue helpers, word count + estimated read time at target WPM, `UIDocumentPickerViewController` import (`.txt`/`.md`/`.rtf`/`.pdf`), and 1-tap `Launch Prompter`.
  2. **`Studio` (`PrompterStudioView` & `CameraPreviewRepresentable`):**
     - Full-bleed live `AVCaptureVideoPreviewLayer` (or animated Studio Demo Camera fallback on Simulator).
     - Top **Eye-Contact HUD** right beneath the Dynamic Island / front camera with script switcher, REC timer / WPM / Voice status pill, `1080p`/`4K` toggle, Front/Back flip, and Orientation Lock.
     - Scrollable script overlay with top/bottom gradient fade mask, Focal Guide Line, touch drag scrubbing, active word highlight during Voice Sync, Mirror X/Y transforms, `3-2-1` countdown, and a **Live Controls Drawer** directly inside the studio.
  3. **`Takes` (`TakesLibraryView` & `TakeDetailView`):** Chronological gallery of saved local takes (`Documents/CueLensTakes/`), inline `AVPlayer` review, 1-tap `Save to Photos` (`PHPhotoLibrary` `.addOnly`), `ShareSheet`, and safe local file cleanup on delete.
  4. **`Settings` (`SettingsView`):** StoreKit 2 membership & Restore Purchases, default studio pacing/camera settings, Bluetooth remote shortcut guide, in-app Language Switcher (`System Default`, `English`, `Tiếng Việt`), sample script seeder, UUID-deduplicated JSON backup/restore, and On-Device Privacy Policy.

---

## 2. Concurrency & Hardware Pipeline Safety

### `CameraRecorderEngine` (`AVFoundation`)
- All `AVCaptureSession` configuration, `startRunning()`, `stopRunning()`, and `AVCaptureMovieFileOutput` calls execute on a dedicated serial queue (`com.helpfulbench.teleprompter.capture`).
- `AVCaptureAudioDataOutput` delivers live `CMSampleBuffer` frames on `com.helpfulbench.teleprompter.audio` to `VoiceTrackingEngine` when hardware camera preview is active.
- `CaptureSessionBridge` protects delegate state (`recordingCompletion`, `lastFinishedResult`, `audioConsumer`) with `NSLock` and marshals UI updates onto `@MainActor` via `Task { @MainActor [weak self] in ... }`.
- In iOS Simulator (or Demo Camera mode), `SimulatorTakeVideoGenerator` writes valid H.264 `.mp4` files asynchronously via `AVAssetWriter` so recording, take review, and `AVPlayer` playback work seamlessly offline.

### `VoiceTrackingEngine` & `VoiceSyncMatcher` (`Speech`)
- `VoiceSyncMatcher` tokenizes scripts with `enumerateSubstrings(options: .byWords)` and performs bounded forward lookahead matching (`lookaheadWindow = 12`) combining exact match, prefix/stem similarity, multi-word bigram/trigram scoring, Levenshtein edit distance, and a short stopword jump guard.
- `VoiceTrackingEngine` isolates mutable `SFSpeechAudioBufferRecognitionRequest`, `SFSpeechRecognitionTask`, and fallback `AVAudioEngine` tap behind `SpeechCaptureBridge` (`NSLock`), removes taps before `engine.stop()` and on startup throw, enforces a `sessionGeneration` token against stale callbacks, auto-restarts across Apple's ~60s speech limit, and falls back cleanly to `Constant WPM` if speech recognition is unavailable or denied.

---

## 3. Persistence, StoreKit 2 & WidgetKit Isolation

- **SwiftData Schema:** `TeleprompterScript` (`@Relationship(deleteRule: .cascade)` -> `[RecordingTake]`), with all stored properties initialized with default values and relative `videoFileName` storage so app container UUID changes never break saved videos.
- **StoreKit 2 (`CLStoreManager`):** Observes `Transaction.updates` on launch, verifies `Transaction.currentEntitlements` (`revocationDate == nil` + expiration check), and supports `AppStore.sync()` restore.
- **WidgetKit (`TeleprompterWidget`):** Imports ONLY Apple frameworks and `Shared/` symbols (`AppConstants`, `L10n`, `TeleprompterEnums`, `WidgetSnapshot`, `WidgetSnapshotStore`) over App Group `group.com.helpfulbench.teleprompter`, using `Color.clear` inside `.containerBackground(for: .widget)` for `.accessoryCircular` and `.accessoryRectangular`.
