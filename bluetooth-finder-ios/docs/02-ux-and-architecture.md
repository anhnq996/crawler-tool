# SignalPing — UX & Technical Architecture (`02-ux-and-architecture.md`)

---

## 1. Design Language: Radar Sonar Minimalism

- **Aesthetic Inspiration:** Precision RF spectrum analyzer paired with an approachable consumer sonar radar.
- **Adaptive Surfaces:**
  - **Dark Mode:** Midnight Navy (`#070D18` canvas, `#0E1729` cards, `#162238` elevated meters).
  - **Light Mode:** Arctic Slate (`#F3F7FB` canvas, `#FFFFFF` cards).
  - **Brand Accent:** Electric Cyan (`#06B6D4`) + Sonar Blue (`#3B82F6`).
  - **Thermal Proximity Ramp:** `Cold` (`#38BDF8`) → `Warm` (`#F59E0B`) → `Hot` (`#F97316`) → `Found` (`#10B981`).

---

## 2. Information Architecture (4 Tabs + Finder & Paywall Flows)

1. **`Radar` Tab (`RadarScanView`)**
   - Live animated `RadarSweepCanvas` displaying concentric sonar rings, sweeping gradient ray, and proximity-mapped device blips.
   - Category filter chips (`All`, `Audio`, `Watches`, `Stylus`, `Trackers`, `Tech`, `Other`) + search bar + Demo Radar banner when running in Simulator / offline testing.
   - Live sorted list of discovered peripherals with signal bars, distance (`m`/`ft`), raw RSSI (`dBm`), and proximity zone badge → pushes `DeviceFinderView`.
2. **`DeviceFinderView` (Detail Radar & Geiger Meter)**
   - Circular thermal proximity gauge (`0–100%`), estimated distance, filtered & raw RSSI, and ping counter.
   - OLS sliding-window trend pill (`Getting Closer`, `Moving Away`, `Steady`) + 30-sample Kalman-smoothed live sparkline chart.
   - Synthesizer-based `AVAudioEngine` sonar beep + haptic pulse (`ProximityFeedbackEngine`).
   - Interactive **Demo Distance Simulator** slider (`0.2m–15.0m`) + **Auto-Walk** toggle when in Demo Mode.
   - Action bar: **Drop Pin** (opt-in `LocationPinService`), **Save Device** (`freeDeviceLimit = 2`), **I Found It!** celebration.
3. **`Saved` Tab (`SavedDevicesView` + `LastSeenMapView`)**
   - iOS 17 SwiftUI `Map` showing optional Last-Seen Map Pins with category markers.
   - Saved devices list showing live nearby distance when in range or last-known label/distance when out of range; swipe actions to **Pin** to Widget, **Edit** (`EditSavedDeviceSheet` with TX power calibration), or **Delete**.
4. **`Inspector` Tab (`DeviceInspectorView`)**
   - **Offline Unknown Tracker Watch:** Flags persistent unsaved FindMy (`0x12`/`FD44`), Tile (`0x067C`/`FEED`), or SmartTag (`FD5A`) beacons detected over repeated intervals, with 1-tap **Locate Signal** or **Mark as Mine**.
   - **Raw BLE Packet Inspector:** Displays company ID (`0x004C`, `0x012D`, etc.), Apple Continuity subtype, normalized GATT Service UUIDs, raw manufacturer hex bytes, TX power, and connectable state.
5. **`Settings` Tab (`SettingsView` + `LanguagePickerView`)**
   - Distance unit (`Meters`/`Feet`), Geiger audio, haptics, keep screen awake (`isIdleTimerDisabled`), Demo Radar toggle, live searchable in-app Language Picker (`System Default` + 23 locales).
   - Demo devices seeder, CSV export (formula-injection protected), JSON backup export/import (deduplicated), reset data, Restore Purchases, Paywall upgrade, Local-Only Privacy Policy sheet, and online HelpfulBench Privacy Policy / Support / Apple EULA links.

---

## 3. Signal Processing & Concurrency Architecture

- **1D Kalman + Outlier Guard (`RSSISignalFilter`):**
  - Rejects `127` and out-of-range RSSI glitches (`< -120` or `> 0`) before updating filter covariance or sparkline history.
  - Log-Distance Path Loss (`d = 10 ^ ((txPower - filteredRSSI) / (10 * 2.4))`, clamped `[0.1, 60.0] m`) using per-device TX calibration or advertised TX power fallback `-59 dBm`.
- **Thread-Safe CoreBluetooth & CoreLocation Delegates:**
  - `BLEScannerService` and `LocationPinService` mark `CBCentralManagerDelegate` and `CLLocationManagerDelegate` callbacks `nonisolated`, extracting only `Sendable` primitives (`UUID`, `Data`, `String`, `Int`, `Double`) before dispatching to `@MainActor`.
  - `CLLocationManager` is lazily allocated ONLY when the user explicitly taps **Drop Pin** — never during app launch or BLE scanning.
- **Persistence, StoreKit 2 & WidgetKit:**
  - SwiftData `SavedBLEDevice` + `SightingRecord` (zero `@Attribute(.unique)`, defaulted/optional fields).
  - StoreKit 2 `Transaction.updates` started at launch in `SignalPingApp.init()`.
  - `SignalPingSyncService` fetches fresh `SavedBLEDevice` rows from `ModelContext`, writes `WidgetSnapshot` to `group.com.helpfulbench.bluetoothfinder`, and reloads WidgetKit timelines.
