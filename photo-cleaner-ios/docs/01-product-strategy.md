# CleanRoll — Product Strategy & Privacy Policy (`01-product-strategy.md`)

**Market Basis:** PakTool Niche Research Run #22 (`data/exports/run_22_photo-cleaner.md`).

---

## 1. Why CleanRoll (`100% On-Device`) Wins

- **High Commercial Willingness to Pay + Weak Incumbents:**
  - `photo cleaner: by ns apps` scores **50.8/100** (`10/12` monetized, `3` stale >365d, `2` weak <4.2★).
  - `best photo cleaner app` scores **50.4/100**; `duplicate photo cleaner alternative` scores **43.2/100**.
  - Top-grossing photo cleaners rely on aggressive `$2.99–$9.99/week` (`$28+/month`) recurring subscriptions, unskippable ad popups, and hostile trash locks.
- **Zero Server & Zero Cloud Cost:**
  - Perceptual hashing (dHash), Vision feature prints, Laplacian blur detection, and `AVAssetExportSession` video compression run 100% locally on the user's iPhone — zero server or cloud inference bills, enabling a sustainable **$12.99 Pay-Once Lifetime** unlock.

---

## 2. Top Pain Points Extracted from Run #22 Reviews

| Pain Cluster (Run #22) | Score | Real User Quotes & Complaints | CleanRoll Solution |
|---|---:|---|---|
| **Subscription Fatigue & Weekly Traps** | `68.0/100` (`WTP 94.2`) | *"Not worth $28 per month"* / *"Tired of photo cleaner apps that force subscriptions"* / *"you have to pay before you can use it"* | **100% Free Full Scan + 50 Free Cleanings/Day + $12.99 Lifetime:** Scan every duplicate, burst, blurry shot, screenshot, and large video before paying anything. |
| **Trash Held Hostage Behind Paywall** | `52.2/100` | *"You guys need to update to the point where you can get photos and videos out of the trash without paying"* | **Review Bin Rescue & Undo Always 100% Free:** Pull any staged photo/video back out anytime with zero paywall, plus clear 30-day Apple Photos Recently Deleted safety copy. |
| **Crashes on Large Libraries & Tiny Thumbnails** | `46.9/100` | *"longest it's ever stayed open without crashing is a literal five seconds"* / *"listed as small thumbnails... wish it would let you delete all versions"* | **Memory-Bounded `autoreleasepool` Chunks (`128×128`) + Large Tap-to-Zoom Cards + "Stage All Versions":** Stable on 10,000+ libraries, full-res zoom loupe, and both "Keep Best" & "Stage All". |
| **Privacy & Fear of Data Loss** | `48.1/100` | *"people pay because deleting photos feels scary"* / *"wanted a lot of permissions / tracking"* | **Zero Cloud, Zero Tracking, Two-Step Bin:** Everything happens on-device; nothing is touched in Apple Photos until confirmed in the Safe Review Bin. |

---

## 3. Product Positioning & Honest Monetization

### Core Brand Promise
> **"Zero ads. 100% on-device. Rescue from Review Bin is always free."**

### Free vs. Pro (`pro_lifetime_v1` `$12.99` / `pro_annual_v1` `$5.99/yr`)

| Capability | Free Tier | CleanRoll Pro |
|---|---|---|
| Ads & Interstitial Popups | **0 ads forever** | **0 ads forever** |
| Full On-Device Library Scan | **100% Unlimited** | **100% Unlimited** |
| Safe Review Bin Rescue & Undo | **Always 100% Free** | **Always 100% Free** |
| Daily Deletions Across All Categories | **50 items / day** | **Unlimited batch cleanings** |
| Per-Cluster "Keep Best" & "Stage All Versions" | **Included** | **Included** |
| 1-Tap "Auto-Mark All" Across Every Cluster | — | **Unlocked** |
| Local `AVAssetExportSession` Video Compressor | — | **Unlocked** |
| Synchronized Full-Res Side-by-Side Zoom Loupe | — | **Unlocked** |
| Home & Lock Screen Storage Widgets | — | **Unlocked** |

---

## 4. Privacy Policy (100% Local & Offline)

CleanRoll processes all photos, videos, perceptual hashes, Vision feature prints, sharpness metrics, and video compression **exclusively on your device**. CleanRoll contains **zero analytics SDKs, zero ad networks, zero cloud storage, and zero user accounts**. Diagnostic logs or cleaning history JSON/CSV backups are exported only when you explicitly invoke the iOS Share Sheet. Support inquiries: `support@helpfulbench.com`.
