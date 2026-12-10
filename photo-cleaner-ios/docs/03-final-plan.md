# CleanRoll — Final Implementation Plan (`03-final-plan.md`)

**Target Directory:** `photo-cleaner-ios/`  
**Targets:** `PhotoCleaner` (`com.helpfulbench.photocleaner`), `PhotoCleanerWidget` (`com.helpfulbench.photocleaner.widgets`), `PhotoCleanerTests` (`com.helpfulbench.photocleaner.tests`)  
**SDK & Signing:** iOS 17.0, Swift 5.0, Automatic Signing (`9S62582432`), zero external SPM dependencies.

---

## 1. Target & File Inventory

### Shared (`Shared/` — compiled into App & Widget)
1. `Shared/AppConstants.swift` — Bundle IDs, App Group `group.com.helpfulbench.photocleaner`, deep links `cleanroll://`, StoreKit IDs (`pro_lifetime_v1`, `pro_annual_v1`), daily limit (`50`), video threshold (`20 MB`).
2. `Shared/L10n.swift` — In-app live locale resolver (`system`, `en`, `vi`).
3. `Shared/ByteFormatting.swift` — Consistent MB/GB & duration formatting across App & Widget.
4. `Shared/WidgetSnapshot.swift` — `WidgetStorageSummary` and `WidgetSnapshotStore` over App Group `UserDefaults`.

### Core Models & State (`App/Sources/Core/`)
5. `Core/Models/CleanerEnums.swift` — `CleanerCategory`, `SensitivityPreset`, `VideoCompressionPreset`, `SwipeDeckFilter`, `ScreenshotAgeFilter`, `PhotoAssetItem`, `PhotoCluster`, `StorageBreakdown`.
6. `Core/Models/CleaningHistoryEntry.swift` — SwiftData `@Model` for confirmed cleanup logs.
7. `Core/Models/ScanSessionRecord.swift` — SwiftData `@Model` for on-device scan sessions.
8. `Core/State/AppPreferences.swift` — `@MainActor @Observable` preferences persisted in App Group `UserDefaults`.

### Core Engines & Services (`App/Sources/Core/Services/`)
9. `Core/Services/PerceptualHashService.swift` — Pure-Swift `9×8` 64-bit dHash, Hamming distance, and Vision `VNGenerateImageFeaturePrintRequest` similarity.
10. `Core/Services/BlurDetectorService.swift` — Bounded grayscale Laplacian variance sharpness estimator.
11. `Core/Services/DuplicateClusterEngine.swift` — Union-Find exact/similar clusterer, Best-Shot scorer, Keep Best & Stage All helpers.
12. `Core/Services/DeviceStorageService.swift` — Real volume capacity reader + disjoint reclaimable storage calculator.
13. `Core/Services/PhotoLibraryScanner.swift` — Chunked `autoreleasepool` `PHAsset` scanner, Safe Review Bin manager, confirmed `PHPhotoLibrary` deleter, bounded thumbnail loader.
14. `Core/Services/DemoPhotoLibraryProvider.swift` — Procedural `UIGraphicsImageRenderer` sample photo & video library for Simulator & instant preview.
15. `Core/Services/VideoCompressorService.swift` — Local `AVAssetExportSession` video size reducer.
16. `Core/Services/CleanerStoreManager.swift` — StoreKit 2 Pro Lifetime (`$12.99`) & Annual (`$5.99/yr`) manager + daily free quota tracker.
17. `Core/Services/CleanerReportService.swift` — Formula-safe CSV log export & deduplicated JSON backup/restore.
18. `Core/Services/DemoDataSeeder.swift` — Seeds initial Demo cleaning history records when requested.

### SwiftUI Design System & Screens (`App/Sources/UI/`)
19. `UI/DesignSystem/ThemeColors.swift`, `Typography.swift`, `CardSurface.swift`, `HapticEngine.swift`, `UIHelpers.swift`
20. `UI/CleanRollApp.swift` — `@main`, `AppRouter`, `ModelContainer`, deep links, StoreKit 2 launch listener.
21. `UI/Screens/Onboarding/OnboardingFlowView.swift`
22. `UI/Screens/MainTabView.swift`
23. `UI/Screens/Dashboard/StorageDashboardView.swift`
24. `UI/Screens/SmartClean/SmartCleanView.swift`, `FullResComparisonSheetView.swift`, `VideoCompressionSheetView.swift`
25. `UI/Screens/Swipe/SwipeDeclutterView.swift`
26. `UI/Screens/ReviewBin/ReviewBinSheetView.swift`
27. `UI/Screens/Paywall/PaywallView.swift`
28. `UI/Screens/Settings/SettingsView.swift`

### Widget Extension, Resources, Tests & Scripts
29. `WidgetExtension/` — `Info.plist`, `WidgetExtension.entitlements`, `CleanRollWidgetBundle.swift`, `StorageCleanerWidget.swift`
30. `App/Resources/` — `Assets.xcassets` (`1024×1024` Light/Dark RGB & Tinted AppIcons), `Localizable.xcstrings` (`en`/`vi`), `InfoPlist.xcstrings` (`en`/`vi`)
31. `Tests/` — `PerceptualHashTests.swift`, `BlurDetectorTests.swift`, `DuplicateClusterEngineTests.swift`, `CleanerReportServiceTests.swift`
32. `scripts/generate_project.rb` & `docs/05-code-audit.md`
