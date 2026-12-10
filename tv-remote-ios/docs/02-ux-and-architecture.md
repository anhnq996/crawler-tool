# BeamRemote — UX & Technical Architecture (`02-ux-and-architecture.md`)

---

## 1. Design Language: Tactile Hardware Minimalism

- **Aesthetic Inspiration:** Precision anodized aluminum remote hardware (Apple TV Siri Remote / Dieter Rams Braun ergonomics).
- **Theme Support:** Rich **Obsidian Slate** dark surface (`#0E1117` canvas, `#171C26` elevated deck, `#202736` keycaps) for living-room low-light viewing, paired with clean **Matte Aluminum** light surface (`#F4F6FA` canvas, `#FFFFFF` cards) so system Light/Dark mode adapts effortlessly.
- **Tactile Ergonomics:**
  - Every interactive remote button has a minimum `48×48pt` hit target, subtle press-down scale (`0.94x`), and synchronized `UIImpactFeedbackGenerator` haptics.
  - Clear connection status pill at the top of the Remote screen:
    - Green (`Connected`) · Amber (`Waiting for TV approval…` / `Connecting…`) · Red (`Disconnected` with 1-tap Reconnect).
  - **Live Demo TV Banner:** When connected to the built-in Interactive Demo TV, a compact glass telemetry strip shows real-time virtual TV state (`Power`, `Vol 24`, `Ch 12`, `Netflix`, last typed string) so testers immediately see every tap respond.

---

## 2. Information Architecture (4 Tabs + Modal Sheets)

1. **`Remote` Tab (`RemoteControlView`)**
   - Active TV selector pill + connection state + Wake-on-LAN/Power button + Quick Keyboard button (`beamremote://keyboard`).
   - Segmented Input Deck switcher: **D-Pad** (4-way ring + OK + Back/Home/Menu/Source) · **Touchpad** (continuous drag gesture -> directional commands + tap to select, Pro) · **Numpad** (`0–9`, `-`, `Info`).
   - Dual hardware rockers: **Volume (`+` / `Mute` / `-`)** & **Channel (`CH+` / `Last` / `CH-`)**, plus Media Transport (`Rewind`, `Play/Pause`, `Fast Forward`).
2. **`Apps & Macros` Tab (`AppsAndMacrosView`)**
   - 2-column branded grid of popular streaming apps (Netflix, YouTube, Prime Video, Disney+, Spotify, Apple TV+, Plex, Max) sending platform-specific app IDs directly over LAN.
   - Multi-step **Macros** (e.g., *Movie Night*: Power/Wake → Wait → Launch Netflix; *Bedtime Off*: Mute → Power Off) + custom `MacroEditorSheetView`.
3. **`Devices` Tab (`DevicesView`)**
   - **Wi-Fi Radar Scan:** Parallel Bonjour (`NWBrowser`) + SSDP M-SEARCH (`239.255.255.250:1900`) + instant probe for Samsung/Roku/LG.
   - **Saved TVs:** Tap to switch active TV & auto-connect, swipe to edit/wake/delete, favorite badge.
   - **Manual Add / Edit TV Sheet (`ManualTVSheetView`):** Brand picker, TV Name, Room, strict IPv4/hostname validation, custom port, optional MAC address for Wake-on-LAN, plus `@FocusState` + keyboard `Done` bar.
   - **Brand Pairing Guide Sheet:** Clear instructions for accepting the one-time "Allow Remote" popup on Samsung/LG TVs or enabling Roku Network Access.
4. **`Settings` Tab (`SettingsView`)**
   - Haptic Feedback toggle, Touchpad Sensitivity (`Low` / `Medium` / `High`), Keep Screen Awake toggle (`isIdleTimerDisabled`), Language Picker (`System`, `English`, `Tiếng Việt`).
   - Demo TV & Macros loader, JSON Backup Export / Import (with safe ID deduplication & optional token masking), CSV Device Export (formula-injection protected).
   - Prominent **Restore Purchases**, **Upgrade to Pro**, Apple Manage Subscriptions link, and Local-Only Privacy Policy sheet.

---

## 3. LAN Protocol Matrix & Security

| Brand | Transport | Discovery | Pairing / Auth | Commands & Features |
|---|---|---|---|---|
| **Samsung Tizen** | `wss://<ip>:8002` (fallback `ws://:8001`) | `_samsungmsf._tcp` / SSDP / `:8001/api/v2/` | Stores `data.token` from `ms.channel.connect` in `TVDevice.pairingToken` | Keys (`KEY_VOLUP`, `KEY_HOME`, etc.), Base64 IME text input, `ed.apps.launch`, WoL |
| **LG WebOS** | `ws://<ip>:3000` (or `wss://:3001`) | `_lg-smart-tv._tcp` / SSDP | SSAP `register` handshake saving `client-key` | SSAP URIs (`ssap://audio/volumeUp`, `ssap://com.webos.service.ime/insertText`, `ssap://system.launcher/launch`), WoL |
| **Roku** | `http://<ip>:8060` (ECP) | `_roku._tcp` / SSDP (`roku:ecp`) / `/query/device-info` | None required | `POST /keypress/<key>`, `POST /keypress/Lit_<char>`, `POST /launch/<appId>` |
| **Android TV / Google TV** | TCP probe (`:6466`/`:6467`) | `_androidtvremote2._tcp` / `_googlecast._tcp` | LAN reachability + honest TLS pairing guidance | Connection verification + WoL |
| **Demo TV** | In-memory `@Observable` | Built-in | Instant | Full simulation of all buttons, keyboard, apps, touchpad, macros |

### Security Guardrails
- `LocalNetworkTLSDelegate` validates `LANHostValidator.isPrivateLANHost(host)` before trusting any self-signed LAN TV certificate (`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `169.254.0.0/16`, `127.0.0.1`, `.local`). Public internet TLS is **never** bypassed.
- `NSAllowsLocalNetworking = true` in `Info.plist` enables LAN HTTP/WS without disabling ATS globally (`NSAllowsArbitraryLoads` stays off).

---

## 4. Persistence, StoreKit 2 & WidgetKit Architecture

- **SwiftData Schema:** `TVDevice` + `TVMacro` (local-first, zero account required).
- **StoreKit 2 (`TVStoreManager`):**
  - `Transaction.updates` task started immediately at app launch in `BeamRemoteApp.init()`.
  - `refreshEntitlements()` iterates `Transaction.currentEntitlements`, validates `transaction.revocationDate == nil` and non-expired subscription dates.
  - `restorePurchases()` executes `try? await AppStore.sync()` before refreshing entitlements.
- **Widget Sync (`TVSyncService`):**
  - Always executes a fresh `FetchDescriptor<TVDevice>` from `ModelContext` (never trusts potentially stale `@Query` arrays during mutations), cancels overlapping sync tasks, writes `WidgetSnapshot` to `group.com.helpfulbench.tvremote`, and calls `WidgetCenter.shared.reloadAllTimelines()`.
