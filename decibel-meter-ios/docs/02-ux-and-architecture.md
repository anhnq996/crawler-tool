# DecibelLab — UX & Technical Architecture (`02-ux-and-architecture.md`)

---

## 1. Design Language: Acoustic Laboratory Precision

- **Aesthetic Inspiration:** Precision handheld Class-1 sound level meters (Brüel & Kjær / Extech) paired with modern Apple Health & Swift Charts clarity.
- **Adaptive Light & Dark Surfaces:**
  - Dark Lab Mode (`#0B1018` canvas, `#131B26` instrument deck, `#1B2636` elevated controls) for studio, concert, and dark nursery checks without screen glare.
  - Daylight Instrument Mode (`#F4F7FA` canvas, `#FFFFFF` elevated cards) for bright outdoor/workplace legibility.
- **Acoustic Zone Color Coding (`NoiseExposureZone`):**
  - **Quiet (`< 50 dB`):** Emerald `#10B981`
  - **Moderate (`50–69.9 dB`):** Sky/Cyan `#0EA5E9`
  - **Loud (`70–84.9 dB`):** Amber `#F59E0B`
  - **Hazardous (`85–99.9 dB`):** Orange-Red `#F97316`
  - **Extreme (`>= 100 dB`):** Crimson `#EF4444`

---

## 2. Information Architecture (4 Tabs + Modal Sheets)

1. **`Live Meter` Tab (`LiveMeterView`)**
   - Radial / Arc dB gauge (`20–130 dB`) with monospaced numeric readout, OSHA/WHO safety badge, and active weighting pill (`dBA` / `dBC` / `dBZ`).
   - Quick toggles for **Weighting (`A` / `C` / `Z`)** and **Time Response (`Fast 125ms` / `Slow 1000ms`)**.
   - Live Swift `Charts` scrolling dB timeline + 9-band FFT octave spectrum (`63 Hz` – `16 kHz`).
   - Live KPIs: **MIN**, **AVG**, **MAX**, and logarithmic **LAeq**.
   - **Record & Save Session** bar + **Demo Audio Signal** toggle for Simulator or permission-free evaluation.
2. **`Monitor` Tab (`RoomMonitorView`)**
   - Preset selector: *Baby Nursery (`55 dB`)*, *Sleep Room (`45 dB`)*, *Study & Focus (`60 dB`)*, *Neighbor Dispute (`65 dB`)*, *Studio & Workshop (`85 dB`)*, *Custom*.
   - Pro threshold slider (`30–120 dB`) + haptic alert toggle + live Exceedance Event log.
   - **OSHA / NIOSH Daily Noise Dose Dosimeter** gauge & allowable exposure duration estimate.
   - **Microphone Calibration Card:** `-15.0 dB` to `+15.0 dB` fine trim in `0.5 dB` steps with instant `Reset to 0.0 dB` button.
3. **`History` Tab (`SessionHistoryView` & `SessionDetailView`)**
   - Chronological list of saved measurement sessions (filterable/searchable, swipe-to-delete).
   - `SessionDetailView` with full Swift `Charts` SPL timeline replay, threshold reference rule, exceedance markers, and 1-tap **Export PDF Evidence Report** (`UIGraphicsPDFRenderer`) + **ShareSheet**.
4. **`Settings` Tab (`SettingsView`)**
   - DecibelLab Pro membership status, Upgrade & **Restore Purchases** (`AppStore.sync()`).
   - Default acoustic preferences (Weighting, Response Speed, Dosimeter Standard NIOSH/OSHA, Keep Screen Awake, Haptics).
   - In-app Language Picker (`System Default`, `English`, `Tiếng Việt`) applying immediately via `.lproj` bundle resolution.
   - **Seed Sample Sessions**, **Export CSV** (formula-injection protected), **Export / Restore JSON Backup** (ID-deduplicated), Reset All Data, and Local Privacy Policy sheet.

---

## 3. Real-Time Audio DSP & Thread-Safety Architecture

```
AVAudioEngine.inputNode (Real-time I/O thread)
   │  installTap(onBus: 0, bufferSize: 2048)
   │  [Pure static copy of Float PCM samples + sampleRate]
   ▼
Task { @MainActor [weak self] in ... }   ──► NEVER touches @MainActor state on I/O thread!
   │
   ▼
AcousticDSP.analyzeFrame(samples:sampleRate:weighting:userOffsetDB:)
   ├─ vDSP_rmsqv        ──► Unweighted RMS -> dBFS
   ├─ vDSP_hann_window  ──► Hann-windowed frame
   ├─ vDSP_fft_zrip     ──► Radix-2 real-to-complex FFT
   ├─ vDSP_zvmags       ──► Power spectrum across 9 octave bands (63Hz..16kHz)
   └─ IEC 61672 Gain    ──► A / C / Z frequency weighting + calibration offset
   │
   ▼
Exponential Fast (125ms) / Slow (1000ms) smoothing + LAeq accumulator + Exceedance check
```

### Offline Synthetic Demo Audio Generator
- When running in the iOS Simulator (or when the user taps **Demo Audio Signal**), `AudioMeterEngine` generates deterministic multi-harmonic PCM frames (e.g. `63 Hz` room hum + `440 Hz` voice band + ambient noise) modulated for the chosen `DemoSignalScenario` and routes those `[Float]` frames through the exact same `AcousticDSP.analyzeFrame(...)` pipeline.
- Audio buffers live strictly in transient memory and are never written to disk as `.wav`/`.m4a` files, ensuring zero storage bloat and complete acoustic privacy.

---

## 4. Persistence, Exports, StoreKit 2 & WidgetKit

- **SwiftData Schema:** `NoiseSession` (`@Relationship(deleteRule: .cascade)` -> `[NoiseSamplePoint]`), every stored attribute initialized with default values.
- **PDF Noise Evidence Report (`NoiseReportPDFService`):** US Letter (`612 × 792 pt`) rendered natively with `UIGraphicsPDFRenderer` (Brand Header, Session KPIs, Custom `CGContext` SPL-over-time line chart + threshold line, paginated sample log, and non-certified smartphone accuracy disclaimer).
- **CSV & JSON Safety:** CSV fields escape leading `=`, `+`, `-`, `@`, `\t`, `\r` (both raw and whitespace-trimmed first characters). JSON backup uses per-call `ISO8601DateFormatter` instances and deduplicates session/sample UUIDs on restore.
- **StoreKit 2 (`DMStoreManager`):** Starts `Transaction.updates` listener at app launch, verifies `Transaction.currentEntitlements` (`revocationDate == nil`), and runs `AppStore.sync()` on Restore Purchases.
- **WidgetKit Isolation:** `WidgetExtension` imports only `Shared/` (`AppConstants`, `L10n`, `SoundEnums`, `WidgetSnapshot`, `WidgetSnapshotStore`) — zero SwiftData or `Core/` imports — and updates via `group.com.helpfulbench.decibelmeter`.
