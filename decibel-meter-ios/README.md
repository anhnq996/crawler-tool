# DecibelLab — Calibrated Acoustic dB Meter & Noise Dosimeter (iOS & WidgetKit)

**DecibelLab** is an ad-free, local-only sound level meter, acoustic spectrum analyzer, and noise evidence logger for iOS 17+ built entirely with native Apple frameworks (**SwiftUI**, **SwiftData**, **AVAudioEngine**, **Accelerate / vDSP**, **Swift Charts**, **StoreKit 2**, **WidgetKit**) — **zero cloud servers, zero audio uploads, zero ads, zero external SPM dependencies**.

Built directly from PakTool niche & pain-point research (`data/exports/run_29_decibel-meter.md`) to solve every top 1★ complaint against incumbent decibel meter apps:
- **Zero Ads & Zero Pre-Meter Paywalls:** Open straight into the live calibrated dBA/dBC/dBZ meter with real-time FFT octave spectrum and waveform — no full-screen ads, no forced trial traps, no "free" fakeouts.
- **Real `Accelerate / vDSP` Acoustics + Calibration:** IEC 61672 A/C/Z weighting, Fast (`125 ms`) & Slow (`1000 ms`) response, `-15 dB` to `+15 dB` microphone trim calibration, true logarithmic `LAeq`, and OSHA / NIOSH daily noise dose tracking.
- **Noise Evidence Reports & Simulator Demo Generator:** Export multi-page PDF Noise Evidence Reports, formula-safe CSV logs, and lossless JSON backups, plus test every meter flow in the iOS Simulator via the built-in synthetic Demo Audio Generator.
- **Honest Pay-Once Lifetime (`$8.99`) + Annual (`$4.99/yr`):** Native StoreKit 2 (`Transaction.currentEntitlements` + `AppStore.sync()` restore) so Lifetime unlocks are never forgotten across app updates.

---

## Project Structure

- `Shared/` — Constants, `L10n` (`en`/`vi`), `SoundEnums` (`FrequencyWeighting`, `NoiseExposureZone`, `AcousticEnvironmentPreset`, `DosimeterStandard`, `DemoSignalScenario`), and `WidgetSnapshot` compiled into both App and Widget targets.
- `App/Sources/Core/` — SwiftData models (`NoiseSession`, `NoiseSamplePoint`), `AppPreferences`, `AcousticDSP` (`Accelerate`/`vDSP`), `AudioMeterEngine` (`AVAudioEngine` + synthetic Simulator signal generator), `NoiseReportPDFService` (PDF/CSV/JSON), `DMStoreManager`, and `DemoDataSeeder`.
- `App/Sources/UI/` — Acoustic Laboratory Precision design system, Onboarding, Live Meter, Room & Noise Monitor, Session History & Evidence Detail, Honest Paywall, and Settings.
- `WidgetExtension/` — Home Screen (Small & Medium) and Lock Screen exposure status widgets (`decibellab://`).
- `Tests/` — XCTest unit tests (`AcousticDSPTests`, `NoiseDoseCalculatorTests`, `NoiseBackupServiceTests`).
- `scripts/generate_project.rb` — Reproducible `xcodeproj` generator targeting iOS 17.0, Swift 5.0, Automatic Signing (Team `9S62582432`).

---

## macOS Setup, Build & Test

> Note: Code was authored on Ubuntu Linux without Xcode installed. Run project generation and tests on macOS:

```bash
cd decibel-meter-ios
gem install xcodeproj   # if not already installed
ruby scripts/generate_project.rb
open DecibelMeter.xcodeproj
```

### Run Unit Tests via CLI (macOS)

```bash
xcodebuild test \
  -project DecibelMeter.xcodeproj \
  -scheme DecibelMeter \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

### Real iPhone & Simulator Testing (Microphone & StoreKit)
1. On a physical iPhone, grant **Microphone** access when prompted (`NSMicrophoneUsageDescription`). Audio buffers are processed strictly in RAM on-device and discarded immediately after computing SPL/FFT metrics.
2. On **iOS Simulator** (or without mic permission), tap **"Enable Demo Audio Signal"** to drive the live DSP pipeline with realistic synthetic acoustic signals (Quiet Nursery, Office Conversation, City Traffic, Concert Peak, Dynamic Sweep).
3. Use `App/Configuration.storekit` (already attached to `DecibelMeter.xcscheme`) to test `$8.99` Lifetime & `$4.99/yr` Annual purchases and **Restore Purchases** locally in Xcode.
