# DecibelLab — Final Implementation Plan (`03-final-plan.md`)

**Target Directory:** `decibel-meter-ios/`  
**Targets:** `DecibelMeter` (`com.helpfulbench.decibelmeter`), `DecibelMeterWidget` (`com.helpfulbench.decibelmeter.widgets`), `DecibelMeterTests` (`com.helpfulbench.decibelmeter.tests`)  
**SDK & Signing:** iOS 17.0, Swift 5.0, Automatic Signing (`9S62582432`), `KNOWN_REGIONS = %w[Base en vi]`, zero external SPM dependencies.

---

## 1. Target & File Inventory

### Shared (`Shared/` — compiled into App & Widget)
1. `Shared/AppConstants.swift` — Bundle IDs, App Group `group.com.helpfulbench.decibelmeter`, deep links `decibellab://`, StoreKit IDs (`pro_lifetime_v1`, `pro_annual_v1`), acoustic constants, free tier limit (`5` saved sessions), external URLs.
2. `Shared/L10n.swift` — In-app live locale switcher (`system`, `en`, `vi`) backed by `UserDefaults.standard` and `group.com.helpfulbench.decibelmeter`.
3. `Shared/SoundEnums.swift` — `FrequencyWeighting` (A/C/Z), `MeterResponseSpeed` (Fast/Slow), `NoiseExposureZone`, `AcousticEnvironmentPreset`, `DosimeterStandard` (NIOSH/OSHA), `DemoSignalScenario` — all localized via direct `L10n.tr(...)` literals.
4. `Shared/WidgetSnapshot.swift` — `WidgetSessionSummary`, `WidgetSnapshot`, `WidgetSnapshotStore` over App Group `UserDefaults`.

### Core Models, State & Services (`App/Sources/Core/`)
5. `Core/Models/NoiseSession.swift` — SwiftData `@Model` recording session summary, `LAeq`, `min/avg/max`, weighting, calibration offset, exceedance count, NIOSH/OSHA dose, and cascading `samplePoints`.
6. `Core/Models/NoiseSamplePoint.swift` — SwiftData `@Model` per-second timestamped SPL sample points.
7. `Core/State/AppPreferences.swift` — `@MainActor @Observable` preferences persisted to `group.com.helpfulbench.decibelmeter`.
8. `Core/Services/AcousticDSP.swift` — `Accelerate`/`vDSP` RMS (`vDSP_rmsqv`), dBFS, calibrated SPL, IEC 61672 A/C/Z weighting gains, radix-2 FFT 9-band spectrum (`vDSP_fft_zrip`), `LAeq`, and NIOSH/OSHA noise dose calculations.
9. `Core/Services/AudioMeterEngine.swift` — `@MainActor @Observable` real-time `AVAudioEngine` tap bridged safely via `Task { @MainActor in ... }` + synthetic Demo Audio Generator for iOS Simulator.
10. `Core/Services/NoiseReportPDFService.swift` — Multi-page `UIGraphicsPDFRenderer` Noise Evidence Reports (single-session & summary), formula-safe CSV export, and deduplicated JSON backup/restore.
11. `Core/Services/DMStoreManager.swift` — Native StoreKit 2 (`$8.99` Lifetime / `$4.99/yr` Annual, `AppStore.sync()` restore, UI test overrides).
12. `Core/Services/DemoDataSeeder.swift` — Seeds 4 realistic sample noise sessions with time-series points on demand.

### SwiftUI Design System & Screens (`App/Sources/UI/`)
13. `UI/DesignSystem/` — `ThemeColors.swift`, `Typography.swift`, `CardSurface.swift`, `HapticEngine.swift`, `UIHelpers.swift` (`DMSyncService.syncAll`, `ShareSheet`, `SafariView`).
14. `UI/DecibelLabApp.swift` — `@main App`, `AppRouter` (`decibellab://`), `ModelContainer([NoiseSession.self, NoiseSamplePoint.self])`, StoreKit launch listener, UI test launch flags.
15. `UI/Screens/Onboarding/OnboardingFlowView.swift`
16. `UI/Screens/MainTabView.swift`
17. `UI/Screens/Meter/LiveMeterView.swift`
18. `UI/Screens/Monitor/RoomMonitorView.swift`
19. `UI/Screens/History/SessionHistoryView.swift` & `SessionDetailView.swift`
20. `UI/Screens/Paywall/PaywallView.swift`
21. `UI/Screens/Settings/SettingsView.swift`

### Widget Extension (`WidgetExtension/`)
22. `WidgetExtension/Info.plist` & `WidgetExtension/WidgetExtension.entitlements`
23. `WidgetExtension/Sources/DecibelMeterWidgetBundle.swift`
24. `WidgetExtension/Sources/QuickMeterWidget.swift`

### Project Configs, Resources, Tests & Scripts
25. `App/Info.plist`, `App/DecibelMeter.entitlements`, `App/Configuration.storekit`
26. `App/Resources/Assets.xcassets/` (`AccentColor.colorset`, `AppIcon.appiconset` with 1024px Light/Dark/Tinted PNGs), `InfoPlist.xcstrings`, `Localizable.xcstrings`
27. `Tests/` — `AcousticDSPTests.swift`, `NoiseDoseCalculatorTests.swift`, `NoiseBackupServiceTests.swift`
28. `scripts/generate_project.rb`
29. `docs/05-code-audit.md` (produced after full static audit)
