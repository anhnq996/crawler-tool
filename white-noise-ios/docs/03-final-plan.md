# HushDrift — Final Implementation Plan (`03-final-plan.md`)

**Target Directory:** `white-noise-ios/`  
**Targets:** `WhiteNoise` (`com.helpfulbench.whitenoise`), `WhiteNoiseWidget` (`com.helpfulbench.whitenoise.widgets`), `WhiteNoiseTests` (`com.helpfulbench.whitenoise.tests`)  
**SDK & Signing:** iOS 17.0, Swift 5.0, Automatic Signing (`9S62582432`), `KNOWN_REGIONS = %w[Base en vi]`, zero external SPM dependencies.

---

## 1. File Inventory

### Shared (`Shared/` — compiled into App & Widget)
1. `Shared/AppConstants.swift` — Bundle IDs, App Group `group.com.helpfulbench.whitenoise`, URL scheme `hushdrift://`, StoreKit IDs (`pro_lifetime_v1`, `pro_annual_v1`), free vs. Pro layer limits (`1` vs `6`), EQ & fade constants.
2. `Shared/L10n.swift` — In-app live locale switcher (`system`, `en`, `vi`) backed by `UserDefaults.standard` and `group.com.helpfulbench.whitenoise`.
3. `Shared/SoundEnums.swift` — `SoundCategory`, `ProceduralSoundType` (all 9 procedural generators), `PresetCategory`, `SleepTimerPreset`, `ToneEQPreset`, `SleepFadeCurve`, `SoundLayerConfig`.
4. `Shared/WidgetSnapshot.swift` — `WidgetSoundLayerSummary`, `WidgetPresetSummary`, `WidgetSnapshot`, `WidgetSnapshotStore`.

### Core Models, State & Services (`App/Sources/Core/`)
5. `Core/Models/SavedSoundMix.swift` — SwiftData `@Model` storing custom/curated sound mixes, layer configs, EQ values, default timer, and favorites.
6. `Core/Models/SleepTimerSession.swift` — SwiftData `@Model` logging timed playback sessions and natural vs. manual completion.
7. `Core/State/AppPreferences.swift` — `@MainActor @Observable` preferences persisted to `group.com.helpfulbench.whitenoise`.
8. `Core/Services/ProceduralSoundDSP.swift` — `FixedSixLayers`, `Xorshift64PRNG`, RBJ `BiquadFilterCoefficients` + `BiquadState`, 16-row `VossMcCartneyPinkNoise`, all 9 real-time stereo procedural generators, and lock-safe `AudioRenderController`.
9. `Core/Services/SleepAudioEngine.swift` — `@MainActor @Observable` `AVAudioEngine` + `AVAudioSourceNode` controller, smooth fade-in/out sleep timer, `AVAudioSession` background/interruption/route-change handler, and `MPNowPlayingInfoCenter` + `MPRemoteCommandCenter`.
10. `Core/Services/PresetCatalogSeeder.swift` — Idempotent built-in preset catalog (Free single-layer + Pro multi-layer Baby & Tinnitus presets) + sample sleep history seeder.
11. `Core/Services/SoundBackupService.swift` — Lossless UUID-deduplicated JSON backup/restore (`SavedSoundMix` + `SleepTimerSession`) and formula-safe CSV sleep log export.
12. `Core/Services/HDStoreManager.swift` — Native StoreKit 2 (`$9.99` Lifetime / `$4.99/yr` Annual, `Transaction.currentEntitlements` + `AppStore.sync()`).

### SwiftUI Design System & Screens (`App/Sources/UI/`)
13. `UI/DesignSystem/` — `ThemeColors.swift`, `Typography.swift`, `CardSurface.swift`, `HapticEngine.swift`, `UIHelpers.swift`.
14. `UI/WhiteNoiseApp.swift` — `@main App`, `AppRouter` (`hushdrift://`), `ModelContainer([SavedSoundMix.self, SleepTimerSession.self])`, StoreKit launch listener, UI test launch flags.
15. `UI/Screens/MainTabView.swift`
16. `UI/Screens/Onboarding/OnboardingFlowView.swift`
17. `UI/Screens/Mixer/MixerView.swift`
18. `UI/Screens/Presets/PresetsView.swift` & `SaveMixSheetView.swift`
19. `UI/Screens/Timer/SleepTimerView.swift`
20. `UI/Screens/Paywall/PaywallView.swift`
21. `UI/Screens/Settings/SettingsView.swift`

### Widget Extension (`WidgetExtension/`)
22. `WidgetExtension/Info.plist` & `WidgetExtension/WidgetExtension.entitlements`
23. `WidgetExtension/Sources/WhiteNoiseWidgetBundle.swift`
24. `WidgetExtension/Sources/QuickSoundscapeWidget.swift`

### Configs, Resources, Tests & Scripts
25. `App/Info.plist` (`UIBackgroundModes: ["audio"]`), `App/WhiteNoise.entitlements`, `App/Configuration.storekit`
26. `App/Resources/Assets.xcassets/` (`AccentColor.colorset`, `AppIcon.appiconset` with 1024px Light/Dark/Tinted PNGs), `InfoPlist.xcstrings`, `Localizable.xcstrings`
27. `Tests/` — `ProceduralSoundDSPTests.swift`, `SleepTimerAndMixerTests.swift`, `SoundBackupServiceTests.swift`, `PresetCatalogAndLocalizationTests.swift`
28. `scripts/generate_project.rb`
29. `docs/05-code-audit.md`
