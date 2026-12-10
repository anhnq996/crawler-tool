# BeamRemote — Universal Smart TV Remote (iOS & WidgetKit)

**BeamRemote** is an ad-free, local-network Smart TV remote for iOS 17+ built entirely with native Apple frameworks (**SwiftUI**, **SwiftData**, **Network**, **StoreKit 2**, **WidgetKit**) — **zero cloud servers, zero ads, zero external SPM dependencies**.

Built directly from PakTool niche & pain-point research (`data/exports/run_19_tv-remote.md`) to eliminate every top 1★ complaint against incumbent TV remote apps:
- **Try Before You Pay:** Connect over local Wi-Fi and test **all essential remote buttons** (Power, Volume, Mute, Channel, D-Pad, Select, Back, Home, Source, Playback) for free on 1 TV with **zero ads**.
- **Zero-Server LAN Protocols:** Native drivers for **Samsung Tizen (WS/WSS)**, **LG WebOS (SSAP)**, **Roku (ECP HTTP)**, **Android TV / Google TV (LAN probe)**, **Wake-on-LAN (102-byte UDP magic packet)**, plus an **Interactive Virtual Demo TV** that works offline and in the iOS Simulator.
- **Rock-Solid Pay-Once Lifetime (`$9.99`):** StoreKit 2 `Transaction.currentEntitlements` + `AppStore.sync()` restore so Lifetime purchases are never "forgotten" after app updates, paired with an optional `$4.99/year` Pro Annual option.

---

## Project Structure

- `Shared/` — Constants, `L10n` (`en`/`vi`), `TVBrand`, and `WidgetSnapshot` shared between App and Widget targets.
- `App/Sources/Core/` — SwiftData models (`TVDevice`, `TVMacro`), protocol drivers (`SamsungTizenClient`, `LGWebOSClient`, `RokuECPClient`, `AndroidTVClient`, `WakeOnLANService`, `DemoTVDriver`), `TVDiscoveryService`, `TVConnectionManager`, `TVStoreManager`, `TVBackupService`, `DemoDataSeeder`, and `AppPreferences`.
- `App/Sources/UI/` — Tactile hardware-inspired Design System, Onboarding, Remote Control (D-Pad / Touchpad / Numpad + TV Keyboard Sheet), Apps & Macros, Wi-Fi Radar & Manual Device Entry, Honest Paywall, and Settings.
- `WidgetExtension/` — Home Screen (Small & Medium) and Lock Screen quick-launch widgets (`beamremote://`).
- `Tests/` — XCTest unit tests (`TVProtocolPayloadTests`, `WakeOnLANTests`, `TVDiscoveryParserTests`, `TVBackupServiceTests`).
- `scripts/generate_project.rb` — Reproducible `xcodeproj` generator targeting iOS 17.0, Swift 5.0, Automatic Signing (Team `9S62582432`).

---

## macOS Setup, Build & Test

> Note: Code was authored on Ubuntu Linux without Xcode installed. Run project generation and tests on macOS:

```bash
cd tv-remote-ios
gem install xcodeproj   # if not already installed
ruby scripts/generate_project.rb
open TVRemote.xcodeproj
```

### Run Unit Tests via CLI (macOS)

```bash
xcodebuild test \
  -project TVRemote.xcodeproj \
  -scheme TVRemote \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

### Real iPhone Testing (Local Wi-Fi & StoreKit)
1. Ensure your iPhone and Smart TV (Samsung, LG, or Roku) are on the **same Wi-Fi network**.
2. Grant **Local Network** access when prompted (`NSLocalNetworkUsageDescription`).
3. Use `App/Configuration.storekit` (already attached to `TVRemote.xcscheme`) to test `$9.99` Lifetime & `$4.99/yr` Annual purchases and **Restore Purchases** locally in Xcode.
4. No physical TV handy? Tap **"Launch Interactive Demo TV"** in Onboarding or Settings to test every remote button, touchpad swipe, keyboard paste, app launch, and macro immediately.
