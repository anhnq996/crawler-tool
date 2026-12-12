# StillHum — Procedural Sleep Soundscape & White Noise Mixer (iOS & WidgetKit)

**StillHum** is a 100% offline, zero-ad, real-time procedural white noise and sleep soundscape studio for iOS 17+ built exclusively with native Apple frameworks (**SwiftUI**, **SwiftData**, **AVAudioEngine / AVAudioSourceNode**, **MediaPlayer**, **StoreKit 2**, **WidgetKit**) — **zero audio loops, zero cloud servers, zero license network checks, zero external SPM dependencies**.

Built directly from PakTool niche & pain-point research (`data/exports/run_40_white-noise.md`) to solve the highest-pain 1★ complaints against incumbent white noise apps:
- **Zero Loop Seams & Zero Network License Checks:** All 9 acoustic generators (**White Noise**, **Voss-McCartney Pink Noise**, **Brown Noise**, **Green Noise**, **Box Fan**, **Steady Rain**, **Ocean Surf**, **Cabin Drone**, **Womb & Heartbeat**) are synthesized sample-by-sample in real time via `AVAudioSourceNode` — works seamlessly on flights or offline nights.
- **Zero Mid-Night Ads & Fair Pay-Once Pricing:** Play 5 core generators with full smooth fade-in/fade-out sleep timer free forever with **0 ads**. Upgrade once via **$14.99 Lifetime** (or optional **$9.99/yr Annual**) to unlock Rain, Ocean, Cabin, and Womb sounds, blend up to **6 simultaneous layers**, shape sound with per-channel **3-band RBJ Biquad Tone EQ**, unlock **Baby Nursery & Tinnitus Relief** presets, and pin **Home & Lock Screen Widgets**.
- **Sleep-First Reliability:** `AVAudioSession` background playback (`UIBackgroundModes: ["audio"]`), smooth S-curve/linear fade-in & fade-out envelopes, automatic phone-call interruption recovery, headphone-unplug safety pause, `MPNowPlayingInfoCenter` + `MPRemoteCommandCenter` lock screen controls, and portable UUID-deduplicated JSON backup/restore.

---

## Project Structure

- `Shared/` — Constants, `L10n` (`en`/`vi`), `SoundEnums` (`ProceduralSoundType`, `PresetCategory`, `SleepTimerPreset`, `ToneEQPreset`, `SleepFadeCurve`, `SoundLayerConfig`), and `WidgetSnapshot` compiled into both App and Widget targets.
- `App/Sources/Core/` — SwiftData models (`SavedSoundMix`, `SleepTimerSession`), `AppPreferences`, `ProceduralSoundDSP` (Voss-McCartney 16-row pink noise, RBJ Biquad EQ, lock-guarded `AudioRenderController`), `SleepAudioEngine`, `PresetCatalogSeeder`, `SoundBackupService`, and `HDStoreManager` (StoreKit 2).
- `App/Sources/UI/` — Nocturnal Acoustic Sanctuary design system, Onboarding, Multi-Layer Mixer, Presets & Custom Mix Saver, Sleep Timer & History Log, Honest Paywall, and Settings.
- `WidgetExtension/` — Home Screen (`.systemSmall`, `.systemMedium`) and Lock Screen (`.accessoryCircular`, `.accessoryRectangular`) widgets (`stillhum://`).
- `Tests/` — 4 XCTest suites (`ProceduralSoundDSPTests`, `SleepTimerAndMixerTests`, `SoundBackupServiceTests`, `PresetCatalogAndLocalizationTests`) using distinct named in-memory `ModelConfiguration` stores.
- `scripts/generate_project.rb` — Reproducible `WhiteNoise.xcodeproj` generator targeting iOS 17.0, Swift 5.0, Automatic Signing (Team `9S62582432`).

---

## macOS Setup, Build & Test

> Note: Source files were authored on Ubuntu Linux without Xcode/Ruby installed. Run project generation and tests on macOS:

```bash
cd white-noise-ios
gem install xcodeproj   # if not already installed
ruby scripts/generate_project.rb
open WhiteNoise.xcodeproj
```

### Run Unit Tests via CLI (macOS)

```bash
xcodebuild test \
  -project WhiteNoise.xcodeproj \
  -scheme WhiteNoise \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGN_ALLOWED=NO
```

### Local StoreKit 2 & Background Audio Testing
1. `WhiteNoise.xcscheme` attaches `App/Configuration.storekit` (`stillhum_pro_lifetime_v1` `$14.99`, `stillhum_pro_annual_v1` `$9.99/yr`) for immediate Xcode Sandbox purchase & **Restore Purchases** (`AppStore.sync()`) testing.
2. `App/Info.plist` enables `UIBackgroundModes: ["audio"]` so continuous procedural soundscapes continue seamlessly when the screen locks.
