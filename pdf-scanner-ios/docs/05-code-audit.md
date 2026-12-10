# Static Code Audit Report — VaultScan (`pdf-scanner-ios`)

- **Scope:** Full static audit across all 42 Swift source/test files (`Shared/`, `App/Sources/`, `WidgetExtension/Sources/`, `Tests/`), `App/Info.plist`, `WidgetExtension/Info.plist`, entitlements, `App/Configuration.storekit`, `App/Resources/Localizable.xcstrings`, `App/Resources/InfoPlist.xcstrings`, `Assets.xcassets`, and `scripts/generate_project.rb`.
- **Host Environment Note:** Audited on Ubuntu Linux without Xcode/`swiftc`/`ruby`; runtime compilation, simulator UI tests, and physical camera/Face ID/StoreKit sandbox runs must execute on macOS (`ruby scripts/generate_project.rb` then Xcode Build & Test).

---

## Summary of P0 / P1 Issues Found & Resolved

### P0 — Blocking / Correctness Issues Fixed

1. **Infinite Face ID / Biometric Authentication Loop on Cancel/Failure (`App/Sources/UI/VaultScanApp.swift`)**
   - **Finding:** Presenting the system `LAContext` prompt transitions `scenePhase` from `.active` to `.inactive`. Tapping **Cancel** or failing authentication transitions `.inactive` back to `.active`, where `handleScenePhaseChange(.active)` previously saw `lockService.isLocked == true` and immediately re-invoked `await lockService.authenticate()` in an infinite loop, preventing `VaultLockOverlayView` from settling on its manual Unlock button.
   - **Fix:** Added `@State private var returnedFromBackground = false` in `RootContainerView` (set `true` only in `case .background:`), and restricted the auto-prompt in `case .active:` to `shouldPromptUnlock && lockService.isLocked` before resetting `returnedFromBackground = false`. Cold-launch lock in `.task` and manual unlock inside `VaultLockOverlayView` (which also syncs Widget snapshots back to unlocked) remain intact.

2. **Immutable Array Mutation Compile Error (`App/Sources/UI/Screens/Library/DocumentLibraryView.swift`)**
   - **Finding:** `filteredDocuments` previously called `byFolder.sort { ... }` on an immutable `let` array when `searchText` was empty.
   - **Fix:** Replaced with `return byFolder.sorted(by: sortComparator)`.

3. **Missing `UIKit` Import & `AttributedString` Scope Ambiguity (`App/Sources/UI/Screens/Library/ExportOptionsSheetView.swift`, `App/Sources/UI/Screens/Search/OCRSearchView.swift`)**
   - **Finding:** `ExportOptionsSheetView.swift` referenced `UIImage` without importing `UIKit`; `OCRSearchView.swift` mixed `UIColor`/`UIFont` assignments on `AttributedString` alongside `import SwiftUI`.
   - **Fix:** Added `import UIKit` to `ExportOptionsSheetView.swift`; extracted `PasteboardHelper.copy(_:)` into `UIHelpers.swift` and switched `OCRSearchView.swift` to pure SwiftUI `Color` and `Font` attributes (`ThemeColors.textSecondary`, `ThemeColors.amberSeal`, `.caption.weight(.bold)`).

---

### P1 — High-Priority Reliability, Performance & UX Fixes

4. **Nested SwiftUI Sheet / Picker Presentation Race in `ScannerFallbackSheetView` (`DocumentCameraScannerView.swift`, `DocumentLibraryView.swift`, `DocumentDetailView.swift`)**
   - **Finding:** Buttons inside `ScannerFallbackSheetView` previously called `dismiss()` and triggered camera/PhotosPicker/fileImporter callbacks in the same frame while the fallback sheet was still dismissing.
   - **Fix:** Introduced shared `ScannerSourceAction` enum (`DocumentCameraScannerView.swift`), captured `pendingFallbackAction` when a source is picked, and launched the target sheet/picker/importer inside `.sheet(isPresented: ..., onDismiss: handlePendingFallbackAction)` in both `DocumentLibraryView` and `DocumentDetailView`.

5. **Missing SwiftData Persistence & Widget Sync After On-Demand Export OCR (`App/Sources/UI/Screens/Library/ExportOptionsSheetView.swift`)**
   - **Finding:** `ensureOCRForExportIfNeeded()` updated `page.ocrText`, `page.ocrBlocks`, and `page.ocrUpdatedAt` in memory without updating `doc.updatedAt`, saving `modelContext`, or calling `VaultSyncService.syncAll(...)`.
   - **Fix:** Injected `@Environment(\.modelContext)`, updated `doc.updatedAt = Date()`, saved `modelContext`, and invoked `VaultSyncService.syncAll(...)` whenever OCR metadata is populated during export.

6. **Off-Main-Thread CoreImage Filtering, PDF Rendering, OCR Prep & File Import (`PDFBuilderService.swift`, `VisionOCRService.swift`, `ExportOptionsSheetView.swift`, `MergeDocumentsSheetView.swift`, `DocumentLibraryView.swift`, `DocumentDetailView.swift`, `OCRSearchView.swift`)**
   - **Finding:** Synchronous `PDFBuilderService.prepareRenderInputs`, `PDFBuilderService.buildPDFData`, `DocumentImageProcessor.applyFilter`, and `DocumentImportHelper.imagesFromFileURLs` previously executed on `@MainActor`, blocking UI spinners during multi-page 300 DPI exports, batch OCR, and PDF imports.
   - **Fix:** Added `Sendable` `PDFPageSourceSpec` + detached async `PDFBuilderService.buildPDFData(from:...)` and `PDFBuilderService.renderExportJPEGData(from:...)`; added shared detached `VisionOCRService.recognizeText(imageFileName:filterPreset:rotationDegrees:)` used across `DocumentLibraryView`, `DocumentDetailView`, `ExportOptionsSheetView`, and `OCRSearchView`; and moved `DocumentImportHelper.imagesFromFileURLs(urls)` into `Task.detached(priority: .userInitiated)` while preserving synchronous `PDFBuilderService` APIs for `PDFBuilderTests`.

7. **Stale `initialPageIndex` Across NavigationStack Pushes (`App/Sources/UI/Screens/Library/DocumentLibraryView.swift`)**
   - **Finding:** Reused `@State activeJumpPageIndex` could persist from an OCR search jump onto subsequent manual document taps.
   - **Fix:** Replaced `UUID` navigation values with `private struct DocumentRoute: Hashable { let id: UUID; let initialPageIndex: Int? }`.

---

## Domain & Security Guarantees Verified

- **Zero Network Calls & Complete File Protection:** Confirmed zero `URLSession`, `NWBrowser`, `NWConnection`, `CFSocket`, or `WKWebView` usages across all 42 Swift files. `DocumentStorageService` protects `Documents/VaultScanPages/` with `FileProtectionType.complete` and sanitizes filenames via `lastPathComponent`.
- **Real Searchable OCR PDF & Encryption (`PDFBuilderService.swift`):** Converts Vision bottom-left normalized bounding boxes via `pdfTextRect(from:imageRect:)` into UIKit top-left PDF coordinates and draws scaled `UIColor.clear` text over scanned pages; encrypts via `PDFDocument.write(to:withOptions: [.userPasswordOption: ..., .ownerPasswordOption: ...])` with automatic temp file cleanup.
- **StoreKit 2 & WidgetKit Isolation:** `VaultStoreManager` starts `Transaction.updates` at launch and validates `Transaction.currentEntitlements` + `AppStore.sync()`. `WidgetExtension` references strictly `Shared/` symbols, uses `Color.clear` for Lock Screen accessories, and hides document titles when `isLocked == true`.

---

## Static Verification Checklist (Post-Final-Edit)

All checks re-executed via Python static analysis script on Ubuntu Linux (zero errors):
- Validated JSON syntax for `App/Resources/Localizable.xcstrings` (`300` keys, 100% EN+VI parity and matching `%@`/`%d` format specifiers), `App/Resources/InfoPlist.xcstrings`, `App/Configuration.storekit`, and all `Assets.xcassets/**/Contents.json` catalogs.
- Validated XML well-formedness for `App/Info.plist`, `App/PDFScanner.entitlements`, `WidgetExtension/Info.plist`, `WidgetExtension/WidgetExtension.entitlements`, and the `PDFScanner.xcscheme` heredoc inside `scripts/generate_project.rb`.
- Verified all 3 AppIcons (`1024×1024`, `AppIcon-Light-1024.png` and `AppIcon-Dark-1024.png` in `RGB` without alpha).
- Verified comment- and string-aware delimiter balance (`{}`, `()`, `[]`) and framework imports across all `42` `.swift` files (`3` Shared, `33` App, `2` Widget, `4` Tests).
- Confirmed zero `Dictionary(uniqueKeysWithValues:)`, zero `String(localized:)` outside `Shared/L10n.swift`, zero deprecated 1-arg `.onChange`, zero iOS 18-only APIs, zero `TODO`/`FIXME` placeholders, clean Widget target isolation, and exact identifier/StoreKit/AppGroup consistency (`com.helpfulbench.pdfscanner`, `group.com.helpfulbench.pdfscanner`, `9S62582432`, `_applicationInternalID = 500000003`, `pro_lifetime_v1`, `pro_annual_v1`, `vaultscan://`).
