# DecibelLab — Product Strategy (`01-product-strategy.md`)

**Market Basis:** PakTool Niche & Pain-Point Research Run #29 (`data/exports/run_29_decibel-meter.md` — 8 keywords, 18 iOS / 13 Android apps, 126 negative reviews, 72 community posts, 8 pain clusters).

---

## 1. Why DecibelLab (`0đ Server`) Wins

- **Severe Incumbent Fatigue + High Willingness to Pay:**
  - Pain Cluster #1 (**Subscription Fatigue & Pricing Friction**) scores **69.3/100** with **90.8/100 Willingness to Pay** across 22 mentions.
  - Pain Clusters #2 and #3 (**Intrusive & Full-Screen Ads**) score **60.3/100** and **58.6/100** across 43 mentions — competitors inject unskippable banners and video interstitials before a user can take a single dB reading.
  - Incumbent iOS & Android apps charge **$4.49/week to $60/month** (`Decibel - sound level meter`, `Decibel Meter: Sound Meter App`) or remain stale for **6–8 years** (`SoundLevel: Decibel Reading` untouched since 2018 at `3.00★`; `Decibel Meter Master` untouched since 2018).
- **High-Intent ASO Gaps from Run #29:**
  - `best decibel meter app`: **55.4/100** (`11/12` monetized, `4` stale >365d, `4` weak `<4.2★`, avg `4.28★`).
  - `decibel meter online`: **51.7/100** (`10/12` monetized, `4` weak `<4.2★`).
  - `sound decibel meter free`: **43.3/100** (`4` stale >365d).
  - `decibel meter baby`: **42.1/100** (`9/12` monetized, strong parent & sleep-environment intent; weak `Cozy Decibels: Baby dB Meter` at `0.00★`).
- **Zero Server & Zero Ongoing API Cost:**
  - `AVAudioEngine`, `Accelerate`/`vDSP` FFT, `SwiftData`, and `UIGraphicsPDFRenderer` all execute 100% on-device with zero cloud storage, zero audio streaming, and zero subscription-only server overhead — making an honest **$8.99 Pay-Once Lifetime** unlock sustainably profitable.

---

## 2. Top Pain Points Directly Extracted from Run #29 Evidence

| Pain Cluster (Run #29) | Score | Real User Quotes & Complaints | DecibelLab Solution |
|---|---:|---|---|
| **Subscription Fatigue & Pricing Friction** | `69.3/100` (`WTP 90.8`) | *"Excelent app, would rate it higher if it had a one time purchase fee."* / *"it wants $60 a MONTH!"* / *"the weekly price is ludicrous"* | **Honest $8.99 Lifetime Unlock** (plus optional `$4.99/yr` Annual) with free core live metering before ever showing a paywall. |
| **Intrusive & Full-Screen Ads** | `60.3` / `58.6` | *"unskippable full screen ads"* / *"ads upon opening the app, greedy"* / *"The app description boasts 'no ads'. Complete nonsense"* | **Zero Ads Forever:** Zero banners, zero interstitials, zero tracking SDKs, zero nag-to-rate popups in under 60 seconds. |
| **Forgotten Purchases & Restore Bugs** | `54.0` / `48.0` | *"every time I attempt to record, reset or use it more than once, it keeps requesting to purchase the subscription again"* | **Native StoreKit 2 + `AppStore.sync()`:** Re-checks `Transaction.currentEntitlements` on every launch and exposes one-tap **Restore Purchases** in Paywall and Settings. |
| **Inaccurate, Stuck, or Laggy Readings** | `51.6` / `47.9` | *"reads around 80db no matter where I am"* / *"Lot's of lag time, not very accurate... never matched the Extech"* / *"no way to reset calibration once zeroed"* | **Real `vDSP` FFT + A/C/Z Weighting + Resettable Calibration:** True 125ms Fast / 1000ms Slow IEC 61672 time weighting, `-15..+15 dB` offset slider with instant `0.0 dB` reset. |
| **Real-World Evidence & Export Gaps** | `52.6` / `50.0` | Parents testing white noise fans (`r/Sleep_aid_gadgets`), neighbor noise documentation (`r/Guitar`), and audio recording/export complaints (`"no saving"`). | **PDF Noise Evidence Reports, CSV & JSON Backup:** Timestamped `LAeq`, Min/Avg/Max, exceedance count, and visual dB chart exported cleanly via `UIActivityViewController`. |

---

## 3. Product Positioning & Honest Monetization

### Core Brand Promise
> **"Instant calibrated decibel meter. Zero ads. Zero audio uploads. Pay once, keep forever."**

### Free vs. Pro (`pro_lifetime_v1` `$8.99` / `pro_annual_v1` `$4.99/yr`)

| Capability | Free Tier | DecibelLab Pro |
|---|---|---|
| Ads, Trackers & Nag Popups | **0 ads forever** | **0 ads forever** |
| Live Meter (`dBA` / `dBC` / `dBZ`, Fast / Slow, FFT Spectrum, Waveform) | **100% Unlimited** | **100% Unlimited** |
| Microphone Calibration (`-15 dB` to `+15 dB` + 1-Tap Reset) | **100% Unlimited** | **100% Unlimited** |
| Synthetic Simulator Demo Signal Generator | **100% Included** | **100% Included** |
| Saved Noise Sessions | **Up to 5 saved sessions** (+ demo samples) | **Unlimited sessions** |
| Room & Neighbor Monitor Custom Threshold Alerts & Exceedance Log | — | **Unlocked** |
| OSHA / NIOSH Daily Noise Dose Dosimeter Tracking | View live summary | **Full session dose & insights** |
| PDF Noise Evidence Reports, CSV & JSON Export | — | **Unlocked** |
| Home & Lock Screen Acoustic Widgets | — | **Unlocked** |

---

## 4. Target Audience & Use Cases
1. **Parents & Sleep Hygiene (`decibel meter baby`):** Checking nursery white-noise machines against safe `<50 dBA` AAP guidelines with the *Baby Nursery* preset.
2. **Tenants, Musicians & Neighbors (`r/Guitar`):** Documenting daytime/nighttime noise disputes with timestamped PDF Noise Evidence Reports (`LAeq`, peak dB, exceedance timestamps).
3. **PC Builders, Workshop & Workplace Safety (`r/PcBuild`, `r/watercooling`):** Measuring fan acoustics, power-tool SPL, and 8-hour NIOSH (`85 dBA` / 3 dB exchange) & OSHA (`90 dBA` / 5 dB exchange) noise dose.
4. **Live Sound & Audio Hobbyists:** Switching between `dBA` (human ear), `dBC` (bass/subwoofer SPL), and `dBZ` (flat response) with Fast (`125 ms`) vs Slow (`1000 ms`) averaging.
