# HushDrift — UX & Technical Architecture (`02-ux-and-architecture.md`)

---

## 1. Design Language: Nocturnal Acoustic Sanctuary

- **Sleep-Friendly Adaptive Palette:**
  - Dark Nightstand Mode (`#070B14` midnight canvas, `#101726` deep nightstand cards, `#182236` elevated controls) minimizes blue-white bedroom glare at night, with an optional **Dim Nightstand Orb** toggle.
  - Daylight Mode (`#F3F6FB` soft mist canvas, `#FFFFFF` cards) keeps daytime preset editing crisp and legible.
- **Brand Accents:** Twilight Indigo `#5B5FEF`, Moonlight Cyan `#38BDF8`, Sage Emerald `#10B981`, Warm Amber `#F59E0B` (fade warning).

---

## 2. Information Architecture (4 Tabs + Modal Sheets)

1. **`Mixer` Tab (`MixerView`)**
   - Hero Now Playing card with `TimelineView`-driven Drift Sanctuary Orb, live active channel badge (`1/1 ch` Free or `N/6 ch` Pro), master volume slider, Play/Pause, and gentle Fade Out button.
   - Active Channels Deck with per-channel volume slider, mute toggle, remove button, and expandable **3-Band Biquad Tone-Shaping EQ** (`Low 180 Hz`, `Mid 1 kHz`, `High 4.5 kHz` `-12..+12 dB` + 5 quick EQ curves).
   - 9-Generator Sound Palette filterable by category (`Color Noise`, `Nature`, `Ambient Fan & Cabin`, `Infant & Comfort`).
2. **`Presets` Tab (`PresetsView` & `SaveMixSheetView`)**
   - Filterable catalog (`All`, `Sleep`, `Baby & Nursery`, `Tinnitus Relief`, `Focus`, `My Mixes`) with search bar, favorite pinning, and 1-tap launch.
   - Built-in free single-layer presets + Pro multi-layer Baby & Tinnitus presets + user-created custom mixes.
3. **`Timer` Tab (`SleepTimerView`)**
   - Circular countdown progress ring, quick duration grid (`15m`, `30m`, `45m`, `60m`, `90m`, `8 hrs`, `All Night`), `+15 min` extend button, custom slider (`5–480 min`).
   - Configurable **Gentle Fade-In (`0–30 s`)**, **Sleep Fade-Out (`3–120 s`)**, and **Fade Curve (`Smooth S-Curve` vs `Linear Ramp`)**.
   - Automatic `SleepTimerSession` history log.
4. **`Settings` Tab (`SettingsView`)**
   - StoreKit 2 Pro membership status, Upgrade, **Restore Purchases** (`AppStore.sync()`), Manage Subscriptions.
   - Audio & Bedside behavior (`Mix With Other Audio`, `Dim Nightstand Orb`, `Keep Screen Awake`, `Haptics`, `Fade Curve`).
   - Live in-app Language Picker (`System Default`, `English`, `Tiếng Việt`).
   - Load Sample Sleep History, Export Sleep Log (CSV), Export/Import JSON Backup, Reset Custom Data, Local Zero-Server Audio Privacy Sheet.

---

## 3. Real-Time Procedural DSP & Thread-Safety Architecture

```
@MainActor SleepAudioEngine
   │  updateMixer(layers, masterVolume, isPlaying)
   │  scheduleFade(from, to, durationSeconds, curve, stopAtEnd)
   ▼  [NSLock controlLock — sub-microsecond struct copy]
AudioRenderController (@unchecked Sendable)
   │  FixedSixLayers<RenderLayerControl> (Zero heap allocation / zero ARC)
   ▼
AVAudioSourceNode Render Callback (CoreAudio Real-Time Thread)
   │  [NSLock dspLock — strictly owned by render thread during playback]
   ├─ 9 Procedural Generators (White, Voss-McCartney Pink, Brown, Green,
   │    Box Fan, Steady Rain, Ocean Surf, Cabin Drone, Womb & Heartbeat)
   ├─ Stereo 3-Band RBJ Biquad EQ (Low Shelf 180Hz, Mid Peak 1kHz, High Shelf 4.5kHz)
   ├─ Sample-Accurate Fade-In / Fade-Out Envelope (S-Curve / Linear)
   └─ Master tanh() Soft Limiter -> Stereo Output Buffers
   │
   ▼  [Telemetry snapshot read every 120ms on @MainActor]
SleepAudioEngine.advanceTimerTick(now:)
   └─ Triggers fade-out when remaining <= fadeOutSeconds -> Logs SleepTimerSession
```

### Audio Session & Lock Screen Integration
- `App/Info.plist` declares `UIBackgroundModes: ["audio"]`.
- `AVAudioSession` configured with `.playback` (optional `.mixWithOthers`), handling `interruptionNotification`, `routeChangeNotification` (pauses gently on headphone disconnect), and `AVAudioEngineConfigurationChange` rebuilds via `Task { @MainActor [weak self] in ... }`.
- `MPNowPlayingInfoCenter` + `MPRemoteCommandCenter` (`play`, `pause`, `togglePlayPause`, `stop`) keep Lock Screen & Control Center synchronized.

---

## 4. Persistence, Backup, StoreKit 2 & WidgetKit

- **SwiftData Models:** `SavedSoundMix` and `SleepTimerSession` (every attribute initialized with defaults).
- **Backup & CSV Safety:** `SoundBackupService` uses per-call `ISO8601DateFormatter` instances, deduplicates by `UUID` within JSON and against `ModelContext`, and guards CSV fields against formula injection (`=`, `+`, `-`, `@`, `\t`, `\r` raw and whitespace-trimmed).
- **StoreKit 2 (`HDStoreManager`):** Listens to `Transaction.updates`, validates `Transaction.currentEntitlements` (`revocationDate == nil` + expiration check), and supports `AppStore.sync()` restore.
- **WidgetKit Isolation:** `WidgetExtension` imports only `SwiftUI`, `WidgetKit`, and `Shared/` symbols, sharing state via `group.com.helpfulbench.whitenoise`.
