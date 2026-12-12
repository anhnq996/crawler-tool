# StillHum — Product Strategy (`01-product-strategy.md`)

**Market Basis:** PakTool Niche & Pain-Point Research Run #40 (`data/exports/run_40_white-noise.md` — 8 keywords, 19 iOS / 20 Android apps, 91 negative 1★–3★ reviews, 100 community posts, 8 pain clusters).

---

## 1. Why StillHum (`0đ Server`) Wins

- **Severe Subscription Fatigue & Invalidated Lifetime Anger:**
  - Pain Cluster #1 (**Subscription Fatigue & Pricing Friction**) scores **73.6/100** with **96.5/100 Willingness to Pay** across 29 mentions.
  - Incumbents aggressively pivot legacy paid apps to **$15/week ($60/month)** subscriptions (`Noise Machine - Green, White`, `Sleep Sounds White Noise, Rain` at `$59.99` deceptive trials) and revoke earlier one-time buyers.
- **Dangerous Middle-of-the-Night Ad Interruptions:**
  - Pain Cluster #2 (**Intrusive Ads & Aggressive Paywalls**) scores **61.5/100** across 19 mentions — reviewers describe **unmuted full-screen game ads** jarring sleepers awake in the middle of the night (`White Noise Ambience Lite`, `Noise Machine - Green, White`).
- **Offline Failure & Broken Track Loops:**
  - Pain Clusters #6–#8 highlight apps that **"triple check everything via server every time"** (failing on airplanes when needed most), tracks that **cut off every 1 minute with audible loop seams**, and apps that **silently die overnight** (`Sleep Machine`, `White Noise & Fan Noise: Sleep`).
- **High-Intent ASO Gaps from Run #40:**
  - `white noise machine without subscription`: **43.8/100** (`10/12` monetized, `3` stale `>365d`).
  - `best white noise app`: **40.4/100** (`9/12` monetized).
  - `white noise fan free`: **39.2/100** (`3` stale `>365d`).
  - `white noise baby sleep`: **36.4/100** (`3` stale `>365d`).
- **Zero Server & Self-Contained Hybrid Audio Engine (`30.25 MB`):**
  - Combines **6 zero-memory procedural DSP generators** with **19 bundled CC0/Public Domain stereo `.m4a` field recordings** (`App/Resources/Sounds/`), running 100% offline with **0 server checks**, **0 network downloads**, and **0 recurring backend cost**, making an honest **$14.99 Lifetime Unlock** permanently sustainable.

---

## 2. Top Pain Points Directly Addressed from Run #40

| Pain Cluster (Run #40) | Score | Real User Quotes & Complaints | StillHum Solution |
|---|---:|---|---|
| **Subscription Fatigue & Pricing Friction** | `73.6/100` (`WTP 96.5`) | *"subscription pricing is wildly exorbitant, coming out to $15/week or $60/month"* / *"Lifetime purchase invalidated"* | **Honest $14.99 Lifetime Unlock (Family Sharing)** + **$8.99/yr Annual Pro with 7-Day Free Trial**, verified via native StoreKit 2 `Transaction.currentEntitlements` + `AppStore.sync()`. |
| **Intrusive & Unmuted Mid-Night Ads** | `61.5/100` | *"full screen ads"* / *"LOUD ads and no way to skip them"* / *"jar you awake multiple times in the middle of the night"* | **0 Ads Forever:** Free tier has zero banners, zero interstitials, and zero nag popups. |
| **Loop Seams & Server License Locks** | `51.6` / `51.3` | *"Required internet connection to verify purchase is terrible when traveling"* / *"Cuts off every 1 minute for the brown noise"* | **Hybrid DSP + Seamless `StereoLoopBuffer` (100ms equal-power wrap crossfade) & 100% Offline:** Zero audible loop seams and zero network checks. |
| **Data Export & Backup Gaps** | `54.9/100` | Users needing portable sleep routines and backup freedom across devices without cloud lock-in. | **UUID-Deduplicated JSON Backup/Restore + CSV Sleep Log Export** (Pro) stored locally in SwiftData. |

---

## 3. Product Positioning & Honest Monetization

### Core Brand Promise
> **"Real sleep acoustics + pure DSP. Zero loop seams. Zero midnight ads. Try 7 days free or pay once forever."**

### Free vs. Pro (`stillhum_pro_annual_v1` `$8.99/yr` + `7-Day Free Trial` · `stillhum_pro_lifetime_v1` `$14.99` Family Sharing)

| Capability | Free Tier (`$0`) | StillHum Pro |
|---|---|---|
| Ads, Trackers & Offline Guarantee | **0 ads forever · 100% offline** | **0 ads forever · 100% offline** |
| Smooth Fade-In / Fade-Out Sleep Timer | **100% Full Timer** | **100% Full Timer** |
| Sound Library (**25 Sounds**) | **9 core sounds unlocked** | **All 25 sounds (6 DSP + 19 CC0 field recordings)** |
| Live Pro Sound Preview | **15-second live preview on Mixer** | **Unlimited playback** |
| Multi-Layer Mixer | **1 active channel (`1/1 ch`)** | **Up to 6 simultaneous channels (`6/6 ch`)** |
| Volume & 3-Band Tone EQ | Master volume | **Per-channel volume + 3-Band Biquad EQ + 5 EQ presets** |
| Built-in Presets, Custom Mixes & Backup | **4 single-layer Free presets** | **All 12 built-in presets (Baby, Tinnitus, Focus, Storm) + Unlimited custom mixes + JSON/CSV backup** |
| Home & Lock Screen Widgets | — | **Unlocked** |

---

## 4. Target Audience & Use Cases
1. **Light Sleepers & Travelers (`white noise machine without subscription`):** Instant offline cabin drone, pink noise, brown noise, and night train on flights with zero server checks.
2. **Parents (`white noise baby sleep`):** Gentle womb heartbeat, clothes dryer, box fan, and rain sounds with warm high-frequency rolloff EQ for infant comfort.
3. **Tinnitus & Sound-Sensitivity Users:** Balanced 500 Hz green noise (`greenNoise`), gentle rain, and water streams with customizable 3-band biquad EQ notch shaping.
4. **Ambient Rain & Cozy Rest Lovers:** Bundled stereo field recordings (rain on window, distant thunder, cozy fireplace, purring cat, warm piano) seamlessly crossfaded without 1-minute MP3 loop clicks.

---

## 5. Locked App Store Metadata & ASO Naming
- **Home Screen Display Name:** `StillHum`
- **App Store Name (`en-US`, 29/30 chars):** `StillHum: White Noise Machine`
- **App Store Subtitle (`en-US`, 30/30 chars):** `Sleep Sounds, Fan, Pink, Brown`
- **App Store Keywords (`en-US`, 98/100 chars):** `green,rain,ocean,baby,tinnitus,offline,timer,ambient,calm,relax,deep,focus,bedtime,adhd,free,sound`
- **Metadata Files:** `AppStoreMetadata/metadata/en-US/` and `AppStoreMetadata/metadata/vi/`
