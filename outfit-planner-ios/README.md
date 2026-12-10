# ClosetCraft — Private Digital Closet & Outfit Planner (iOS 17+)

**ClosetCraft** is a 100% local-first, privacy-respecting digital wardrobe and outfit planner built with pure native Apple frameworks (**SwiftUI, SwiftData, Vision, CoreImage, StoreKit 2, WidgetKit, Swift Charts**). Zero forced accounts, zero social feed bloat, zero ads, and free on-device background removal forever.

---

## Key Differentiators

- **Free On-Device Background Removal (iOS 17 Vision):** Uses `VNGenerateForegroundInstanceMaskRequest` with full EXIF `CGImagePropertyOrientation` alignment to turn garment photos into clean cutout PNGs — zero cloud uploads, zero AI credits.
- **Honest Pay-Once Pricing:** Generous Free tier (up to 60 clothing items & 25 outfits, free background removal, CSV export) + **$19.99 Lifetime Pro** (`pro_lifetime_v1`, Family Sharing enabled) or optional **$9.99/yr** (`pro_annual_v1`) via native StoreKit 2.
- **Accessories-First Outfit Suggestions:** Dedicated Accessories category with 8 sub-types (`Bags & Purses`, `Jewelry`, `Hats`, `Belts`, `Socks`, `Eyewear`, `Scarves`, `Other`), plus **Include Accessories** toggle and **Pin/Lock Garments** in the Smart Outfit Generator.
- **Zero-Snap-Back Outfit Canvas:** Normalized `CanvasLayerPlacement` coordinates persist drag, pinch-scale, rotation, and z-index layer order cleanly in SwiftData.
- **Multiple Outfits Per Day & Cost-Per-Wear Analytics:** Log Morning, Daytime, Evening, Workout, and Special outfits on the Wear Calendar with automatic wear-count updates, plus Cost-Per-Wear leaderboards and neglected garment alerts.
- **Smart Trip Packing Lists:** Select outfits for a trip and automatically deduplicate every shared garment into a categorized checklist with versatility counts.
- **Data-Loss Protection:** Atomic PNG storage + automatic rotating local JSON snapshots (`latest_snapshot.json` / `previous_snapshot.json`) + full JSON Backup/Restore + formula-safe CSV export.
- **23-Language Live Localization:** Instant in-app switching across **23 languages + System Default** without restarting.
- **Privacy Manifests & Offline Safety:** Separate App & Widget `PrivacyInfo.xcprivacy` manifests (`CA92.1`, `1C8F.1`, zero tracking/collection) and HelpfulBench Privacy/Support URLs.

---

## Project Structure

```text
outfit-planner-ios/
├── Shared/                         # Compiled into both App & WidgetExtension
│   ├── AppConstants.swift
│   ├── CurrencyFormatting.swift
│   ├── L10n.swift
│   └── WidgetSnapshot.swift
├── App/
│   ├── Info.plist
│   ├── OutfitPlanner.entitlements
│   ├── Configuration.storekit      # StoreKit 2 local test configuration
│   ├── Resources/
│   │   ├── Assets.xcassets/        # AppIcon (Light/Dark/Tinted) + AccentColor
│   │   ├── InfoPlist.xcstrings
│   │   ├── Localizable.xcstrings   # Complete 23-language catalog (344 keys)
│   │   └── PrivacyInfo.xcprivacy     # App Privacy Manifest (CA92.1, 1C8F.1)
│   └── Sources/
│       ├── Core/
│       │   ├── Models/             # SwiftData @Models & CanvasLayerPlacement
│       │   ├── State/              # AppPreferences (@Observable)
│       │   └── Services/           # Vision Cutout, Suggester, Analytics, Backup, StoreKit 2, Seeder
│       └── UI/                     # SwiftUI DesignSystem & Screens
├── WidgetExtension/                # Small & Medium Home Screen Widgets
├── Tests/                          # XCTest Unit Test Suite
├── scripts/generate_project.rb     # Dynamic Xcodeproj generator
└── docs/                           # Product strategy, UX/architecture, final plan, code audit
```

---

## macOS Build & Test Instructions

### Prerequisites
- macOS with Xcode 15.4+ / Xcode 16+ (iOS 17.0+ SDK)
- Ruby with the `xcodeproj` gem (`gem install xcodeproj`)

### 1. Generate the Xcode Project
```bash
cd outfit-planner-ios
ruby scripts/generate_project.rb
```

### 2. Run Unit Tests on iOS Simulator
```bash
xcodebuild test \
  -project OutfitPlanner.xcodeproj \
  -scheme OutfitPlanner \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

### 3. Build & Run on Physical iPhone
The project is pre-configured with `CODE_SIGN_STYLE = Automatic`, `DEVELOPMENT_TEAM = 9S62582432`, App Group `group.com.helpfulbench.outfitplanner`, and local StoreKit testing (`App/Configuration.storekit`):
```bash
open OutfitPlanner.xcodeproj
```
Select your physical iPhone in Xcode and press **⌘R**.

---

## Identifiers

| Component | Identifier |
|---|---|
| Main App Bundle ID | `com.helpfulbench.outfitplanner` |
| Widget Extension Bundle ID | `com.helpfulbench.outfitplanner.widgets` |
| Unit Tests Bundle ID | `com.helpfulbench.outfitplanner.tests` |
| App Group | `group.com.helpfulbench.outfitplanner` |
| URL Scheme | `closetcraft://` |
| Lifetime IAP | `pro_lifetime_v1` ($19.99 Non-Consumable) |
| Annual IAP | `pro_annual_v1` ($9.99/yr Auto-Renewable) |
