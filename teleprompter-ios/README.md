# CueLens — Eye-Contact Teleprompter, Voice Sync & Video Recorder (iOS & WidgetKit)

**CueLens** is an ad-free, 100% on-device teleprompter and camera studio for iOS 17+ built entirely with native Apple frameworks (**SwiftUI**, **SwiftData**, **AVFoundation**, **Speech**, **PDFKit**, **Photos**, **AVKit**, **StoreKit 2**, **WidgetKit**) — **zero cloud servers, zero ads, zero third-party SDK dependencies**.

Built directly from PakTool niche & pain-point research (`data/exports/run_52_teleprompter.md`) to eliminate every top 1★ complaint against incumbent teleprompter apps:
- **Zero Fragile Dropbox / Google Drive Lockouts:** Reliable native local file import via `UIDocumentPickerViewController` (`.txt`, `.md`, `.rtf`, and `.pdf` via `PDFKit` text extraction) plus lossless UUID-deduplicated JSON script backup/restore.
- **On-Device Voice-Activated Scroll (`Speech`):** Matches spoken words in real time using a bounded fuzzy lookahead window (`VoiceSyncMatcher`) so skipped or slightly misheard words never stall scrolling, and pauses automatically when you pause.
- **Ultra-Fine `1 WPM` Speed Control + Live Overlay:** Adjust `60–260 WPM` in `1 WPM` increments, font size, text/background opacity, margins, focal guide line, orientation lock, and **Mirror X/Y** for beam-splitter glass prompter rigs without ever leaving the camera preview.
- **Never Paywall Saving Takes:** Free tier includes 1080p HD recording, saving local video takes, Photos Library export, constant `1 WPM` scrolling, up to 5 user scripts, and **0 ads forever**.
- **Honest Pay-Once Lifetime (`$14.99`) + Annual (`$6.99/yr`):** Native StoreKit 2 (`Transaction.currentEntitlements` + `AppStore.sync()` restore) unlocking unlimited scripts, Voice Sync, 4K recording, Mirror X/Y, Bluetooth remote shortcuts, and Widgets.

---

## Project Structure

- `Shared/` — Constants, `L10n` (System Default + 23 languages), `TeleprompterEnums`, and `WidgetSnapshot` compiled into both App and Widget targets.
- `App/Sources/Core/` — SwiftData models (`TeleprompterScript`, `RecordingTake`), `AppPreferences`, `VoiceSyncMatcher`, `VoiceTrackingEngine`, `CameraRecorderEngine` (hardware `AVCaptureSession` + Simulator Studio Demo Camera & `AVAssetWriter` take generator), `ScriptImportParser`, `ScriptBackupService`, `DemoScriptSeeder`, and `CLStoreManager`.
- `App/Sources/UI/` — Creator Studio Optics design system, Onboarding, Scripts Library & Editor, Studio Prompter + Live Controls Drawer, Takes Library & `AVPlayer` Review, Paywall, Settings, Searchable `LanguagePickerView`, and `PrivacyPolicySheetView`.
- `WidgetExtension/` — Home Screen (Small & Medium) and Lock Screen quick-prompt & takes widgets (`cuelens://`) with dedicated `PrivacyInfo.xcprivacy`.
- `Tests/` — XCTest unit tests (`L10nTests`, `VoiceSyncMatcherTests`, `ScriptImportParserTests`, `ScriptBackupServiceTests`).
- `Teleprompter.xcodeproj` & `scripts/generate_project.rb` — Generated Xcode project and reproducible generator targeting iOS 17.0, Swift 5.0, Automatic Signing (Team `9S62582432`), 24 `KNOWN_REGIONS`.

---

## macOS Setup, Build & Test

> Note: Authored on Ubuntu Linux without Xcode installed. Run project generation and tests on macOS:

```bash
cd teleprompter-ios
gem install xcodeproj   # if not already installed
ruby scripts/generate_project.rb
open Teleprompter.xcodeproj
```

### Run Unit Tests via CLI (macOS)

```bash
xcodebuild test \
  -project Teleprompter.xcodeproj \
  -scheme Teleprompter \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGN_ALLOWED=NO
```

### Real iPhone & Simulator Testing
1. On a physical iPhone, grant **Camera**, **Microphone**, and **Speech Recognition** permissions when prompted, and grant **Add Photos Only** when exporting a take to your Photo Library.
2. On **iOS Simulator**, **Studio Demo Camera** activates automatically so you can test `3-2-1` countdowns, `1 WPM` scrolling, simulated Voice Sync, local `.mp4` take generation, and playback in `Takes`.
3. Use `App/Configuration.storekit` (attached to `Teleprompter.xcscheme`) to test `$14.99` Lifetime & `$6.99/yr` Annual purchases and **Restore Purchases** locally in Xcode.
