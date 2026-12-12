# StillHum — Hybrid Sleep Soundscape & White Noise Mixer (iOS & WidgetKit)

**StillHum** is a 100% offline, zero-ad, hybrid procedural + field-recording white noise and sleep soundscape studio for iOS 17+ built exclusively with native Apple frameworks (**SwiftUI**, **SwiftData**, **AVAudioEngine / AVAudioSourceNode**, **MediaPlayer**, **StoreKit 2**, **WidgetKit**) — **zero cloud servers, zero license network checks, zero external SPM dependencies**.

Built directly from PakTool niche & pain-point research (`data/exports/run_40_white-noise.md`) to solve the highest-pain 1★ complaints against incumbent white noise apps:
- **25-Sound Hybrid Library (6 Procedural DSP + 19 CC0/PD Field Recordings):** Combines real-time `AVAudioSourceNode` synthesis (**White**, **Voss-McCartney Pink**, **Brown**, **Green**, **Box Fan**, **Womb & Heartbeat**) with **19 bundled CC0/Public Domain stereo `.m4a` acoustics** (`App/Resources/Sounds/`) seamlessly looped via 100ms equal-power crossfades (`StereoLoopBuffer`) — works 100% offline on flights with zero loop seams.
- **Zero Mid-Night Ads & Honest Pro Unlocks:** Free forever gives **9 core sounds**, **15-second live Pro previews**, **4 single-layer presets**, and full smooth fade-in/fade-out sleep timer with **0 ads**. Upgrade via **Annual Pro (`$8.99/yr` with 7-Day Free Trial)** or **Lifetime Pro (`$14.99` Pay Once w/ Family Sharing)** to unlock all **25 sounds**, up to **6 simultaneous channels**, per-channel **3-band RBJ Biquad Tone EQ**, all **12 presets** (including Baby Nursery & Tinnitus Relief), **unlimited custom mixes**, **JSON/CSV backup**, and **Home & Lock Screen Widgets**.
- **Sleep-First Reliability:** `AVAudioSession` background playback (`UIBackgroundModes: ["audio"]`), smooth S-curve/linear fade-in & fade-out envelopes, automatic phone-call interruption recovery, headphone-unplug safety pause, `MPNowPlayingInfoCenter` + `MPRemoteCommandCenter` lock screen controls, and portable UUID-deduplicated JSON backup/restore.

---

## Project Structure

- `Shared/` — Constants, `L10n` (`23` languages via `Localizable.xcstrings`), `SoundEnums` (`SoundCategory`, `ProceduralSoundType`, `PresetCategory`, `SleepTimerPreset`, `ToneEQPreset`, `SleepFadeCurve`, `SoundLayerConfig`), and `WidgetSnapshot` compiled into both App and Widget targets.
- `App/Resources/Sounds/` — 19 curated CC0/Public Domain stereo `.m4a` field recordings (`30.25 MB` total; provenance in `docs/07-audio-licenses.md`).
- `App/Sources/Core/` — SwiftData models (`SavedSoundMix`, `SleepTimerSession`), `AppPreferences`, `ProceduralSoundDSP` (Voss-McCartney 16-row pink noise, `StereoLoopBuffer`, RBJ Biquad EQ, lock-guarded `AudioRenderController`), `SleepAudioEngine` (8-entry LRU cache + 15s live Pro preview), `PresetCatalogSeeder` (12 built-in presets), `SoundBackupService`, and `HDStoreManager` (StoreKit 2).
- `App/Sources/UI/` — Nocturnal Acoustic Sanctuary design system, Onboarding, Multi-Layer Mixer, Presets & Custom Mix Saver, Sleep Timer & History Log, Honest Paywall, and Settings.
- `WidgetExtension/` — Home Screen (`.systemSmall`, `.systemMedium`) and Lock Screen (`.accessoryCircular`, `.accessoryRectangular`) widgets (`stillhum://`), excluding `App/Resources/Sounds/`.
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
1. `WhiteNoise.xcscheme` attaches `App/Configuration.storekit` (`stillhum_pro_annual_v1` `$8.99/yr` w/ `7-Day Free Trial`, `stillhum_pro_lifetime_v1` `$14.99` Family Sharing) for immediate Xcode Sandbox purchase & **Restore Purchases** (`AppStore.sync()`) testing.
2. `App/Info.plist` enables `UIBackgroundModes: ["audio"]` so continuous hybrid soundscapes continue seamlessly when the screen locks.
