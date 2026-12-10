# BeamRemote — Product Strategy (`01-product-strategy.md`)

**Market Basis:** PakTool Niche Research Run #19 (`data/exports/run_19_tv-remote.md`) + Utilities Top Grossing Chart Scan Run #3 (`data/exports/run_3_chart-topgrossing-utilities.md`).

---

## 1. Why TV Remote (`0đ Server`) Wins

- **High Commercial Demand + Weak Incumbents:**
  - ASO keyword `samsung tv remote bluetooth` scores **51.5/100** (`9/10` top apps monetized, avg rating `4.27★`, `3` apps below `4.2★`, `2` stale >365 days).
  - `tv remote apple tv` scores **42.5/100** (`5` apps `<1k` reviews, avg `4.28★`); `tv remote for samsung tv` scores **40.5/100**.
  - Top-grossing utility leaders (`TV Remote - Universal Control` with `648k+` ratings, `Remote for Samsung TV Smart` at `4.23★`, `Smart Remote for Sam TV` at `4.18★`) generate substantial revenue despite charging **$6.99–$8.99/week**.
- **Zero Server & Zero API Cost:**
  - Samsung Tizen, LG WebOS, Roku ECP, Wake-on-LAN, Bonjour, and SSDP all run directly over the user's home Wi-Fi (LAN) — **zero ongoing server or third-party API fees**, enabling a genuinely profitable **Pay-Once Lifetime ($9.99)** business model.

---

## 2. Top Pain Points Directly Extracted from Run #19 Reviews

| Pain Cluster (Run #19) | Score | Real User Quotes & Complaints | BeamRemote Solution |
|---|---:|---|---|
| **Pre-Connection Paywall Trap** | `66.3/100` (`WTP 90.0`) | *"Forces you to pick and purchase a plan before even seeing the functionality or if it even works."* / *"the one feature I can use with the free version is volume buttons only"* | **100% Free Core Remote for 1 TV:** Pair on Wi-Fi and test Power, Volume, Mute, Channel, D-Pad, Select, Back, Home, Source, and Playback before paying a cent. |
| **Forgotten Lifetime Purchases** | `63.2/100` (`WTP 84.3`) | *"Bought a lifetime purchase... Updated the app after using it for 2 years and all of a sudden they forgot I payed"* / *"Lifetime purchase not recognized"* | **Native StoreKit 2 + `AppStore.sync()`:** Verified `Transaction.currentEntitlements` checked at launch and via prominent one-tap Restore Purchases. |
| **Intrusive Full-Screen Ads Every Click** | `59.2/100` | *"ads every 10 seconds"* / *"minute long add for a remote app"* / *"some you can't even exit without going to Google play first"* | **Zero Ads Forever:** Even the Free tier has zero banners, zero interstitials, and zero deceptive rating popups. |
| **Broken Pairing / Drops & Lag** | `47.3/100` | *"can't stay paired for longer than 2 hours"* / *"won't even pair at all"* | **Persistent Pairing Token + Brand-Specific LAN Drivers + Wake-on-LAN:** Saves Samsung/LG pairing tokens in SwiftData, handles `wss://8002` + `ws://8001` fallback, and includes an Interactive Demo TV. |

---

## 3. Product Positioning & Honest Monetization

### Core Brand Promise
> **"Works on your TV before you pay. Zero ads. Pay once, keep forever."**

### Free vs. Pro (`pro_lifetime_v1` `$9.99` / `pro_annual_v1` `$4.99/yr`)

| Capability | Free Tier | BeamRemote Pro |
|---|---|---|
| Ads & Popups | **0 ads forever** | **0 ads forever** |
| Saved TVs | **1 TV** (+ Demo TV always free) | **Unlimited TVs & Rooms** |
| Essential Remote (Power, Vol, Ch, D-Pad, Back, Home, Media, Source) | **100% Unlimited** | **100% Unlimited** |
| Wi-Fi Auto Discovery & Manual IP Connect | **Included** | **Included** |
| Fast TV Keyboard + 1-Tap Clipboard Paste | — | **Unlocked** |
| Smooth Gesture Touchpad | — | **Unlocked** |
| Streaming App Quick-Launch Grid | — | **Unlocked** |
| Wake-on-LAN (Turn On TV from Standby) | — | **Unlocked** |
| Custom Automation Macros | **1 starter macro** | **Unlimited custom macros** |
| Home & Lock Screen Quick Widgets | — | **Unlocked** |

---

## 4. Target Audience & Supported TVs
- **Primary Market:** US & Global iOS users (`en` + `vi` localized) searching `tv remote`, `samsung tv remote`, `universal tv remote`, `roku remote`, `lg tv remote`.
- **Supported Protocols:**
  1. **Samsung Smart TV (Tizen 2016+):** WebSocket (`wss://:8002` + `ws://:8001`) + HTTP info probe + WoL.
  2. **LG Smart TV (WebOS):** SSAP WebSocket (`ws://:3000` / `wss://:3001`) with `client-key` pairing + WoL.
  3. **Roku & Roku TV:** ECP REST API (`http://:8060`) — zero-pairing instant control, app launch, and literal text input.
  4. **Android TV / Google TV:** LAN port reachability probe (`6466`/`6467`) + honest pairing guidance.
  5. **Apple TV:** Native AirPlay/Control Center remote guidance + companion metadata storage.
  6. **Interactive Demo TV:** Built-in virtual TV so anyone can verify the complete remote experience immediately.
