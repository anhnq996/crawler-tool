# CueLens — Product Strategy (`01-product-strategy.md`)

**Market Basis:** PakTool Niche & Pain-Point Research Run #52 (`data/exports/run_52_teleprompter.md` — 8 keywords, 19 iOS / 14 Android apps, 132 negative 1★–3★ reviews, 71 community posts, 8 pain clusters).

---

## 1. Why CueLens (`0đ Server`) Wins

- **Severe Subscription Fatigue & Broken Cloud Sync (`63.3/100`, WTP `82.1/100`):**
  - Incumbent apps charge **$6.99/week to $59.99–$299.99/year** (`BIGVU`, `Teleprompter.com`, `Telepromptr`) or break core features (`Telepromptr` iOS untouched since 2024 with Dropbox SDK failures; `Video Teleprompter` untouched since 2022).
  - Real users report losing access to paid upgrades (`"I already paid for this app, but every time I open it, it says you have to upgrade"`) and seeing ads even after paying (`"despite buying pro, I'm still getting ads"`).
- **Zero Server & Zero Third-Party SDK Overhead:**
  - Apple's `AVFoundation`, on-device `Speech`, `PDFKit`, `SwiftData`, `Photos`, and `StoreKit 2` run 100% locally on the user's iPhone — zero server bandwidth bills, zero OAuth token rot, and a profitable **$14.99 Lifetime** unlock.

---

## 2. Top Pain Points Directly Solved from Run #52 Evidence

| Pain Cluster (Run #52) | Score | Real User Evidence | CueLens Solution |
|---|---:|---|---|
| **Pricing & Refund Frustration** | `63.3/100` (`WTP 82.1`) | *"I tried the free version... paid to upgrade. Then I found out my iPad is not compatible with the latest Dropbox app."* | **Transparent $14.99 Lifetime + $6.99/yr Annual** backed by StoreKit 2 `Transaction.currentEntitlements` + `AppStore.sync()` restore, plus zero third-party cloud lock-in. |
| **Missing Voice-Controlled Teleprompting** | `55.9/100` | *"still missing a key feature: voice-controlled teleprompting. I would be happy to pay a (one time) upgrade fee for this."* | **On-Device `SFSpeechRecognizer` Voice Sync** with bounded fuzzy lookahead (`VoiceSyncMatcher`) and auto-pause on speaker silence. |
| **Broken Imports & Grayed-Out Files** | `55.0` / `54.4` | *"Doesn't import from Google Drive OR downloaded PDF... Every format this claims is importable will be grayed out."* | **Native `UIDocumentPickerViewController`** supporting `.txt`, `.md`, `.rtf`, and `.pdf` (`PDFKit` extraction) + lossless UUID-deduplicated JSON backup/restore. |
| **Live Adjustments & Remote Friction** | `54.3` / `50.9` | *"You can't change the settings once the prompter runs."* / *"Does not work with Samsung Pen bluetooth remote."* / *"automatically switch from landscape to vertical"* | **Live Studio Controls Drawer** (`1 WPM` steps `60–260`, font, opacity, margins, Mirror X/Y), **Orientation Lock**, and **Bluetooth `UIKeyCommand` Clicker Shortcuts**. |
| **Eye Contact & Video Recording Flow** | `53.0` / `52.2` | *"lipsing and script are not matched"* / *"no slot to record video"* | **Eye-Contact Lens Dock** directly beneath the Dynamic Island / front camera, `3-2-1` countdown, `1080p`/`4K` capture, and free local take saving. |

---

## 3. Honest Monetization (`pro_lifetime_v1` `$14.99` / `pro_annual_v1` `$6.99/yr`)

| Capability | Free Tier | CueLens Pro |
|---|---|---|
| Ads, Trackers & Watermarks | **0 ads, 0 watermarks forever** | **0 ads, 0 watermarks forever** |
| 1080p HD Video Recording & Saving Takes | **100% Free & Unlimited** | **100% Free & Unlimited** |
| Photos Library Export & Video Share | **100% Free** | **100% Free** |
| Constant `1 WPM` Scroll (`60–260`) & Live Overlay | **100% Free** | **100% Free** |
| Local `.txt`/`.md`/`.rtf`/`.pdf` Import & JSON Backup | **100% Free** | **100% Free** |
| Saved User Scripts | **Up to 5 user scripts** (+ samples) | **Unlimited scripts** |
| On-Device Voice-Activated Scroll | — | **Unlocked** |
| 4K Video, Mirror X/Y & Bluetooth Clicker Shortcuts | — | **Unlocked** |
| Home & Lock Screen Quick-Prompt Widgets | — | **Unlocked** |
