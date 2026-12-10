# Code & Security Audit Report — VaultScan (`pdf-scanner-ios`)

- **Scope:** Full audit across all `44` Swift source/test files (`Shared/`, `App/Sources/`, `WidgetExtension/Sources/`, `Tests/`), `App/Info.plist`, `WidgetExtension/Info.plist`, entitlements, `App/Configuration.storekit`, `App/Resources/PrivacyInfo.xcprivacy`, `WidgetExtension/PrivacyInfo.xcprivacy`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Audited at code level on Ubuntu Linux without Xcode / `xcodebuild` / `swiftc` installed (`ruby` CLI also absent in container); no `xcodebuild` build, simulator run, or device test execution occurred here. Run `ruby scripts/generate_project.rb` and `xcodebuild test` on macOS to verify runtime compilation and UI tests.

---

## 1. Initial Baseline & Architecture Fixes (Prior Audit)

1. **Biometric Auth Loop Prevention (`App/Sources/UI/VaultScanApp.swift`):** Guarded active-phase re-authentication behind `@State private var returnedFromBackground` so canceling `LAContext` settles on `VaultLockOverlayView`.
2. **Immutable Array Sort & Import Scope (`DocumentLibraryView.swift`, `ExportOptionsSheetView.swift`, `OCRSearchView.swift`):** Switched to `byFolder.sorted(by: sortComparator)`, added `import UIKit`, and moved clipboard copy to `PasteboardHelper.copy(_:)` with pure SwiftUI `AttributedString` styling.
3. **Sheet Dismissal Ordering (`DocumentCameraScannerView.swift`, `DocumentLibraryView.swift`, `DocumentDetailView.swift`):** Deferred camera/PhotosPicker/fileImporter presentation to `.sheet(..., onDismiss: handlePendingFallbackAction)` via `ScannerSourceAction`.
4. **Off-Main-Thread OCR, Filtering & File Import (`PDFBuilderService.swift`, `VisionOCRService.swift`, `ExportOptionsSheetView.swift`):** Moved heavy CoreImage filtering, PDF generation, Vision OCR, and PDF/image import into `Task.detached(priority: .userInitiated)` with `Sendable` `PDFPageSourceSpec` values and SwiftData persistence + Widget sync.
5. **Deterministic Route State (`DocumentLibraryView.swift`):** Replaced shared index state with `DocumentRoute(id: UUID, initialPageIndex: Int?)`.

---

## 2. Deep Upgrade Audit Findings & Fixes (23-Language, Memory, StoreKit 2 & Accessibility)

1. **23-Language Live Localization & Locale Plumbing (`Shared/L10n.swift`, `LanguagePickerView.swift`, `SettingsView.swift`, `ScanEnums.swift`, All Views):**
   - **Finding:** `Shared/L10n.swift` previously listed only `system`, `en`, and `vi`, lacked `"no" -> "nb"` fallback, `SettingsView` used a plain inline `Picker`, and UI views omitted `@Environment(\.locale)` when calling `L10n.tr(...)` / `ScanEnums` labels, preventing live in-app re-rendering on language switch.
   - **Fix:** Expanded `AppLanguages.all` to exact `24` options (`"system"` + `23` locales) with `"vaultscan.selectedLanguageCode"` and `"no" -> "nb"` fallback; created searchable `LanguagePickerView.swift` routing every string through `L10n.tr(..., locale: locale)` and wired it in `SettingsView.swift`; propagated `@Environment(\.locale)` and `locale:` parameters across `ScanEnums`, `BiometricLockService`, `MainTabView`, `OnboardingFlowView`, `DocumentLibraryView`, `DocumentDetailView`, `DocumentCameraScannerView`, `ExportOptionsSheetView`, `SignaturePadSheetView`, `FoldersTagsView`, `FolderEditorSheetView`, `MergeDocumentsSheetView`, `OCRSearchView`, `PaywallView`, `SettingsView`, `UIHelpers`, `VaultScanApp`, and `QuickScanWidget`.
   - **Vision OCR Language Prioritization (`VisionOCRService.swift`):** Added `defaultPreferredLanguages(for:)` prioritizing the user's active locale alongside `"en-US"` and `"vi-VN"` (filtered through `VNRecognizeTextRequest.supportedRecognitionLanguages()`), and localized date stamp titles in `DocumentLibraryView` and `DemoDataSeeder`.

2. **Multi-Page Export & Import Memory Safety (`PDFBuilderService.swift`, `DocumentCameraScannerView.swift`, `MergeDocumentsSheetView.swift`):**
   - **Finding:** `PDFBuilderService.buildPDFData(from specs:...)` and `renderExportJPEGData(from specs:...)` previously called `prepareRenderInputs(from specs:...)`, buffering all full-resolution filtered page bitmaps in memory simultaneously prior to encoding (OOM risk on 30+ page 300 DPI exports), and `imagesFromPhotoPickerItems` / `imagesFromFileURLs` retained raw full-size photo bitmaps without bounding or `autoreleasepool`.
   - **Fix:** Streamed `buildPDFData(from specs:...)` and `renderExportJPEGData(from specs:...)` one page at a time inside `autoreleasepool { ... }` (keeping `prepareRenderInputs` intact for tests), wrapped `buildPDFData(pages:)` and `MergeDocumentsSheetView.saveMergedDocumentInVault()` page loops in `autoreleasepool`, and downsampled imported images to `3508px` (`PDFExportDPI.archival300.maxPixelDimension`) inside `autoreleasepool`.

3. **Cold-Launch Privacy Lock Race & File Importer Error Handling (`VaultScanApp.swift`, `DocumentLibraryView.swift`, `DocumentDetailView.swift`, `ExportOptionsSheetView.swift`):**
   - **Finding:** `RootContainerView.task` previously awaited `storeManager.loadProducts()` before setting `lockService.isLocked`, momentarily exposing unlocked library UI when biometric lock was enabled; `.fileImporter` `.failure` cases were ignored silently; empty `createdPages` on encode failure could leave 0-page documents; and `ExportOptionsSheetView` kept plaintext `pdfPassword` in `@State` after export.
   - **Fix:** Applied `lockService.lockIfNeeded(enabled: true, isPro: true)` synchronously before `await storeManager.loadProducts(locale:)`, surfaced `.fileImporter` errors via `statusBanner`, rolled back empty document creation on save failure, wrote exported PDFs/JPEGs with `.completeFileProtection`, and cleared `pdfPassword` / `confirmPassword` after successful encrypted PDF export or format switch.

4. **StoreKit 2 Reload Guard & Guideline `3.1.2` Compliance (`VaultStoreManager.swift`, `PaywallView.swift`):**
   - **Finding:** `PaywallView.task` previously checked `storeManager.packages.isEmpty` (always `false` due to fallback packages), bypassing StoreKit product loading if initial launch load failed; `PaywallView` legal footer lacked annual subscription duration (`1 Year`), localized price, auto-renewal, and 24-hour cancellation disclosures.
   - **Fix:** Added `hasLoadedStoreProducts`, `lifetimePriceDisplay`, `annualPriceDisplay`, `locale:` propagation in `VaultStoreManager`, and full Guideline `3.1.2` disclosures + `Free`/`Pro` comparison headers + HelpfulBench `Privacy Policy`, `Support`, `Terms (EULA)`, and `Manage Subscriptions` links in `PaywallView`.

5. **Placeholder Removal, HelpfulBench URLs & Accessibility (`DemoDataSeeder.swift`, `WidgetSnapshot.swift`, `AppConstants.swift`, `ThemeColors.swift`, UI Views):**
   - Replaced `"Acme"` / `"billing@acmecloud.example"` / legacy studio references with `"Northstar Cloud"` / `"billing@northstarcloud.net"` / `"HelpfulBench Studio LLC"`.
   - Updated `AppConstants.swift` to `https://helpfulbench.com/apps/vaultscan/privacy`, `https://helpfulbench.com/apps/vaultscan/support`, `appleStandardEULAURL`, and `support@helpfulbench.com`, preserving offline `PrivacyInfoSheetView`.
   - Remediated VoiceOver labels, Dynamic Type relative fonts, `accessibilityReduceMotion`, and `accessibilityContrast == .high || UIAccessibility.isDarkerSystemColorsEnabled` across `ThemeColors.swift`, `SignaturePadSheetView.swift`, and all SwiftUI screens.
