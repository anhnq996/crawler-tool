# SignalPing — Offline Bluetooth & BLE Device Finder (iOS & WidgetKit)

**SignalPing** is an ad-free, offline-first Bluetooth / BLE device finder for iOS 17+ built entirely with native Apple frameworks (**SwiftUI**, **SwiftData**, **CoreBluetooth**, **AVFoundation**, **CoreLocation**, **MapKit**, **StoreKit 2**, **WidgetKit**) — **zero cloud servers, zero ads, zero external SPM dependencies**.

Built directly from PakTool niche & pain-point research (`data/exports/run_23_bluetooth-finder.md`) to eliminate every top 1★ complaint against incumbent Bluetooth finder apps:
- **Zero Ads & Honest Free Tier:** Unlimited live BLE scanning, Kalman-filtered distance meter (`m`/`ft`), RSSI dBm display, trend detection, Geiger audio/haptics, and **up to 2 saved devices** free forever — no weekly subscription wall just to locate a misplaced AirPod or Apple Pencil once.
- **No Location Required for BLE Scanning:** CoreBluetooth scans purely over Bluetooth radio without asking for Location permission. `NSLocationWhenInUseUsageDescription` is strictly opt-in and only requested when the user explicitly taps **Drop Pin**.
- **Interactive Demo Radar:** Built-in virtual BLE signal simulator (`SimulatedBLEScanner`) with an interactive distance slider and Auto-Walk sweep so reviewers and testers can validate Kalman smoothing, 30-sample RSSI sparklines, thermal proximity zones, Unknown Tracker Watch alerts, and Geiger sonar feedback in the iOS Simulator without Bluetooth hardware.
- **Pay-Once Lifetime Pro (`$7.99`):** Native StoreKit 2 `Transaction.currentEntitlements` + `AppStore.sync()` restore with an optional `$3.99/year` Pro Annual option.

---

## Project Structure

- `Shared/` — Constants, `L10n` (`system` + 23 locales), `BLEDeviceCategory`, `ProximityZone`, and `WidgetSnapshot` shared between App and Widget targets.
- `App/Sources/Core/` — SwiftData models (`SavedBLEDevice`, `SightingRecord`), `RSSISignalFilter` (1D Kalman + outlier rejection + log-distance path loss + OLS trend slope), `BLEManufacturerParser` (Apple Continuity, Sony, Bose, Garmin, Fitbit, Tile, Samsung, Microsoft, Google + GATT UUIDs), `BLEScannerService` (CoreBluetooth + Unknown Tracker Watch), `SimulatedBLEScanner`, `ProximityFeedbackEngine` (`AVAudioEngine` sonar beep + haptics), `LocationPinService`, `BLEStoreManager`, `BLEBackupService`, `DemoDataSeeder`, and `AppPreferences`.
- `App/Sources/UI/` — Radar Sonar Design System, Onboarding, Live Radar Sweep & Device Finder (`DeviceFinderView`), Saved Devices + iOS 17 SwiftUI `LastSeenMapView`, BLE Advertisement Inspector & Unknown Tracker Watch, Paywall, and Settings.
- `WidgetExtension/` — Home Screen (`.systemSmall`, `.systemMedium`) and Lock Screen (`.accessoryCircular`, `.accessoryRectangular`) widgets (`signalping://`).
- `Tests/` — XCTest unit tests (`RSSISignalFilterTests`, `BLEManufacturerParserTests`, `BLEBackupServiceTests`, `L10nTests`).
- `scripts/generate_project.rb` — Reproducible `xcodeproj` generator targeting iOS 17.0, Swift 5.0, Automatic Signing (Team `9S62582432`).

---

## macOS Setup, Build & Test

> Note: Code was authored on Ubuntu Linux without Xcode installed. Run project generation and tests on macOS:

```bash
cd bluetooth-finder-ios
gem install xcodeproj   # if not already installed
ruby scripts/generate_project.rb
open BluetoothFinder.xcodeproj
```

### Run Unit Tests via CLI (macOS)

```bash
xcodebuild test \
  -project BluetoothFinder.xcodeproj \
  -scheme BluetoothFinder \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

### Testing Without Physical BLE Hardware
1. Tap **Try Demo Radar** during Onboarding (or toggle **Interactive Demo Radar Mode** in Settings).
2. Open any simulated device (e.g., *AirPods Pro (Left Bud)* or *Apple Pencil (Studio)*) and drag the **Demo Distance Simulator** slider or toggle **Auto-Walk Closer & Farther** to test live RSSI sparklines, proximity zones (`Cold` → `Warm` → `Hot` → `Found`), trend pills, and Geiger sonar feedback.
3. Use `App/Configuration.storekit` (attached to `BluetoothFinder.xcscheme`) to test `$7.99` Lifetime & `$3.99/yr` Annual purchases and **Restore Purchases** locally in Xcode.
