# StillHum — UX & Technical Architecture (`02-ux-and-architecture.md`)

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
   - **25-Sound Hybrid Library** filterable across **6 categories** (`Color Noise`, `Rain & Storm`, `Nature & Water`, `Cozy & Hearth`, `Fan & Transit`, `Baby & Tonal`), with **9 Free sounds** and **15-second live preview** on all **16 Pro sounds** (plus auto-restore of the prior Free sound and non-logged preview session).
2. **`Presets` Tab (`PresetsView` & `SaveMixSheetView`)**
   - Filterable catalog (`All`, `Sleep`, `Baby & Nursery`, `Tinnitus Relief`, `Focus`, `My Mixes`) with search bar, favorite pinning, and 1-tap launch.
   - **12 built-in presets** (4 Free single-layer presets + 8 Pro multi-layer presets including Baby & Tinnitus) + user-created custom mixes (Pro).
3. **`Timer` Tab (`SleepTimerView`)**
   - Circular countdown progress ring, quick duration grid (`15m`, `30m`, `45m`, `60m`, `90m`, `8 hrs`, `All Night`), `+15 min` extend button, custom slider (`5–480 min`).
   - Configurable **Gentle Fade-In (`0–30 s`)**, **Sleep Fade-Out (`3–120 s`)**, and **Fade Curve (`Smooth S-Curve` vs `Linear Ramp`)**.
   - Automatic `SleepTimerSession` history log.
4. **`Settings` Tab (`SettingsView`)**
   - StoreKit 2 Pro membership status, Upgrade (`$8.99/yr` w/ 7-Day Free Trial or `$14.99` Lifetime), **Restore Purchases** (`AppStore.sync()`), Manage Subscriptions.
   - Audio & Bedside behavior (`Mix With Other Audio`, `Dim Nightstand Orb`, `Keep Screen Awake`, `Haptics`, `Fade Curve`).
   - Live in-app Language Picker across **23 languages**.
   - Load Sample Sleep History, Pro-gated Export Sleep Log (CSV) & Export/Import JSON Backup, Reset Custom Data, Local Zero-Server Audio Privacy Sheet.

---

## 3. Hybrid Real-Time Audio Engine & Thread-Safety Architecture

```
@MainActor SleepAudioEngine
   │  8-entry LRU StereoLoopBuffer cache (bundle .m4a -> Int16 stereo PCM)
   │  15-second live Pro preview state machine (pauses Sleep Timer, restores Free layer)
   │  updateMixer(layers, masterVolume, isPlaying) + updateSampleBuffers(_:)
   │  scheduleFade(from, to, durationSeconds, curve, stopAtEnd)
   ▼  [NSLock controlLock — sub-microsecond struct copy]
AudioRenderController (@unchecked Sendable)
   │  FixedSixLayers<RenderLayerControl> (Zero heap allocation / zero ARC)
   │  Real-time retired-buffer handoff via drainRetiredBuffers(now:) on MainActor
   ▼
AVAudioSourceNode Render Callback (CoreAudio Real-Time Thread)
   │  [NSLock dspLock — strictly owned by render thread during playback]
   ├─ 6 Procedural Color/Organic Generators (White, Voss-McCartney Pink, Brown,
   │    Green, Box Fan, Womb & Heartbeat) + Procedural Fallbacks
   ├─ 19 Seamless StereoLoopBuffer Players (100ms equal-power wrap crossfade, linear interp)
   ├─ Stereo 3-Band RBJ Biquad EQ (Low Shelf 180Hz, Mid Peak 1kHz, High Shelf 4.5kHz)
   ├─ Sample-Accurate Fade-In / Fade-Out Envelope (S-Curve / Linear)
   └─ Master tanh() Soft Limiter -> Stereo Output Buffers
   │
   ▼  [Telemetry snapshot read every 120ms on @MainActor]
SleepAudioEngine.advanceTimerTick(now:)
   └─ Advances 15s Pro preview countdown or Sleep Timer fade-out -> Logs SleepTimerSession
```

### Audio Session & Lock Screen Integration
- `App/Info.plist` declares `UIBackgroundModes: ["audio"]`.
- `AVAudioSession` configured with `.playback` (optional `.mixWithOthers`), handling `interruptionNotification`, `routeChangeNotification` (pauses gently on headphone disconnect), and `AVAudioEngineConfigurationChange` rebuilds via `Task { @MainActor [weak self] in ... }`.
- `MPNowPlayingInfoCenter` + `MPRemoteCommandCenter` (`play`, `pause`, `togglePlayPause`, `stop`) keep Lock Screen & Control Center synchronized.

---

## 4. Persistence, Backup, StoreKit 2 & WidgetKit

- **SwiftData Models:** `SavedSoundMix` and `SleepTimerSession` (every attribute initialized with defaults).
- **Backup & CSV Safety (Pro):** `SoundBackupService` uses per-call `ISO8601DateFormatter` instances, deduplicates by `UUID` within JSON and against `ModelContext`, and guards CSV fields against formula injection (`=`, `+`, `-`, `@`, `\t`, `\r` raw and whitespace-trimmed).
- **StoreKit 2 (`HDStoreManager`):** Listens to `Transaction.updates`, validates `Transaction.currentEntitlements` (`revocationDate == nil` + expiration check), checks `isEligibleForIntroOffer` for the 7-day Annual trial, and supports `AppStore.sync()` restore.
- **WidgetKit Isolation:** `WidgetExtension` imports only `SwiftUI`, `WidgetKit`, and `Shared/` symbols, sharing state via `group.com.helpfulbench.whitenoise` (and excludes `App/Resources/Sounds/` to stay lean).
