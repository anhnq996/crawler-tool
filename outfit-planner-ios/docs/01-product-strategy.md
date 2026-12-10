# 01 — Product Strategy, Monetization & ASO

**App:** **ClosetCraft** (`ClosetCraft: Outfit Planner`)  
**Owner:** `outfit-architect-core`  
**Inputs:** [`data/exports/run_14_outfit-planner.md`](../../data/exports/run_14_outfit-planner.md)  
**Target Platform:** iOS 17.0+ · Swift 5.0 · SwiftUI + SwiftData + Vision + StoreKit 2 + WidgetKit + Swift Charts

> Every product decision below traces directly to real App Store & Google Play 1★–3★ reviews and community pain signals from PakTool Run #14 (90 low-star reviews, 65 community posts, 8 pain clusters; #1 cluster Opportunity Score **66.6**, Willingness to Pay **99.2**).

---

## 1. Locked Strategic Decisions

| # | Decision | Locked Value | Rationale (Run #14 Evidence) |
|---|---|---|---|
| D1 | **App Name** | **ClosetCraft** (App Store title: `ClosetCraft: Outfit Planner`, 27/30 chars) | Clean, craft-forward, zero "AI credits" gimmick, crisp pronunciation in EN & VI |
| D2 | **Positioning** | *"Your private digital wardrobe & outfit planner. On-device background removal, zero forced login, zero social feed, pay once."* | Directly counters subscription traps, forced signups, ads, and unwanted social timelines |
| D3 | **Identifiers** | Bundle: `com.helpfulbench.outfitplanner`, Widget: `com.helpfulbench.outfitplanner.widgets`, Tests: `com.helpfulbench.outfitplanner.tests`, App Group: `group.com.helpfulbench.outfitplanner`, URL Scheme: `closetcraft://` | Brand-agnostic IDs so renaming never disrupts StoreKit or migrations |
| D4 | **Monetization** | Native StoreKit 2 (zero 3rd-party SDK). Hero: **Lifetime Pro** `pro_lifetime_v1` (**$19.99**, non-consumable, Family Sharing ON). Optional anchor: **Annual Pro** `pro_annual_v1` (**$9.99/yr**, no forced trial card) | Reviews explicitly say: *"I'd be more than willing to pay for the features if it was just a one time buy"*, *"when I see the word credits I uninstall"*, *"$35/year is nuts"* |
| D5 | **Generous Free Tier** | Up to **60 clothing items** & **25 outfits**, **unlimited free on-device background removal**, zero ads, no credit card / forced trial wall, visual outfit canvas, daily wear calendar (multiple outfits/day), CSV wardrobe export | Answers *"only 7 days free"*, *"far too many ads"*, *"can't even put an outfit together without paying"* |
| D6 | **Pro Tier** | **Unlimited items & outfits**, **Smart Outfit Generator** (with Lock/Pin garments + Include Accessories toggle), **Cost-Per-Wear & Unworn Insights**, **Trip Packing Lists** (deduplicated from outfits), **Full Lossless JSON Backup & Restore** | High-value power workflows worth a fair $19.99 pay-once license |
| D7 | **Locales** | Full in-app instant switching: **English (`en`)** + **Vietnamese (`vi`)** + System Default | Live locale refresh without restart via `L10n` + `Localizable.xcstrings` |

---

## 2. Market Pain Signals → Product Pillars

| Run #14 Competitor Review / Pain Signal | ClosetCraft Solution |
|---|---|
| **Subscription fatigue & credit traps** (*GetWardrobe*: "$35/year is nuts", "when I see the word credits I uninstall", "demands credit card even for trial") | Honest **$19.99 Lifetime Pay-Once** hero + optional **$9.99/yr**. Zero AI credits. Free on-device Apple Vision cutout forever. |
| **Forced accounts & creepy permissions** (*GetWardrobe*: "I have to create an account just to look at the app", "why does it need permission to email my contacts and use my microphone??") | **Zero accounts, zero login wall.** Only Camera & Photo Library permissions, requested strictly when adding a garment photo. |
| **Catastrophic data loss on updates** (*GetWardrobe*: "Your update of less than an hour ago has DELETED EVERY SINGLE THING") | **100% Local-First SwiftData** + atomic PNG file storage + **automatic rotating local JSON snapshots** (`latest_snapshot.json` / `previous_snapshot.json`) + 1-tap lossless JSON export/restore. |
| **Social feed bloat** (*GetWardrobe*: "The social media features are totally unnecessary. I don't want a timeline where I'm seeing other people's stuff.") | **Pure private utility.** Zero social feed, zero public profiles, zero follower counts. |
| **Accessories excluded from outfit suggestions** (*Cladwell*: "You can upload accessories, but they are not put into outfits", "wish there was a way to add purses, socks, earrings, bracelets, necklaces, and limit what suggestions use") | Dedicated **Accessories** category with **8 sub-types** (`bags`, `jewelry`, `hats`, `belts`, `socks`, `eyewear`, `scarves`, `other`), plus **Include Accessories** toggle and **Pin/Lock specific garments** in Smart Outfit Generator. |
| **Broken tags & uneditable AI guesses** (*GetWardrobe*: "some of the tags are removed when saving", "AI organizes incorrectly and doesn't let you save edits") | Custom tags, seasons, and occasions persisted via lossless JSON-backed SwiftData fields. Dominant color auto-detection is always a one-tap editable suggestion. |
| **Canvas snap-back glitches** (*GetWardrobe*: "when I tried to move an item on the canvas, 9 times out of ten it would just move itself back") | Deterministic normalized `CanvasLayerPlacement` (`normalizedX`, `normalizedY`, `scale`, `rotationDegrees`, `zIndex`) committed directly on gesture end to `OutfitCombination`. |
| **Single-outfit-per-day limitation** (*GetWardrobe*: "unable to add multiple outfits" per day) | `OutfitLogEntry` supports **multiple time slots per calendar day** (`Morning`, `Day`, `Evening`, `Workout`, `Special`) with accurate wear-count tracking. |

---

## 3. Target Personas

1. **Capsule Wardrobe Claire (29, US):** Owns ~80–120 curated pieces, hates morning decision fatigue, wants fast on-device background removal, cost-per-wear insights, and zero subscription fatigue.
2. **Frequent Flyer Minh (31, VN):** Packs carry-on only for work and weekend trips, wants to pick 4 outfits for a trip and immediately get a deduplicated packing checklist (seeing which jacket or sneakers cover multiple outfits).
3. **Privacy-First Elena (36, EU):** Refuses cloud closet accounts and intrusive permissions; wants a fast, offline-first digital closet with reliable local backups and Vietnamese/English clarity.

---

## 4. App Store Positioning & Privacy Compliance

- **Subtitle (EN, 29/30 chars):** `Digital Closet, Cutout & Pack`
- **Keywords:** `wardrobe,closet organizer,capsule,clothes,outfit maker,packing list,cost per wear,stylist,offline`
- **App Privacy Nutrition Label:** **Data Not Collected** (zero analytics SDK, zero ads, zero third-party cloud uploads, native StoreKit 2 handled solely by Apple).
- **Permissions (`Info.plist`):** Strictly `NSCameraUsageDescription` and `NSPhotoLibraryUsageDescription`. No microphone, no contacts, no location, no tracking (`NSUserTrackingUsageDescription` omitted).
