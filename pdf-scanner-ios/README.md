# VaultScan — Offline Privacy PDF Scanner & On-Device OCR (iOS 17+)

**VaultScan** is an ad-free, watermark-free, 100% offline PDF scanner and on-device OCR vault for iOS 17+ built entirely with native Apple frameworks (**SwiftUI**, **SwiftData**, **VisionKit**, **Vision**, **CoreImage**, **PDFKit**, **PhotosUI**, **LocalAuthentication**, **StoreKit 2**, **WidgetKit**) — **zero cloud servers, zero ads, zero external SPM dependencies**.

Built directly from PakTool niche & pain-point research (`data/exports/run_26_pdf-scanner.md`) to eliminate every top 1★ complaint against incumbent PDF scanner apps:
- **Zero Export Paywall Scam & Zero Watermarks:** Scan with `VNDocumentCameraViewController`, apply CoreImage enhancement filters (`Original`, `Magic Color`, `Crisp Document`, `Grayscale`, `B&W`), and export clean watermark-free multi-page PDFs for up to **10 saved documents** (`+ 3 OCR pages per document`) free forever.
- **100% On-Device & Offline (`NSFileProtectionComplete`):** Zero network requests, zero accounts, and file-level iOS encryption in `Documents/VaultScanPages/`.
- **Real Searchable OCR PDFs, Encryption, Signing & Merge (`Pro Lifetime $14.99` / `Pro Annual $6.99/yr`):** Embed invisible selectable & Spotlight-searchable Vision OCR text layers, protect PDFs with user/owner passwords, flatten drawn signatures onto pages, run batch multi-page OCR across supported languages, merge multiple documents, and lock the vault with Face ID / Touch ID.

---

## Project Structure

- `Shared/` — Constants (`helpfulbench.com/apps/vaultscan/*`), `L10n` (`system` + 23 locales), and `WidgetSnapshot` shared between App and Widget targets.
- `App/Sources/Core/` — SwiftData models (`ScannedDocument`, `ScannedPage`, `ScanFolder`), `DocumentStorageService`, `DocumentImageProcessor`, `VisionOCRService`, `PDFBuilderService`, `OCRTextIndexer`, `BiometricLockService`, `VaultStoreManager`, `VaultBackupService`, `DemoDataSeeder`, and `AppPreferences`.
- `App/Sources/UI/` — Swiss Archival Precision Design System, Onboarding, Document Library & Camera/Photos/PDF Scanner, Document Detail (filters, rotate, reorder, OCR text editor, Signature Pad, Export Sheet), Folders & PDF Merge, Dedicated OCR Search & Batch OCR, Honest Paywall, Searchable 23-Language Picker, and Settings.
- `WidgetExtension/` — Home Screen (Small & Medium) and Lock Screen quick-scan widgets (`vaultscan://`) + `PrivacyInfo.xcprivacy`.
- `Tests/` — XCTest unit tests (`PDFBuilderTests`, `OCRTextIndexerTests`, `DocumentFilterPipelineTests`, `VaultBackupServiceTests`, `L10nTests`).
- `scripts/generate_project.rb` — Reproducible `PDFScanner.xcodeproj` generator targeting iOS 17.0, Swift 5.0, Automatic Signing (Team `9S62582432`), 24 `KNOWN_REGIONS`, and per-target `PrivacyInfo.xcprivacy` embedding.

---

## macOS Setup, Build & Test

> Note: Code was authored on Ubuntu Linux without Xcode installed. Run project generation and tests on macOS:

```bash
cd pdf-scanner-ios
gem install xcodeproj   # if not already installed
ruby scripts/generate_project.rb
open PDFScanner.xcodeproj
```

### Run Unit Tests via CLI (macOS)

```bash
xcodebuild test \
  -project PDFScanner.xcodeproj \
  -scheme PDFScanner \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

### Simulator & Real iPhone Testing
1. On **iOS Simulator** (where `VNDocumentCameraViewController.isSupported == false`), tap **Scan** to import from Photos, import existing multi-page PDFs/images, or generate a synthetic high-contrast sample document; or tap **Load Sample Documents** during Onboarding / Settings to inspect the pre-seeded Invoice, Rental Lease, and Coffee Receipt immediately.
2. Use `App/Configuration.storekit` (attached to `PDFScanner.xcscheme`) to test `$14.99` Pro Lifetime & `$6.99/yr` Pro Annual purchases and **Restore Purchases** locally in Xcode.
