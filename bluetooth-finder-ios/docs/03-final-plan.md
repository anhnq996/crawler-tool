# SignalPing — Final Implementation Plan (`03-final-plan.md`)

**Target Directory:** `bluetooth-finder-ios/`  
**Targets:** `BluetoothFinder` (`com.helpfulbench.bluetoothfinder`), `BluetoothFinderWidget` (`com.helpfulbench.bluetoothfinder.widgets`), `BluetoothFinderTests` (`com.helpfulbench.bluetoothfinder.tests`)  
**SDK & Signing:** iOS 17.0, Swift 5.0, Automatic Signing (`9S62582432`), zero external SPM dependencies.

---

## 1. Target & File Inventory

### Shared (`Shared/` — compiled into App & Widget)
1. `Shared/AppConstants.swift` — Bundle IDs, App Group `group.com.helpfulbench.bluetoothfinder`, URL scheme `signalping://`, StoreKit IDs (`pro_lifetime_v1`, `pro_annual_v1`), `freeDeviceLimit = 2`, signal thresholds, external links.
2. `Shared/L10n.swift` — Live in-app locale resolver (`system` + 23 locales, `"no" -> "nb"` fallback) with compiled `.lproj` bundle lookup.
3. `Shared/BLEDeviceCategory.swift` — `BLEDeviceCategory` + `ProximityZone` shared across App & Widget targets.
4. `Shared/WidgetSnapshot.swift` — `WidgetBLEDeviceSummary`, `WidgetSnapshot`, `WidgetSnapshotStore` backed by App Group `UserDefaults`.

### Core Models & State (`App/Sources/Core/`)
5. `Core/Models/BLEEnums.swift` — `DistanceUnit`, `TrendDirection`, `RSSISample`, `BLERawAdvertisement`, `DiscoveredBLEDevice`.
6. `Core/Models/SavedBLEDevice.swift` — SwiftData `@Model` storing saved peripheral UUID, category, TX calibration, last-known RSSI/distance, and optional GPS map pin.
7. `Core/Models/SightingRecord.swift` — SwiftData `@Model` for historical sightings, manual pins, and found confirmations.
8. `Core/State/AppPreferences.swift` — `@MainActor @Observable` preferences (`useMetricUnits`, `hapticsEnabled`, `geigerAudioEnabled`, `keepScreenAwake`, `isDemoModeEnabled`, `selectedLanguageCode`, `pinnedDeviceID`).

### Core Services (`App/Sources/Core/Services/`)
9. `Core/Services/RSSISignalFilter.swift` — Outlier rejection (`127`), 1D Kalman filter, EMA helper, Log-Distance Path Loss (`m` / `ft`), 0–100% proximity score, and OLS sliding-window trend slope.
10. `Core/Services/BLEManufacturerParser.swift` — Decodes Company IDs (`0x004C` Apple Continuity subtypes, Samsung, Sony, Bose, Garmin, Fitbit, Tile, Microsoft, Google) + GATT Service UUIDs + name tokens.
11. `Core/Services/BLEScannerService.swift` — `@MainActor @Observable` `CBCentralManager` scanner with `nonisolated` Obj-C delegate callbacks, stale pruning, and Unknown Tracker Watch heuristic.
12. `Core/Services/SimulatedBLEScanner.swift` — Interactive virtual BLE radar simulator for iOS Simulator & offline testing.
13. `Core/Services/ProximityFeedbackEngine.swift` — Synthesized `AVAudioEngine` sonar ping beep + `UIImpactFeedbackGenerator` haptics with silent fallback.
14. `Core/Services/LocationPinService.swift` — Strictly opt-in `CLLocationManager` single-shot coordinate + offline-safe geocoder label service.
15. `Core/Services/BLEStoreManager.swift` — StoreKit 2 Pro Lifetime (`$7.99`) & Annual (`$3.99/yr`) manager.
16. `Core/Services/BLEBackupService.swift` — Deduplicated JSON backup/restore + formula-safe CSV export with per-call `ISO8601DateFormatter`.
17. `Core/Services/DemoDataSeeder.swift` — Seeds interactive demo saved devices and sample map pins.

### SwiftUI Design System & Screens (`App/Sources/UI/`)
18. `UI/DesignSystem/ThemeColors.swift`
19. `UI/DesignSystem/Typography.swift`
20. `UI/DesignSystem/CardSurface.swift`
21. `UI/DesignSystem/HapticEngine.swift`
22. `UI/DesignSystem/UIHelpers.swift` (`SignalPingSyncService`, `SignalBarsView`, `ProximityZoneBadge`, `SafariView`, `ShareSheet`)
23. `UI/SignalPingApp.swift` (`@main`, `AppRouter`, `ModelContainer`, idle timer sync, StoreKit launch listener)
24. `UI/Screens/Onboarding/OnboardingFlowView.swift`
25. `UI/Screens/MainTabView.swift`
26. `UI/Screens/Radar/RadarSweepCanvas.swift`
27. `UI/Screens/Radar/RadarScanView.swift`
28. `UI/Screens/Radar/DeviceFinderView.swift`
29. `UI/Screens/Saved/LastSeenMapView.swift`
30. `UI/Screens/Saved/EditSavedDeviceSheet.swift`
31. `UI/Screens/Saved/SavedDevicesView.swift`
32. `UI/Screens/Inspector/DeviceInspectorView.swift`
33. `UI/Screens/Paywall/PaywallView.swift`
34. `UI/Screens/Settings/SettingsView.swift` & `UI/Screens/Settings/LanguagePickerView.swift`

### Widget Extension (`WidgetExtension/`)
35. `WidgetExtension/Info.plist` & `WidgetExtension/WidgetExtension.entitlements`
36. `WidgetExtension/Sources/SignalPingWidgetBundle.swift`
37. `WidgetExtension/Sources/NearbyDeviceWidget.swift`

### Resources, Tests & Scripts
38. `App/Info.plist`, `App/BluetoothFinder.entitlements`, `App/Configuration.storekit`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/PrivacyInfo.xcprivacy`
39. `App/Resources/Assets.xcassets/` (`Light`/`Dark`/`Tinted` `1024×1024` RGB AppIcons), `Localizable.xcstrings` (23 locales), `InfoPlist.xcstrings` (23 locales)
40. `Tests/`: `RSSISignalFilterTests.swift`, `BLEManufacturerParserTests.swift`, `BLEBackupServiceTests.swift`, `L10nTests.swift`
41. `scripts/generate_project.rb` (24 `KNOWN_REGIONS`, separate App/Widget `PrivacyInfo.xcprivacy`)
42. `docs/05-code-audit.md`, `docs/06-app-store-compliance-audit.md`
