# SignalPing — Product Strategy (`01-product-strategy.md`)

**Market Basis:** PakTool Niche Research Run #23 (`data/exports/run_23_bluetooth-finder.md`).

---

## 1. Why SignalPing (`0đ Server` Offline BLE Utility) Wins

- **Strong ASO Opportunity + Weak Incumbents:**
  - Keyword `bluetooth finder - ble tracker` scores **52.1/100** (`9/12` monetized, `4` stale >365 days, `5` under 1k reviews).
  - `bluetooth finder: air tracker` scores **50.4/100** (`4` apps `<4.2★`).
  - `bluetooth finder app free` scores **44.6/100** (`3` stale >365 days).
  - Top incumbents (`Find My Bluetooth Device` at `4.06★`, `Bluetooth Tracker: Ble Scanner` at `4.39★` with only `148` ratings, `Wonderfind` at `3.96★`) monetize aggressively via `$4.99/week` subscriptions and full-screen interstitial ads despite charging zero server costs.
- **Zero Server & Zero API Cost:**
  - CoreBluetooth scanning, 1D Kalman signal smoothing, manufacturer advertisement decoding, `AVAudioEngine` sonar audio, and SwiftData local persistence run 100% on-device — enabling an ultra-honest **Free Core + $7.99 Pay-Once Lifetime** model.

---

## 2. Top Pain Points Directly Extracted from Run #23 Reviews

| Pain Cluster (Run #23) | Score | Real User Quotes & Complaints | SignalPing Solution |
|---|---:|---|---|
| **Subscription Fatigue & Pricing Friction** | `67.9/100` (`WTP 98.3`) | *"Shouldn't be expected to pay for something I'd only use once… just to look for their Apple Pencil"* / *"how about a few dollars per use instead of a monthly subscription?"* | **Unlimited Live Scan + 2 Saved Devices Free Forever:** Anyone can scan, view live distance/RSSI, hear Geiger feedback, and save 2 devices without paying a cent. |
| **Intrusive Ads & Aggressive Paywalls** | `55.6/100` | *"Clicked one item in the app, two full screen ads appeared."* / *"Failed to locate my fitbit even when I was standing directly above it. Not usable without purchase."* | **Zero Ads Forever:** Zero ad SDKs, zero interstitials, and instant vendor recognition for AirPods, Apple Pencil, Fitbit, Sony, Bose, Garmin, Samsung, and Tile. |
| **Unexplained Location Permission Demands** | `55.6/100` | *"Requires access to location to scan bluetooth."* | **Zero Location for BLE Scanning:** CoreBluetooth scans without Location permission. `NSLocationWhenInUseUsageDescription` is strictly opt-in and only asked when the user taps **Drop Pin**. |
| **Slow / Broken Distance Readouts** | `51.1/100` | *"Very slow response so you can't find anything with it. It should have a direction indicator to show you which direction to move to"* | **1D Kalman Filter + OLS Trend Pill + Geiger Audio:** Rejects `127` RSSI glitches, smooths noisy dBm readings, displays `Getting Closer / Moving Away / Steady`, and accelerates sonar beep pitch & cadence. |
| **Offline & Privacy-First Reliability** | `49.0/100` | *"Existing solutions force account creation, cloud tracking, or fail completely without reliable internet access."* | **100% Offline SwiftData Storage + Unknown Tracker Watch:** Zero accounts, offline JSON/CSV backup, and on-device persistent tracker beacon detection. |

---

## 3. Product Positioning & Honest Monetization

### Core Brand Promise
> **"Find lost gear free. Zero ads. No location required to scan."**

### Free vs. Pro (`pro_lifetime_v1` `$7.99` / `pro_annual_v1` `$3.99/yr`)

| Capability | Free Tier | SignalPing Pro |
|---|---|---|
| Ads & Interstitials | **0 ads forever** | **0 ads forever** |
| Live BLE Scanning & Kalman Distance Meter | **100% Unlimited** | **100% Unlimited** |
| Trend Pill (`Getting Closer` / `Moving Away`) & 30-Sample Sparkline | **100% Unlimited** | **100% Unlimited** |
| Geiger Sonar Audio & Haptic Feedback | **100% Unlimited** | **100% Unlimited** |
| BLE Advertisement Inspector & Unknown Tracker Watch | **Included** | **Included** |
| Saved Devices | **Up to 2 devices free** | **Unlimited saved devices** |
| Recent Sightings & Map Pin History | **Latest 3 entries** | **Full sighting & pin history** |
| Home & Lock Screen Quick-Find Widgets | — | **Unlocked** |

---

## 4. Supported Ecosystems & Privacy Notice
- **Local-Only Storage:** All device records, TX power calibrations, sighting events, and optional GPS map pins stay strictly inside SwiftData and the App Group container on the user's iPhone.
- **Privacy Policy:** `https://helpfulbench.com/apps/signalping/privacy`
- **Support:** `https://helpfulbench.com/apps/signalping/support` · `support@helpfulbench.com`
