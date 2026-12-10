# VaultScan — Final Implementation Plan (`03-final-plan.md`)

**Target Directory:** `pdf-scanner-ios/`  
**Targets:** `PDFScanner` (`com.helpfulbench.pdfscanner`), `PDFScannerWidget` (`com.helpfulbench.pdfscanner.widgets`), `PDFScannerTests` (`com.helpfulbench.pdfscanner.tests`)  
**SDK & Signing:** iOS 17.0, Swift 5.0, Automatic Signing (`9S62582432`), zero external SPM dependencies.

---

## 1. Target & File Inventory

### Shared (`Shared/` — compiled into App & Widget)
1. `Shared/AppConstants.swift` — Bundle IDs, App Group `group.com.helpfulbench.pdfscanner`, deep links `vaultscan://`, StoreKit IDs (`pro_lifetime_v1`, `pro_annual_v1`), free tier limits (`freeDocumentLimit = 10`, `freeOCRPageLimit = 3`, `freeFolderLimit = 2`), support email (`support@helpfulbench.com`), and HelpfulBench legal/support URLs.
2. `Shared/L10n.swift` — In-app live locale resolver (`system` + `23` locales with `"no" -> "nb"` fallback).
3. `Shared/WidgetSnapshot.swift` — `WidgetDocumentSummary`, `WidgetSnapshot`, `WidgetSnapshotStore` over App Group `UserDefaults`.

### Core Models, State & Services (`App/Sources/Core/`)
4. `Core/Models/ScanEnums.swift` — `ScanFilterPreset`, `PDFPageSize`, `PDFExportDPI`, `ExportFormat`, `DocumentSortOrder`, `NormalizedRect`, `SignaturePlacement`, `OCRTextBlock`, `OCRSearchResult`, `FolderAppearancePresets`.
5. `Core/Models/ScanFolder.swift` — SwiftData `@Model` for custom folders (`deleteRule: .nullify`).
6. `Core/Models/ScannedDocument.swift` — SwiftData `@Model` for documents (`deleteRule: .cascade` to pages, JSON-encoded tags).
7. `Core/Models/ScannedPage.swift` — SwiftData `@Model` for pages (image/thumb filenames, filter, rotation, OCR text & JSON blocks, signature image & normalized placement).
8. `Core/State/AppPreferences.swift` — `@MainActor @Observable` preferences.
9. `Core/Services/DocumentStorageService.swift` — Sandbox storage (`VaultScanPages/`) with `FileProtectionType.complete`, thumbnails, signature PNGs, cascade cleanup.
10. `Core/Services/DocumentImageProcessor.swift` — `CoreImage` (`CIFilterBuiltins`) enhancement pipeline, `90°` rotation, downsampling, and signature compositing.
11. `Core/Services/VisionOCRService.swift` — On-device `VNRecognizeTextRequest` (EN + VI + bounding boxes).
12. `Core/Services/PDFBuilderService.swift` — Watermark-free `UIGraphicsPDFRenderer` PDF engine supporting Searchable OCR PDF (`UIColor.clear`), Password-Protected PDF (`PDFDocumentWriteOption`), Signature flattening, and multi-doc Merge.
13. `Core/Services/OCRTextIndexer.swift` — Offline case- and diacritic-insensitive search, scoring, and snippet extraction.
14. `Core/Services/BiometricLockService.swift` — `LAContext` Face ID / Touch ID / device passcode authentication.
15. `Core/Services/VaultStoreManager.swift` — StoreKit 2 Pro Lifetime (`$14.99`) & Annual (`$6.99/yr`) manager.
16. `Core/Services/VaultBackupService.swift` — Formula-safe CSV index export + deduplicated JSON metadata backup/import.
17. `Core/Services/DemoDataSeeder.swift` — High-contrast synthetic page renderer (`UIGraphicsImageRenderer`) + seeds Invoice, Lease Agreement, Coffee Receipt, and 2 folders.

### SwiftUI Design System & Screens (`App/Sources/UI/`)
18. `UI/DesignSystem/ThemeColors.swift`, `Typography.swift`, `CardSurface.swift`, `HapticEngine.swift`, `UIHelpers.swift`.
19. `UI/VaultScanApp.swift` — `@main`, `AppRouter`, `ModelContainer`, StoreKit launch listener, privacy blur curtain & biometric lock overlay, deep links.
20. `UI/Screens/Onboarding/OnboardingFlowView.swift`, `UI/Screens/MainTabView.swift`.
21. `UI/Screens/Library/DocumentLibraryView.swift`, `DocumentDetailView.swift`, `DocumentCameraScannerView.swift`, `SignaturePadSheetView.swift`, `ExportOptionsSheetView.swift`.
22. `UI/Screens/Folders/FoldersTagsView.swift`, `FolderEditorSheetView.swift`, `MergeDocumentsSheetView.swift`.
23. `UI/Screens/Search/OCRSearchView.swift`.
24. `UI/Screens/Paywall/PaywallView.swift`, `UI/Screens/Settings/SettingsView.swift`, `UI/Screens/Settings/LanguagePickerView.swift`.

### Widget Extension, Resources, Tests & Build Script
25. `WidgetExtension/Sources/VaultScanWidgetBundle.swift` & `QuickScanWidget.swift`.
26. `App/Info.plist`, `App/PDFScanner.entitlements`, `App/Configuration.storekit`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, `WidgetExtension/PrivacyInfo.xcprivacy`.
27. `App/Resources/Assets.xcassets/` (Light/Dark/Tinted `1024×1024` AppIcons), `Localizable.xcstrings` (`23` locales), `InfoPlist.xcstrings` (`23` locales).
28. `Tests/`: `PDFBuilderTests.swift`, `OCRTextIndexerTests.swift`, `DocumentFilterPipelineTests.swift`, `VaultBackupServiceTests.swift`, `L10nTests.swift`.
29. `scripts/generate_project.rb` -> generates `PDFScanner.xcodeproj` + `PDFScanner.xcscheme`.
