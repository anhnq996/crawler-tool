# ClipSlim — Final Implementation Plan (`03-final-plan.md`)

**Target Directory:** `video-compressor-ios/`  
**Targets:** `VideoCompressor` (`com.helpfulbench.videocompressor`), `VideoCompressorWidget` (`com.helpfulbench.videocompressor.widgets`), `VideoCompressorTests` (`com.helpfulbench.videocompressor.tests`)  
**SDK & Signing:** iOS 17.0, Swift 5.0, Automatic Signing (`9S62582432`), zero external SPM dependencies.

---

## 1. Target & File Inventory

### Shared (`Shared/` — compiled into App & Widget)
1. `Shared/AppConstants.swift` — Bundle IDs, App Group `group.com.helpfulbench.videocompressor`, deep links `clipslim://`, StoreKit IDs (`pro_lifetime_v1`, `pro_annual_v1`), bitrate bounds, external URLs.
2. `Shared/L10n.swift` — In-app live locale resolver (`system`, `en`, `vi`) backed by `group.com.helpfulbench.videocompressor`.
3. `Shared/CompressionPreset.swift` — `VideoCodecChoice`, `ResolutionScaleOption`, `FrameRateCapOption`, `CompressionPreset`, and `ByteFormatting`.
4. `Shared/WidgetSnapshot.swift` — `WidgetRecentJob`, `WidgetSnapshot`, `WidgetSnapshotStore`.

### Core Models, State & Services (`App/Sources/Core/`)
5. `Core/Models/CompressionSettings.swift` — `CompressionSettings`, `VideoInspectionMetadata`, `CompressionResult`, `BatchItemStatus`, `BatchQueueItem`.
6. `Core/Models/CompressionJobRecord.swift` — SwiftData `@Model` persisting compressed video job metrics.
7. `Core/State/AppPreferences.swift` — `@MainActor @Observable` user preferences backed by `group.com.helpfulbench.videocompressor`.
8. `Core/Services/BitrateCalculator.swift` — Pure even-dimension alignment, target bitrate math, and non-bloating estimation.
9. `Core/Services/VideoCompressionEngine.swift` — Hardware-accelerated `AVAssetReader` + `AVAssetWriter` engine + `SampleVideoGenerator`.
10. `Core/Services/PhotoLibraryVideoService.swift` — `ImportedMovieFile` (`PhotosPicker` `FileRepresentation`) + `PHAssetChangeRequest` Photos export.
11. `Core/Services/VCStoreManager.swift` — Native StoreKit 2 Pro Lifetime (`$8.99`) & Annual (`$4.99/yr`) manager.
12. `Core/Services/VCBackupService.swift` — Formula-safe CSV export + deduplicated JSON backup/restore.
13. `Core/Services/DemoDataSeeder.swift` — Seeds 6 realistic sample compression job records.

### SwiftUI Design System & Screens (`App/Sources/UI/` — `video-ui`)
14. `UI/DesignSystem/` (`ThemeColors.swift`, `Typography.swift`, `CardSurface.swift`, `HapticEngine.swift`, `UIHelpers.swift`)
15. `UI/ClipSlimApp.swift` (`@main`, `AppRouter`, SwiftData `ModelContainer`, launch args)
16. `UI/Screens/Onboarding/OnboardingFlowView.swift`
17. `UI/Screens/MainTabView.swift`
18. `UI/Screens/Compress/SingleCompressView.swift`
19. `UI/Screens/Batch/BatchCompressView.swift`
20. `UI/Screens/History/CompressionHistoryView.swift`
21. `UI/Screens/Paywall/PaywallView.swift`
22. `UI/Screens/Settings/SettingsView.swift`

### Widget Extension (`WidgetExtension/` — `video-ui`)
23. `WidgetExtension/Info.plist` & `WidgetExtension/WidgetExtension.entitlements`
24. `WidgetExtension/Sources/VideoCompressorWidgetBundle.swift`
25. `WidgetExtension/Sources/StorageSavingsWidget.swift`

### Resources, Tests & Scripts
26. `App/Info.plist`, `App/VideoCompressor.entitlements`, `App/Configuration.storekit`
27. `App/Resources/Assets.xcassets/` (Light/Dark/Tinted `1024×1024` AppIcons + `AccentColor`), `InfoPlist.xcstrings`, `Localizable.xcstrings`
28. `Tests/`: `BitrateCalculatorTests.swift`, `CompressionPresetTests.swift`, `VCBackupServiceTests.swift`
29. `scripts/generate_project.rb`
