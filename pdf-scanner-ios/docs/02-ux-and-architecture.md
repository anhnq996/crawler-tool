# VaultScan — UX & Technical Architecture (`02-ux-and-architecture.md`)

---

## 1. Design Language: Swiss Archival Precision

- **Aesthetic Inspiration:** Swiss archival stationery paired with tactile studio scanning tools.
- **Color System:**
  - **Canvas:** Archival Paper (`#F6F5F1`) in Light Mode · Studio Ink (`#0F1115`) in Dark Mode.
  - **Primary Action:** Archival Cobalt (`#1D4ED8` light / `#3B82F6` dark) for Scan CTA, active filters, and primary upgrades.
  - **Semantic Accents:** Amber Seal (`#D97706`) for OCR match highlights & page badges · Emerald (`#059669`) for `100% Offline` / `FileProtectionComplete` verification pills.
- **Ergonomics:**
  - Floating Cobalt Scan CTA on Library tab launching `VNDocumentCameraViewController` (with graceful `isSupported` fallback sheet on Simulator offering PhotosPicker, multi-page PDF/Image `.fileImporter`, and synthetic sample document generation).
  - Non-destructive CoreImage filter switching (`Original`, `Magic Color`, `Crisp Document`, `Grayscale`, `B&W`) rendered asynchronously off the main thread.

---

## 2. Information Architecture (4 Tabs + Modal Sheets)

1. **`Library` Tab (`DocumentLibraryView` + `DocumentDetailView`)**
   - Instant full-text search across titles, tags, notes, and OCR text; folder filter pills; sort order menu; grid/list toggle; free tier usage indicator (`X/10 Free Docs`).
   - `DocumentDetailView`: page pager + thumbnail strip, rotate `90°`, add/reorder/delete pages, live CoreImage filter bar (+ Apply All), OCR text editor & re-run sheet, SwiftUI `Canvas` signature pad (`SignaturePadSheetView`), and watermark-free export (`ExportOptionsSheetView`: Standard PDF, Searchable OCR PDF, Password-Protected PDF, `.txt`, `.md`, JPEG).
2. **`Folders` Tab (`FoldersTagsView` + `FolderEditorSheetView` + `MergeDocumentsSheetView`)**
   - Custom color-coded folders with SF Symbol picker, cross-folder tag filter pills, and multi-document **Merge PDFs** flow (export directly or save merged document into Vault).
3. **`OCR Search` Tab (`OCRSearchView`)**
   - Dedicated offline full-text search across every page using case- and diacritic-insensitive normalization (English + Vietnamese), Amber Seal highlighted snippets, 1-tap text copy, jump straight to matched page, and **Batch OCR** runner for un-indexed pages.
4. **`Settings` Tab (`SettingsView` + `LanguagePickerView`)**
   - Pro status, Restore Purchases, Manage Subscriptions, Default Filter, Default Page Size (`Auto`, `A4`, `US Letter`), Export DPI (`150` / `300`), Auto-OCR toggle, **Face ID / Touch ID Vault Lock** (Pro), Searchable Live Language Picker (`System Default` + `23` locales), Sample Docs loader, CSV Document Index & JSON Metadata Backup/Import, Reset Vault, Offline Privacy Guarantee sheet, and HelpfulBench Privacy/Support/EULA links.

---

## 3. Core Offline Engines & Security Guardrails

- **Encrypted Sandbox Storage (`DocumentStorageService`):**
  - Stores full-resolution JPEGs, `420px` thumbnails, and transparent signature PNGs in `Documents/VaultScanPages/` using `.completeFileProtection` (`FileProtectionType.complete`) and sanitized filename validation.
- **CoreImage Filter Pipeline (`DocumentImageProcessor`):**
  - Shared thread-safe `CIContext` + `CIFilterBuiltins` (`highlightShadowAdjust`, `exposureAdjust`, `toneCurve`, `colorControls`, `unsharpMask`), clockwise rotation, and signature bitmap compositing.
- **On-Device OCR (`VisionOCRService`):**
  - Runs `VNRecognizeTextRequest` (`.accurate`, `usesLanguageCorrection = true`, `automaticallyDetectsLanguage = true`, `en-US` + `vi-VN`) on background task threads returning full text + sorted `OCRTextBlock` bounding boxes.
- **Searchable & Encrypted PDF Engine (`PDFBuilderService`):**
  - Converts Vision normalized bottom-left coordinates into UIKit top-left PDF coordinates (`pdfTextRect(from:imageRect:)`) and renders `UIColor.clear` scaled glyph streams directly over the scanned page so output PDFs are genuinely text-selectable and Spotlight-searchable.
  - Encrypts password-protected PDFs via `PDFDocument.write(to:withOptions: [.userPasswordOption: ..., .ownerPasswordOption: ...])` using temp file cleanup.
- **Biometric Vault Lock & Privacy Curtain (`BiometricLockService` + `VaultScanApp`):**
  - Displays `PrivacyCurtainView` immediately when `scenePhase != .active` so the iOS App Switcher never leaks scanned document previews, locks the vault on backgrounding, and clears sensitive document titles from `WidgetSnapshot` while locked.
- **StoreKit 2 & WidgetKit (`VaultStoreManager` + `VaultSyncService`):**
  - Starts `Transaction.updates` at app launch, verifies `Transaction.currentEntitlements` + `AppStore.sync()` restore, and syncs `WidgetSnapshot` via fresh `FetchDescriptor<ScannedDocument>` queries to `group.com.helpfulbench.pdfscanner`.
