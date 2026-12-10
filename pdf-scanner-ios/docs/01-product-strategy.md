# VaultScan — Product Strategy (`01-product-strategy.md`)

**Market Basis:** PakTool Niche Research Run #26 (`data/exports/run_26_pdf-scanner.md`).

---

## 1. Why Offline Privacy PDF Scanner (`0đ Server`) Wins

- **Commercial Demand + Weak Incumbents:**
  - `pdf scanner by flyingbee` scores **50.8/100** (`3` stale apps >365 days, `2` weak `<4.2★`, `4` `<1k` reviews).
  - `best pdf scanner app` (**40.0/100**), `pdf scanner: scan & create` (**39.1/100**), `pdf scanner apple free` (**38.2/100**), and `pdf scanner app` (**37.7/100**) all show 100% monetized top results with weekly subscription fatigue.
  - Incumbents such as `iScan` (`$11.99/week`), `Photo to PDF Convert Scanner +` (`$6.99/week`), and `Best Pdf Scanner app` (`$2.99/week`, stale since 2021) draw severe 1★ backlash for export traps and surprise recurring charges.
- **Zero Server & Zero API Cost:**
  - `VisionKit` (`VNDocumentCameraViewController`), `CoreImage` (`CIFilterBuiltins`), `Vision` (`VNRecognizeTextRequest` EN+VI), `PDFKit`, `LocalAuthentication`, and `FileProtectionType.complete` all run natively on-device — **zero ongoing server or third-party OCR API costs**, enabling a clean **Pay-Once Lifetime (`$14.99`)** unlock alongside an optional `$6.99/year` Pro Annual option.

---

## 2. Top Pain Points Directly Extracted from Run #26 Reviews

| Pain Cluster (Run #26) | Score | Real User Quotes & Complaints | VaultScan Solution |
|---|---|---|---|
| **Subscription Fatigue & Export Paywall Scam** | `73.3/100` (`WTP 100.0`) | *"I wanted to export a document as a PDF and it said you need the pro version"* / *"charged me almost $30 for a 3-day free trial"* / *"Purchased Pro - won't send as PDF"* | **Honest Free Tier (10 Docs · Zero Export Traps):** Scan, enhance, and export watermark-free multi-page PDFs, JPEGs, TXT, and Markdown for up to **10 saved documents** + **3 OCR pages/doc** completely free forever. |
| **Offline & Cloud Privacy Anxiety** | `56.6/100` | *"kept running into a failed to connect to network error"* / *"immediately uploads scan-generated PDF to cloud"* / *"no account, no data leaving machine"* | **100% Offline Vault (`NSFileProtectionComplete`):** Zero network calls, zero accounts, zero analytics SDKs; works cleanly in Airplane Mode with iOS complete-protection sandbox storage. |
| **Blurry Scans & Fake "Photo-in-PDF" Apps** | `57.9/100` | *"All it is is taking a picture of the document rather than making it a scanned document"* / *"When I transfer as JPEG it is blurry"* | **Real CoreImage Filter Pipeline:** `Magic Color`, `Crisp Document` (paper whitening + ink contrast + tone curve), `Grayscale`, `Black & White`, `90°` rotation, and `150`/`300 DPI` PDF rendering. |
| **Missing Searchable OCR, Merging & Structured Export** | `51.9/100` | *"offline tool that makes an existing PDF searchable"* / *"multi-page scanning"* / *"missing CSV/PDF/JSON export"* | **Searchable OCR PDF + Multi-Doc Merge + JSON/CSV Index:** Embeds real invisible selectable `UIColor.clear` Vision OCR blocks into PDFs, supports password encryption, signature flattening, PDF merging, and safe CSV/JSON backup. |

---

## 3. Product Positioning & Honest Monetization

### Core Brand Promise
> **"Scan, enhance, and export clean watermark-free PDFs 100% offline. No ads. No cloud. Pay once, own forever."**

### Free vs. Pro (`pro_lifetime_v1` `$14.99` / `pro_annual_v1` `$6.99/yr`)

| Capability | Free Tier | VaultScan Pro |
|---|---|---|
| Ads & Watermarks | **0 ads, 0 watermarks forever** | **0 ads, 0 watermarks forever** |
| Saved Documents | **Up to 10 saved documents** (+ Sample Docs) | **Unlimited documents & folders** |
| CoreImage Filters & Standard Multi-Page PDF Export | **100% Included** | **100% Included** |
| On-Device Vision OCR (EN + VI) | **Up to 3 pages per document** | **Unlimited pages + Batch Vault OCR** |
| Searchable OCR PDF (Invisible Selectable Text Layer) | — | **Unlocked** |
| Password-Protected PDF Encryption | — | **Unlocked** |
| Drawn Signature Stamp Flattening | — | **Unlocked** |
| Multi-Document PDF Merge | — | **Unlocked** |
| Face ID / Touch ID Vault Lock + Privacy Curtain | — | **Unlocked** |
| Home & Lock Screen Quick-Scan Widgets | — | **Unlocked** |

---

## 4. Target Audience & Localization
- **Primary Audience:** Privacy-conscious professionals, freelancers, students, and everyday iPhone/iPad users scanning invoices, contracts, IDs, and receipts (localized across `23` languages + System Default).
- **Privacy Policy URL:** `https://helpfulbench.com/apps/vaultscan/privacy`
- **Support URL:** `https://helpfulbench.com/apps/vaultscan/support`
- **Support Contact:** `support@helpfulbench.com`
