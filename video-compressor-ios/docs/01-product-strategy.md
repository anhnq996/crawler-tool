# ClipSlim — Product Strategy (`01-product-strategy.md`)

**Market Basis:** PakTool Niche & Pain-Point Research Run #30 (`data/exports/run_30_video-compressor.md` — `video compressor` seed query, 8 keywords, 20 iOS / 12 Android apps, 165 1★–3★ reviews, 89 community posts, 8 pain clusters).

---

## 1. Why Local-First Video Compression (`0đ Server`) Wins

- **Strong ASO Demand + Stale / Poorly Monetized Incumbents:**
  - Keyword `video compressor – batch` scores **40.0/100** (`9/12` apps monetized, `4` low-review apps `<1k`).
  - `video compressor: ounce` scores **39.2/100** (`3` stale `>365d` apps); `best video compressor app` scores **38.8/100**.
  - Top iOS incumbents suffer from glaring trust and technical gaps:
    - *Video Compressor — Clideo* (`3.78★`, `69` ratings, **Weakness `77.4`**) has been stale since Feb 2022 and relies on cloud servers that return *"server error"* right at the end of compression.
    - *The Video Compressor : Zippy* (`4.57★`, `$19.99/yr`, **Weakness `50.0`**) triggers 1★ complaints over broken restore flows (*"Says purchase is restored, immediately takes me back to purchase a plan"*).
    - *Compress Videos: Handbrake* (`4.78★`, `2,267` ratings, **Weakness `34.0`**) draws 1★ anger over `$60/6mo` and `$9.99` trial traps.
- **Zero Server & Zero API Cost:**
  - Apple's `AVAssetReader`, `AVAssetWriter`, and `VideoToolbox` hardware HEVC/H.264 encoders run entirely on-device at zero marginal cost per user — unlocking complete user privacy (no uploads, no accounts) and a sustainable **$8.99 Pay-Once Lifetime** unlock.

---

## 2. Top Pain Points Directly Extracted from Run #30

| Pain Cluster (Run #30) | Score | Real User Quotes & Complaints | ClipSlim Solution |
|---|---:|---|---|
| **Subscription Fatigue & Dishonest Trials** | `65.9/100` (`WTP 85.2`) | *"charge you the 9.99 even if you cancel before trial ends"* / *"would never have signed up for a 6 month subscription for $60"* | **Transparent Free Utility + $8.99 Lifetime:** All 4 single-video presets work free without trials; `$8.99` one-time Lifetime Pro (`$4.99/yr` alternative) with no dark-pattern trials. |
| **Intrusive Ads & Forced Paywalls** | `56.6/100` | *"hit by a 15 seconds ad, then immediately a 5 second ad"* / *"there's no free version! it won't do anything until you sign up"* | **Zero Ads Forever:** Zero banner ads, zero video interstitials, zero forced account walls. |
| **Broken Restore & Cloud Server Failures** | `53.8/100` & `51.2/100` | *"Purchased and unable to use as I kept getting a server error!"* / *"Says purchase is restored, immediately takes me back to purchase a plan"* | **100% On-Device + Native StoreKit 2:** No cloud dependency (`AVAssetReader`+`AVAssetWriter`), plus `Transaction.currentEntitlements` + `AppStore.sync()` verification. |
| **Offline Privacy & Quality / Size Bloat** | `47.9/100` & `47.3/100` | *"all on your device, no uploads, no accounts"* / *"Increases the size of the video instead of compressing"* / *"no option to select many"* | **Non-Bloating Bitrate Guard + Pro Batch Queue:** Estimates output before encoding, caps bitrate below source size, keeps metadata upright, and offers multi-video Batch Queue. |

---

## 3. Product Positioning & Honest Monetization

### Core Brand Promise
> **"Shrink videos cleanly on your iPhone. Exact Discord, WhatsApp & Email sizes. Zero uploads, zero ads."**

### Free vs. Pro (`pro_lifetime_v1` `$8.99` / `pro_annual_v1` `$4.99/yr`)

| Capability | Free Tier | ClipSlim Pro |
|---|---|---|
| Ads & Tracking | **0 ads, 0 tracking** | **0 ads, 0 tracking** |
| Single Video Compression (`Balanced HEVC`, `Discord < 10 MB`, `WhatsApp < 16 MB`, `Email < 25 MB`) | **Unlimited & Free** | **Unlimited** |
| Before/After Size Estimate & Savings % Preview | **Included** | **Included** |
| Save to Photos & Share Sheet + Metadata Preservation | **Included** | **Included** |
| Multi-Video Batch Queue (`PhotosPicker` multi-select) | — | **Unlocked** |
| Custom Target MB Slider (`2–500 MB`) | — | **Unlocked** |
| Manual Codec (`HEVC`/`H.264`), Resolution (`Original`–`480p`), & FPS Cap | — | **Unlocked** |
| History Analytics & CSV / JSON Export/Import | **History & Charts** | **Full Backup & Export** |
| Home & Lock Screen Storage Savings Widgets | — | **Unlocked** |

---

## 4. Target Audience & Localization
- **Primary Audience:** iOS users (`en` + `vi` localized) sharing 4K/60fps iPhone videos over Discord (`10 MB` free cap), WhatsApp (`16 MB`), iMessage/Email (`25 MB`), or reclaiming iPhone storage locally without trusting cloud compressors.
