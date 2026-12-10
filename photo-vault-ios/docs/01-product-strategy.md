# AegisVault — Product Strategy (`01-product-strategy.md`)

**Market Basis:** PakTool Niche & Pain-Point Research Run #41 (`data/exports/run_41_photo-vault.md` — 8 keywords, 22 iOS / 25 Android apps, 114 1★–3★ reviews, 81 community posts, 8 pain clusters).

---

## 1. Why AegisVault (`0đ Server`) Wins

- **Severe Subscription Fatigue & Unmet Willingness to Pay:**
  - Pain Cluster #1 (**Subscription Fatigue & Pricing Friction**) leads at **69.1/100** Opportunity Score with **96.9/100 Willingness to Pay**.
  - Users in `r/ios` and Hacker News explicitly demand a local password-protected vault without cloud lock-in or bloated subscriptions (*"I didn't need cloud storage, no fancy features, just a place to store photos that is password protected"*).
- **Backup & Replacement-Phone Data Loss:**
  - Pain Cluster #3 (**Data Export, Backup & Cross-Device Sync Gaps**, `56.0/100`) plus `r/ios` Genius Bar restore failures highlight users losing hundreds of private photos when replacing or servicing phones, or encountering crashing backup validators (`Photok`).
- **App-Switcher Privacy Leaks & Broken Video/Selection Workflows:**
  - Pain Cluster #2 (`57.0/100`), #6 (`54.3/100`), and #8 (`52.8/100`) reveal laggy video playback, broken multi-select sharing/moving, hidden mode lockouts, and competitor apps leaking blurred previews in the iOS App Switcher.
- **Zero Server Overhead:**
  - Running `CryptoKit`, `SwiftData`, `PhotosUI`, `AVKit`, and `PDFKit` 100% locally removes recurring cloud storage/bandwidth costs, making an honest **$11.99 Lifetime** option sustainably profitable.

---

## 2. Top Pain Points Directly Solved from Run #41

| Pain Cluster (Run #41) | Score | User Pain Evidence | AegisVault Solution |
|---|---:|---|---|
| **Subscription Fatigue & Pricing** | `69.1` (`WTP 96.9`) | *"Apple needs to reign in subscriptions... just a place to store photos that is password protected"* | **50 Items Free Forever (0 Ads)** + **$11.99 Pay-Once Lifetime** (`$5.99/yr` optional Annual). |
| **Backup / Phone Replacement Loss** | `56.0` | `r/ios` Genius Bar phone wipe & *"unable to verify any backups I made"* | **Password-Protected `.aegisvault` Archives** (150k PBKDF2 + AES-GCM + header AAD) exported to Files / iCloud Drive. |
| **Intrusive Ads & Nag Popups** | `55.3` | *"why the pro version now has ads?"* / *"harassing rating popup"* | **Zero Ads Forever:** 0 ad SDKs, 0 trackers, 0 forced rating popups. |
| **Videos, Selection & Stability** | `57.0` / `52.8` | *"Only being able to select ONE item at a time... unable to share"* | **Batch PhotosUI Import**, optional delete-from-Photos helper, **multi-select Move/Favorite/Export/Delete**, smooth **AVKit** playback with auto-deleted temp files. |
| **Offline-First True Encryption** | `55.2` | *"App-switcher blurred preview leaks"* & fake-lock wrappers | **Per-File AES-256-GCM Blobs + Thumbnails**, `FileProtectionType.complete`, **Instant Opaque Privacy Curtain**, and **Dual-Vault Decoy PIN**. |

---

## 3. Free vs. Pro (`pro_lifetime_v1` `$11.99` / `pro_annual_v1` `$5.99/yr`)

| Capability | Free Tier | AegisVault Pro |
|---|---|---|
| Ads, Trackers & Accounts | **0 ads, 0 servers forever** | **0 ads, 0 servers forever** |
| Encrypted Photos & PDFs | **Up to 50 items** + 2 custom albums | **Unlimited items & unlimited albums** |
| Face ID / Touch ID & Custom PIN Keypad | **Included** | **Included** |
| Instant Opaque App-Switcher Privacy Curtain | **Included** | **Included** |
| Encrypted Video Vault & AVKit Playback | — | **Unlocked** |
| Dual-Vault Decoy PIN (Isolated Space) | — | **Unlocked** |
| Password-Protected `.aegisvault` Backup & Restore | — | **Unlocked** |
| Break-In Attempt Access Log | — | **Unlocked** |
| Discreet Home & Lock Screen Shield Widgets | — | **Unlocked** |
